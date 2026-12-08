import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../game_registry.dart';

class NeonDuelGame extends BaseGame {
  @override
  String get id => 'neon_duel';

  @override
  String get title => 'Neon Grid Clash';

  @override
  String get subtitle => 'Solo vs Cyber AI or 2-Player Pass & Play';

  @override
  String get category => 'Tactical Arcade';

  @override
  IconData get icon => Icons.grid_4x4_rounded;

  @override
  List<Color> get gradient => const [Color(0xFF8B5CF6), Color(0xFFEC4899)];

  @override
  Widget buildGameScreen(BuildContext context) {
    return const NeonDuelScreen();
  }
}

enum GameMode { solo, twoPlayer }
enum PlayerType { x, o, none }

class NeonDuelScreen extends StatefulWidget {
  const NeonDuelScreen({super.key});

  @override
  State<NeonDuelScreen> createState() => _NeonDuelScreenState();
}

class _NeonDuelScreenState extends State<NeonDuelScreen> {
  GameMode _mode = GameMode.solo;
  bool _isAiHard = true;

  List<PlayerType> _board = List.filled(9, PlayerType.none);
  PlayerType _currentTurn = PlayerType.x;
  bool _isGameOver = false;
  String _statusMessage = 'Your Turn (X)';
  List<int>? _winningLine;

  int _scoreP1 = 0; // X
  int _scoreP2 = 0; // O (or AI)
  int _scoreTies = 0;
  bool _isAiThinking = false;

  final List<List<int>> _winningCombos = const [
    [0, 1, 2], [3, 4, 5], [6, 7, 8], // Rows
    [0, 3, 6], [1, 4, 7], [2, 5, 8], // Cols
    [0, 4, 8], [2, 4, 6],             // Diagonals
  ];

  @override
  void initState() {
    super.initState();
    _resetBoard();
  }

  void _resetBoard() {
    setState(() {
      _board = List.filled(9, PlayerType.none);
      _currentTurn = PlayerType.x;
      _isGameOver = false;
      _winningLine = null;
      _isAiThinking = false;
      _updateStatusMessage();
    });
  }

  void _resetScores() {
    setState(() {
      _scoreP1 = 0;
      _scoreP2 = 0;
      _scoreTies = 0;
    });
    _resetBoard();
  }

  void _updateStatusMessage() {
    if (_isGameOver) return;
    if (_mode == GameMode.solo) {
      _statusMessage = _currentTurn == PlayerType.x ? 'Your Turn (X ⚡)' : 'Cyber AI Thinking... (O 🔥)';
    } else {
      _statusMessage = _currentTurn == PlayerType.x ? 'Player 1 Turn (X ⚡)' : 'Player 2 Turn (O 🔥)';
    }
  }

  void _onCellTapped(int index) {
    if (_isGameOver || _board[index] != PlayerType.none || _isAiThinking) return;

    try {
      HapticFeedback.selectionClick();
    } catch (_) {}

    _makeMove(index, _currentTurn);

    if (!_isGameOver && _mode == GameMode.solo && _currentTurn == PlayerType.o) {
      // Trigger AI Move
      _triggerAiMove();
    }
  }

  void _makeMove(int index, PlayerType player) {
    setState(() {
      _board[index] = player;
    });

    // Check winner
    final winnerCombo = _checkWinner();
    if (winnerCombo != null) {
      _handleWin(player, winnerCombo);
      return;
    }

    // Check tie
    if (!_board.contains(PlayerType.none)) {
      _handleTie();
      return;
    }

    // Switch turn
    setState(() {
      _currentTurn = (_currentTurn == PlayerType.x) ? PlayerType.o : PlayerType.x;
      _updateStatusMessage();
    });
  }

  List<int>? _checkWinner() {
    for (final combo in _winningCombos) {
      final a = _board[combo[0]];
      final b = _board[combo[1]];
      final c = _board[combo[2]];
      if (a != PlayerType.none && a == b && b == c) {
        return combo;
      }
    }
    return null;
  }

