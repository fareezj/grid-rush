import 'dart:io';
import 'dart:typed_data';

class TicTacToeClient {
  Socket? _socket;

  // Callback functions
  void Function(String message)? onMessage;

  Future<void> connect(String hostIp, {int port = 4567}) async {
    Exception? lastException;

    // Validate IP address format
    if (hostIp.isEmpty) {
      throw Exception('Host IP address cannot be empty');
    }

    // Try the specified port and a range of alternatives
    for (int tryPort = port; tryPort <= port + 10; tryPort++) {
      try {
        print('Attempting to connect to $hostIp:$tryPort...');
        _socket = await Socket.connect(
          hostIp,
          tryPort,
          timeout: const Duration(seconds: 5),
        );
        print('Successfully connected to host at $hostIp:$tryPort');
        _socket!.listen(
          _handleMessage,
          onDone: _onDisconnect,
          onError: _onError,
        );
        return;
      } catch (e) {
        lastException = e is Exception ? e : Exception(e.toString());
        print('Failed to connect to $hostIp:$tryPort - Error: $e');
        if (tryPort < port + 10) {
          print('Trying next port...');
        }
      }
    }

    throw lastException ??
        Exception(
          'Unable to connect to host after trying ports $port-${port + 10}',
        );
  }

  void _handleMessage(Uint8List data) {
    final msg = String.fromCharCodes(data).trim();
    print('Host says: $msg');
    onMessage?.call(msg);
  }

  void send(String message) {
    _socket?.write('$message\n');
  }

  void _onDisconnect() {
    print('Disconnected from host');
    _socket = null;
  }

  void _onError(error) {
    print('Client error: $error');
  }

  Future<void> disconnect() async {
    await _socket?.close();
    _socket = null;
  }

  // Test method to check if host is reachable
  Future<bool> testConnection(String hostIp, {int port = 4567}) async {
    try {
      final socket = await Socket.connect(
        hostIp,
        port,
        timeout: const Duration(seconds: 3),
      );
      await socket.close();
      return true;
    } catch (e) {
      print('Connection test failed: $e');
      return false;
    }
  }
}
