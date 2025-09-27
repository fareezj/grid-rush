import 'dart:async';
import 'dart:convert';
import 'dart:io';

class GameHost {
  final String name;
  final String ip;
  final int port;
  final DateTime lastSeen;

  GameHost({
    required this.name,
    required this.ip,
    required this.port,
    required this.lastSeen,
  });

  factory GameHost.fromJson(Map<String, dynamic> json) {
    return GameHost(
      name: json['name'],
      ip: json['ip'],
      port: json['port'],
      lastSeen: DateTime.parse(json['lastSeen']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'ip': ip,
      'port': port,
      'lastSeen': lastSeen.toIso8601String(),
    };
  }

  bool get isStale {
    return DateTime.now().difference(lastSeen).inSeconds > 30;
  }
}

class ServiceDiscovery {
  static const int discoveryPort = 4568;
  static const String gameType = 'GRID_RUSH_HOST';

  RawDatagramSocket? _socket;
  bool _isDiscovering = false;
  final List<GameHost> _discoveredHosts = [];

  // Callbacks
  void Function(List<GameHost> hosts)? onHostsUpdated;
  void Function(String error)? onError;

  // For hosting - broadcast availability
  Future<void> startBroadcasting({
    required String hostName,
    required String hostIp,
    required int gamePort,
  }) async {
    try {
      _socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      _socket!.broadcastEnabled = true;

      // Broadcast every 5 seconds
      Timer.periodic(const Duration(seconds: 5), (timer) {
        if (_socket == null) {
          timer.cancel();
          return;
        }

        final message = {
          'type': gameType,
          'name': hostName,
          'ip': hostIp,
          'port': gamePort,
          'timestamp': DateTime.now().toIso8601String(),
        };

        final data = utf8.encode(jsonEncode(message));
        _socket!.send(data, InternetAddress('255.255.255.255'), discoveryPort);
        print('Broadcasting host availability: $hostName at $hostIp:$gamePort');
      });

      print('Started broadcasting on port $discoveryPort');
    } catch (e) {
      onError?.call('Failed to start broadcasting: $e');
    }
  }

  // For clients - discover available hosts
  Future<void> startDiscovery() async {
    if (_isDiscovering) return;

    try {
      _isDiscovering = true;
      _socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        discoveryPort,
      );

      _socket!.listen((RawSocketEvent event) {
        if (event == RawSocketEvent.read) {
          final datagram = _socket!.receive();
          if (datagram != null) {
            _handleDiscoveryMessage(datagram);
          }
        }
      });

      // Clean up stale hosts every 10 seconds
      Timer.periodic(const Duration(seconds: 10), (timer) {
        if (!_isDiscovering) {
          timer.cancel();
          return;
        }
        _cleanupStaleHosts();
      });

      print('Started discovery on port $discoveryPort');
    } catch (e) {
      _isDiscovering = false;
      onError?.call('Failed to start discovery: $e');
    }
  }

  void _handleDiscoveryMessage(Datagram datagram) {
    try {
      final message = utf8.decode(datagram.data);
      final data = jsonDecode(message) as Map<String, dynamic>;

      if (data['type'] == gameType) {
        final host = GameHost(
          name: data['name'],
          ip: data['ip'],
          port: data['port'],
          lastSeen: DateTime.parse(data['timestamp']),
        );

        // Update or add host
        final existingIndex = _discoveredHosts.indexWhere(
          (h) => h.ip == host.ip && h.port == host.port,
        );

        if (existingIndex >= 0) {
          _discoveredHosts[existingIndex] = host;
        } else {
          _discoveredHosts.add(host);
        }

        onHostsUpdated?.call(List.from(_discoveredHosts));
      }
    } catch (e) {
      print('Error parsing discovery message: $e');
    }
  }

  void _cleanupStaleHosts() {
    final before = _discoveredHosts.length;
    _discoveredHosts.removeWhere((host) => host.isStale);

    if (_discoveredHosts.length != before) {
      onHostsUpdated?.call(List.from(_discoveredHosts));
    }
  }

  List<GameHost> get discoveredHosts => List.from(_discoveredHosts);

  Future<void> stop() async {
    _isDiscovering = false;
    _socket?.close();
    _socket = null;
    _discoveredHosts.clear();
  }
}