  void _handleWin(PlayerType winner, List<int> combo) {
    try {
      HapticFeedback.heavyImpact();
    } catch (_) {}

    setState(() {
      _isGameOver = true;
      _winningLine = combo;
      if (winner == PlayerType.x) {
        _scoreP1++;
        _statusMessage = _mode == GameMode.solo ? 'Victory! You Won! ⚡' : 'Player 1 (X) Wins! ⚡';
      } else {
        _scoreP2++;
        _statusMessage = _mode == GameMode.solo ? 'Cyber AI Wins! 🔥' : 'Player 2 (O) Wins! 🔥';
      }
    });
  }

  void _handleTie() {
    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}
    setState(() {
      _isGameOver = true;
      _scoreTies++;
      _statusMessage = 'Epic Draw! Well Played 🤝';
    });
  }

  void _triggerAiMove() {
    setState(() {
      _isAiThinking = true;
    });

    Timer(const Duration(milliseconds: 450), () {
      if (!mounted || _isGameOver) return;
      final bestMove = _computeBestAiMove();
      setState(() {
        _isAiThinking = false;
      });
      if (bestMove != -1) {
        _makeMove(bestMove, PlayerType.o);
      }
    });
  }

  int _computeBestAiMove() {
    final emptyIndices = <int>[];
    for (int i = 0; i < 9; i++) {
      if (_board[i] == PlayerType.none) emptyIndices.add(i);
    }
    if (emptyIndices.isEmpty) return -1;

    // 1. Can AI win immediately?
    for (final idx in emptyIndices) {
      _board[idx] = PlayerType.o;
      if (_checkWinner() != null) {
        _board[idx] = PlayerType.none;
        return idx;
      }
      _board[idx] = PlayerType.none;
    }

    // 2. Can player win on next move? Block them!
    for (final idx in emptyIndices) {
      _board[idx] = PlayerType.x;
      if (_checkWinner() != null) {
        _board[idx] = PlayerType.none;
        return idx;
      }
      _board[idx] = PlayerType.none;
    }

    // 3. If Hard Mode: Take Center (4)
    if (_isAiHard && _board[4] == PlayerType.none) {
      return 4;
    }

    // 4. Take corners [0, 2, 6, 8]
    final corners = [0, 2, 6, 8].where((c) => _board[c] == PlayerType.none).toList();
    if (_isAiHard && corners.isNotEmpty) {
      return corners[Random().nextInt(corners.length)];
    }

    // 5. Random fallback
    return emptyIndices[Random().nextInt(emptyIndices.length)];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0E17),
      appBar: AppBar(
        backgroundColor: const Color(0xFF141624),
        elevation: 0,
        title: const Text(
          'Neon Grid Clash ⚡',
          style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: Colors.purpleAccent),
            tooltip: 'Reset Scores',
            onPressed: _resetScores,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Mode Segmented Bar
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFF1B1D2F),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildModeTab(
                      title: 'Solo (vs AI)',
                      icon: Icons.smart_toy_rounded,
                      isActive: _mode == GameMode.solo,
                      onTap: () {
                        setState(() {
                          _mode = GameMode.solo;
                          _resetBoard();
                        });
                      },
                    ),
                  ),
                  Expanded(
                    child: _buildModeTab(
                      title: '2-Player Duel',
                      icon: Icons.people_alt_rounded,
                      isActive: _mode == GameMode.twoPlayer,
                      onTap: () {
                        setState(() {
                          _mode = GameMode.twoPlayer;
                          _resetBoard();
                        });
                      },
                    ),
                  ),
                ],
              ),
            ),

            // AI Difficulty toggle (Solo mode only)
            if (_mode == GameMode.solo)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Difficulty: ', style: TextStyle(color: Colors.white60, fontSize: 12)),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _isAiHard = !_isAiHard;
                          _resetBoard();
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: _isAiHard ? Colors.redAccent.withOpacity(0.2) : Colors.cyanAccent.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _isAiHard ? Colors.redAccent : Colors.cyanAccent,
                          ),
                        ),
                        child: Text(
                          _isAiHard ? 'Cyber Master 🔥' : 'Casual Bot 🤖',
                          style: TextStyle(
                            color: _isAiHard ? Colors.redAccent : Colors.cyanAccent,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Scoreboard
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF1E1638),
                    const Color(0xFF131D38),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildScoreCard(
                    name: _mode == GameMode.solo ? 'YOU (X)' : 'P1 (X)',
                    score: _scoreP1,
                    color: Colors.cyanAccent,
                    isActive: !_isGameOver && _currentTurn == PlayerType.x,
                  ),
                  Container(width: 1, height: 36, color: Colors.white12),
                  _buildScoreCard(
                    name: 'DRAWS',
                    score: _scoreTies,
                    color: Colors.white70,
                    isActive: false,
                  ),
                  Container(width: 1, height: 36, color: Colors.white12),
                  _buildScoreCard(
                    name: _mode == GameMode.solo ? 'CYBER AI' : 'P2 (O)',
                    score: _scoreP2,
                    color: const Color(0xFFFF2E93),
                    isActive: !_isGameOver && _currentTurn == PlayerType.o,
                  ),
                ],
              ),
            ),

            // Status message
            Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              decoration: BoxDecoration(
                color: _isGameOver ? Colors.purpleAccent.withOpacity(0.2) : Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: _isGameOver ? Colors.purpleAccent : Colors.white.withOpacity(0.1),
                ),
              ),
              child: Text(
                _statusMessage,
                style: TextStyle(
                  color: _isGameOver ? Colors.amberAccent : Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ),

            // 3x3 Grid Board
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: 1.0,
                  child: Container(
                    margin: const EdgeInsets.all(24),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF141524),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.purpleAccent.withOpacity(0.3), width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.purpleAccent.withOpacity(0.15),
                          blurRadius: 24,
                          spreadRadius: 2,
                        )
                      ],
                    ),
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                      ),
                      itemCount: 9,
                      itemBuilder: (context, index) {
                        final type = _board[index];
                        final isWinningCell = _winningLine != null && _winningLine!.contains(index);

                        return GestureDetector(
                          onTap: () => _onCellTapped(index),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            decoration: BoxDecoration(
                              color: isWinningCell
                                  ? Colors.purple.shade900.withOpacity(0.8)
                                  : const Color(0xFF1C1E32),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isWinningCell
                                    ? Colors.amberAccent
                                    : (type != PlayerType.none ? Colors.white24 : Colors.white.withOpacity(0.06)),
                                width: isWinningCell ? 2.5 : 1.2,
                              ),
                              boxShadow: isWinningCell
                                  ? [
                                      const BoxShadow(
                                        color: Colors.amberAccent,
                                        blurRadius: 16,
                                        spreadRadius: 2,
                                      )
                                    ]
                                  : null,
                            ),
                            child: Center(
                              child: _buildCellSymbol(type),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),

            // Play Again Button (Shown on Game Over)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _isGameOver ? Colors.purpleAccent : const Color(0xFF26283C),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: _isGameOver ? 8 : 0,
                ),
                onPressed: _resetBoard,
                icon: const Icon(Icons.replay_rounded, size: 20),
                label: Text(
                  _isGameOver ? 'Play Again ⚡' : 'Restart Board',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeTab({
    required String title,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? Colors.purpleAccent : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: isActive ? Colors.white : Colors.white60),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                color: isActive ? Colors.white : Colors.white60,
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScoreCard({
    required String name,
    required int score,
    required Color color,
    required bool isActive,
  }) {
    return Column(
      children: [
        Text(
          name,
          style: TextStyle(
            color: isActive ? color : Colors.white60,
            fontSize: 11,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '$score',
          style: TextStyle(
            color: color,
            fontSize: 22,
            fontWeight: FontWeight.w900,
            shadows: [
              Shadow(color: color.withOpacity(0.5), blurRadius: 10),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCellSymbol(PlayerType type) {
    if (type == PlayerType.x) {
      return const Text(
        '✕',
        style: TextStyle(
          color: Colors.cyanAccent,
          fontSize: 46,
          fontWeight: FontWeight.w900,
          shadows: [
            Shadow(color: Colors.cyanAccent, blurRadius: 18),
          ],
        ),
      );
    } else if (type == PlayerType.o) {
      return const Text(
        '○',
        style: TextStyle(
          color: Color(0xFFFF2E93),
          fontSize: 48,
          fontWeight: FontWeight.w900,
          shadows: [
            Shadow(color: Color(0xFFFF2E93), blurRadius: 18),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }
}
