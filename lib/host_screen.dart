import 'package:flutter/material.dart';
import 'package:grid_rush/game_screen.dart';
import 'package:grid_rush/server.dart';

class HostScreen extends StatefulWidget {
  const HostScreen({super.key});

  @override
  HostScreenState createState() => HostScreenState();
}

class HostScreenState extends State<HostScreen> {
  String? ip;
  bool connected = false;
  bool isStarting = false;
  String? errorMessage;
  final server = TicTacToeServer();
  final hostNameController = TextEditingController(text: 'My Game');

  @override
  void initState() {
    super.initState();
    _startServer();
  }

  @override
  void dispose() {
    // Clean up server when widget is disposed
    server.stop();
    super.dispose();
  }

  Future<void> _startServer() async {
    if (isStarting) return;

    setState(() {
      isStarting = true;
      errorMessage = null;
    });

    try {
      ip = await server.getLocalIp();
      await server.start(hostName: hostNameController.text.trim());

      server.onClientConnected = () {
        if (mounted) {
          setState(() => connected = true);
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => GameScreen(server: server)),
          );
        }
      };

      setState(() => isStarting = false);
    } catch (e) {
      setState(() {
        isStarting = false;
        errorMessage = 'Failed to start server: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Host Game')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: connected
              ? const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check_circle, color: Colors.green, size: 64),
                    SizedBox(height: 16),
                    Text(
                      'Player Connected!',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text('Starting game...'),
                  ],
                )
              : isStarting
              ? const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Starting server...'),
                  ],
                )
              : errorMessage != null
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error, color: Colors.red, size: 48),
                    const SizedBox(height: 16),
                    Text(
                      errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _startServer,
                      child: const Text('Retry'),
                    ),
                  ],
                )
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextField(
                      controller: hostNameController,
                      decoration: const InputDecoration(
                        labelText: 'Game Name',
                        hintText: 'Enter a name for your game',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.gamepad),
                      ),
                      onChanged: (value) {
                        // Update the broadcast name in real-time if server is running
                        if (server.isRunning) {
                          _restartWithNewName();
                        }
                      },
                    ),
                    const SizedBox(height: 24),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.wifi,
                              size: 48,
                              color: Colors.blue,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              '📡 Broadcasting Game',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 8),
                            Text('Game Name: ${hostNameController.text}'),
                            const SizedBox(height: 4),
                            Text('Your IP: ${ip ?? 'Loading...'}'),
                            if (server.currentPort != null)
                              Text('Port: ${server.currentPort}'),
                            const SizedBox(height: 16),
                            const Text(
                              'Other players can now discover and join your game automatically!',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontStyle: FontStyle.italic,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 12),
                        Text('Waiting for players to join...'),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  void _restartWithNewName() async {
    if (server.isRunning) {
      await server.stop();
      await _startServer();
    }
  }
}
