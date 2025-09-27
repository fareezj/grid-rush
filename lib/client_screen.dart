import 'package:flutter/material.dart';
import 'package:grid_rush/client.dart';
import 'package:grid_rush/game_screen.dart';
import 'package:grid_rush/service_discovery.dart';

class JoinScreen extends StatefulWidget {
  const JoinScreen({super.key});

  @override
  JoinScreenState createState() => JoinScreenState();
}

class JoinScreenState extends State<JoinScreen> {
  final client = TicTacToeClient();
  final serviceDiscovery = ServiceDiscovery();
  List<GameHost> availableHosts = [];
  bool isDiscovering = false;
  bool connecting = false;
  GameHost? connectingToHost;

  @override
  void initState() {
    super.initState();
    _startDiscovery();
  }

  @override
  void dispose() {
    serviceDiscovery.stop();
    super.dispose();
  }

  void _startDiscovery() async {
    setState(() => isDiscovering = true);

    serviceDiscovery.onHostsUpdated = (hosts) {
      if (mounted) {
        setState(() {
          availableHosts = hosts;
        });
      }
    };

    serviceDiscovery.onError = (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Discovery error: $error')));
      }
    };

    try {
      await serviceDiscovery.startDiscovery();
    } catch (e) {
      if (mounted) {
        setState(() => isDiscovering = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to start discovery: $e')),
        );
      }
    }
  }

  void _connectToHost(GameHost host) async {
    setState(() {
      connecting = true;
      connectingToHost = host;
    });

    try {
      print('Connecting to ${host.name} at ${host.ip}:${host.port}...');
      await client.connect(host.ip, port: host.port);

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => GameScreen(client: client)),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          connecting = false;
          connectingToHost = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to connect to ${host.name}: $e'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Widget _buildHostCard(GameHost host) {
    final isConnectingToThis =
        connectingToHost?.ip == host.ip && connectingToHost?.port == host.port;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: Colors.blue,
          child: Icon(Icons.gamepad, color: Colors.white),
        ),
        title: Text(
          host.name,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${host.ip}:${host.port}'),
            Text('Last seen: ${_formatTime(host.lastSeen)}'),
          ],
        ),
        trailing: isConnectingToThis
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : ElevatedButton(
                onPressed: connecting ? null : () => _connectToHost(host),
                child: const Text('Join'),
              ),
        onTap: connecting ? null : () => _connectToHost(host),
      ),
    );
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);

    if (difference.inSeconds < 60) {
      return '${difference.inSeconds}s ago';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else {
      return '${difference.inHours}h ago';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Join Game'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: isDiscovering ? null : _startDiscovery,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              color: Colors.blue.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.search, color: Colors.blue.shade700),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Discovering Games...',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.blue.shade700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Looking for hosts on your local network',
                            style: TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    if (isDiscovering)
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(
                            Colors.blue.shade700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: availableHosts.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.search_off,
                            size: 64,
                            color: Colors.grey.shade400,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No games found',
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(color: Colors.grey.shade600),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Make sure:\n• You\'re on the same WiFi network\n• Someone has started hosting a game',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      itemCount: availableHosts.length,
                      itemBuilder: (context, index) {
                        return _buildHostCard(availableHosts[index]);
                      },
                    ),
            ),
            if (connecting && connectingToHost != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Card(
                  color: Colors.orange.shade50,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Connecting...',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              Text('Joining ${connectingToHost!.name}'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
