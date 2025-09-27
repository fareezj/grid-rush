import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:grid_rush/client.dart';
import 'package:grid_rush/server.dart';

class GameScreen extends StatefulWidget {
  final TicTacToeServer? server;
  final TicTacToeClient? client;

  const GameScreen({super.key, this.server, this.client});

  @override
  GameScreenState createState() => GameScreenState();
}

class GameScreenState extends State<GameScreen> {
  List<List<String>> board = List.generate(3, (_) => List.filled(3, ''));
  late String currentPlayer; // local player symbol
  late String opponent;
  late bool myTurn;
  bool isHost = false;

  @override
  void initState() {
    super.initState();

    // Determine if this is the host or client
    isHost = widget.server != null;

    // Assign symbols: Host = X, Client = O
    if (isHost) {
      currentPlayer = 'X';
      opponent = 'O';
      myTurn = true; // Host (X) always starts first
    } else {
      currentPlayer = 'O';
      opponent = 'X';
      myTurn = false; // Client (O) waits for host to make first move
    }

    // Listen for opponent moves
    widget.server?.onMessage = _handleMessage;
    widget.client?.onMessage = _handleMessage;

    print(
      'Player initialized: ${isHost ? "Host" : "Client"} playing as $currentPlayer',
    );
  }

  void _handleMessage(String msg) {
    try {
      final data = jsonDecode(msg);

      // Handle reset message
      if (data['type'] == 'reset') {
        setState(() {
          board = List.generate(3, (_) => List.filled(3, ''));
          myTurn = isHost; // Host always starts after reset
        });
        return;
      }

      // Handle move message
      final int row = data['row'];
      final int col = data['col'];
      final String symbol = data['symbol'];

      print('Received move: $symbol at ($row, $col)');

      // Only process moves from opponent
      if (symbol != currentPlayer) {
        setState(() {
          board[row][col] = symbol;
          myTurn = true; // Now it's my turn
        });
        _checkWinner();
      }
    } catch (e) {
      print('Error parsing message: $e');
    }
  }

  void _sendMove(int row, int col) {
    final msg = jsonEncode({'row': row, 'col': col, 'symbol': currentPlayer});
    widget.server?.send(msg);
    widget.client?.send(msg);
  }

  void _onTap(int row, int col) {
    if (board[row][col] == '' && myTurn) {
      print('Making move: $currentPlayer at ($row, $col)');
      setState(() {
        board[row][col] = currentPlayer;
        myTurn = false; // Wait for opponent's turn
      });
      _sendMove(row, col);
      _checkWinner();
    }
  }

  void _checkWinner() {
    final winner = _findWinner();
    if (winner != null) {
      final bool didIWin = winner == currentPlayer;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: Text(
            didIWin ? '🎉 You Win!' : '😢 You Lose!',
            style: TextStyle(
              color: didIWin ? Colors.green : Colors.red,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            didIWin
                ? 'Congratulations! You won with $winner!'
                : 'Better luck next time! Opponent won with $winner.',
            textAlign: TextAlign.center,
          ),
          actions: [
            TextButton(
              child: const Text('Rematch'),
              onPressed: () {
                Navigator.pop(context);
                _resetBoard();
              },
            ),
            TextButton(
              child: const Text('Back to Menu'),
              onPressed: () {
                Navigator.pop(context); // Close dialog
                Navigator.pop(context); // Go back to main menu
              },
            ),
          ],
        ),
      );
    } else if (_isBoardFull()) {
      // Check for tie
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: const Text(
            '🤝 It\'s a Tie!',
            style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold),
          ),
          content: const Text(
            'Good game! No one wins this round.',
            textAlign: TextAlign.center,
          ),
          actions: [
            TextButton(
              child: const Text('Rematch'),
              onPressed: () {
                Navigator.pop(context);
                _resetBoard();
              },
            ),
            TextButton(
              child: const Text('Back to Menu'),
              onPressed: () {
                Navigator.pop(context); // Close dialog
                Navigator.pop(context); // Go back to main menu
              },
            ),
          ],
        ),
      );
    }
  }

  bool _isBoardFull() {
    for (int i = 0; i < 3; i++) {
      for (int j = 0; j < 3; j++) {
        if (board[i][j] == '') return false;
      }
    }
    return true;
  }

  String? _findWinner() {
    // Rows & cols
    for (int i = 0; i < 3; i++) {
      if (board[i][0] != '' &&
          board[i][0] == board[i][1] &&
          board[i][1] == board[i][2]) {
        return board[i][0];
      }
      if (board[0][i] != '' &&
          board[0][i] == board[1][i] &&
          board[1][i] == board[2][i]) {
        return board[0][i];
      }
    }
    // Diagonals
    if (board[0][0] != '' &&
        board[0][0] == board[1][1] &&
        board[1][1] == board[2][2]) {
      return board[0][0];
    }
    if (board[0][2] != '' &&
        board[0][2] == board[1][1] &&
        board[1][1] == board[2][0]) {
      return board[0][2];
    }
    return null;
  }

  void _resetBoard() {
    setState(() {
      board = List.generate(3, (_) => List.filled(3, ''));
      myTurn = isHost; // Host (X) always starts first
    });

    // Send reset message to opponent
    final resetMsg = jsonEncode({'type': 'reset'});
    widget.server?.send(resetMsg);
    widget.client?.send(resetMsg);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Tic Tac Toe'), centerTitle: true),
      body: Column(
        children: [
          // Player info section
          Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  'You are playing as: $currentPlayer',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isHost ? 'You are the Host' : 'You are the Client',
                  style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: myTurn
                        ? Colors.green.withOpacity(0.2)
                        : Colors.orange.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    myTurn
                        ? "Your turn ($currentPlayer)"
                        : "Opponent's turn ($opponent)",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: myTurn ? Colors.green[700] : Colors.orange[700],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Game board
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(16),
              child: GridView.builder(
                itemCount: 9,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  childAspectRatio: 1,
                ),
                itemBuilder: (context, index) {
                  final row = index ~/ 3;
                  final col = index % 3;
                  return GestureDetector(
                    onTap: () => _onTap(row, col),
                    child: Container(
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.black, width: 2),
                        color: board[row][col] == ''
                            ? (myTurn
                                  ? Colors.blue.withOpacity(0.1)
                                  : Colors.grey.withOpacity(0.1))
                            : Colors.white,
                      ),
                      child: Center(
                        child: Text(
                          board[row][col],
                          style: TextStyle(
                            fontSize: 48,
                            fontWeight: FontWeight.bold,
                            color: board[row][col] == 'X'
                                ? Colors.blue
                                : Colors.red,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
