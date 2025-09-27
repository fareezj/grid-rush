import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:network_info_plus/network_info_plus.dart';
import 'package:grid_rush/service_discovery.dart';

class TicTacToeServer {
  ServerSocket? _server;
  Socket? _clientSocket;
  int? _currentPort;
  ServiceDiscovery? _serviceDiscovery;

  // Callback functions
  void Function()? onClientConnected;
  void Function(String message)? onMessage;

  Future<String?> getLocalIp() async {
    final info = NetworkInfo();
    return await info.getWifiIP();
  }

  Future<int> _findAvailablePort(int startPort) async {
    for (int port = startPort; port <= startPort + 10; port++) {
      try {
        final testServer = await ServerSocket.bind(
          InternetAddress.anyIPv4,
          port,
        );
        await testServer.close();
        return port;
      } catch (e) {
        // Port is in use, try next one
        continue;
      }
    }
    throw Exception(
      'No available ports found in range $startPort-${startPort + 10}',
    );
  }

  Future<void> start({int port = 4567, String? hostName}) async {
    try {
      // Stop any existing server first
      await stop();

      // Try to find an available port
      final availablePort = await _findAvailablePort(port);

      // Enable socket reuse to avoid "address already in use" errors
      _server = await ServerSocket.bind(
        InternetAddress.anyIPv4,
        availablePort,
        shared: true,
      );
      _currentPort = availablePort;
      print('Host listening on ${_server?.address}:$availablePort');

      // Start service discovery broadcasting
      final localIp = await getLocalIp();
      if (localIp != null) {
        _serviceDiscovery = ServiceDiscovery();
        await _serviceDiscovery!.startBroadcasting(
          hostName: hostName ?? 'Grid Rush Game',
          hostIp: localIp,
          gamePort: availablePort,
        );
        print('Started broadcasting game availability');
      }
    } catch (e) {
      print('Failed to start server: $e');
      rethrow;
    }

    _server!.listen((Socket socket) {
      _clientSocket = socket;
      print('Client connected: ${socket.remoteAddress.address}');
      onClientConnected?.call();

      socket.listen(
        _handleMessage,
        onDone: _onClientDisconnect,
        onError: _onError,
      );
    });
  }

  void _handleMessage(Uint8List data) {
    final msg = String.fromCharCodes(data).trim();
    print('Received: $msg');
    onMessage?.call(msg);
  }

  void send(String message) {
    _clientSocket?.write('$message\n');
  }

  void sendMove(int row, int col, String symbol) {
    final msg = jsonEncode({'row': row, 'col': col, 'symbol': symbol});
    send(msg);
  }

  void _onClientDisconnect() {
    print('Client disconnected');
    _clientSocket = null;
  }

  void _onError(error) {
    print('Server error: $error');
  }

  Future<void> stop() async {
    try {
      // Stop service discovery broadcasting
      await _serviceDiscovery?.stop();
      _serviceDiscovery = null;

      await _clientSocket?.close();
      _clientSocket = null;
      await _server?.close();
      _server = null;
      print('Server stopped successfully');
    } catch (e) {
      print('Error stopping server: $e');
    }
  }

  bool get isRunning => _server != null;

  int? get currentPort => _currentPort;
}
