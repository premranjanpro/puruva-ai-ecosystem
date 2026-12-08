import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../game_registry.dart';

class SpeedTapGame extends BaseGame {
  @override
  String get id => 'speed_tap';

  @override
  String get title => 'Cyber Reflex Clash';

  @override
  String get subtitle => 'Speed Tap Reflex Duel vs AI or Friend';

  @override
  String get category => 'Reaction Rush';

  @override
  IconData get icon => Icons.bolt_rounded;

  @override
  List<Color> get gradient => const [Color(0xFF06B6D4), Color(0xFF3B82F6)];

  @override
  Widget buildGameScreen(BuildContext context) {
    return const SpeedTapScreen();
  }
}

class SpeedTapScreen extends StatefulWidget {
  const SpeedTapScreen({super.key});

  @override
  State<SpeedTapScreen> createState() => _SpeedTapScreenState();
}

class _SpeedTapScreenState extends State<SpeedTapScreen> with TickerProviderStateMixin {
  static const int _gameDuration = 25; // seconds
  int _secondsLeft = _gameDuration;
  Timer? _timer;
  bool _isPlaying = false;

  int _score = 0;
  int _combo = 0;
  int _maxCombo = 0;
  int _activeTargetIndex = 4;
  final Random _random = Random();

  late AnimationController _pulseController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.25).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  void _startGame() {
    setState(() {
      _score = 0;
      _combo = 0;
      _maxCombo = 0;
      _secondsLeft = _gameDuration;
      _isPlaying = true;
      _activeTargetIndex = _random.nextInt(9);
    });

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_secondsLeft <= 1) {
        t.cancel();
        _endGame();
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  void _endGame() {
    setState(() {
      _isPlaying = false;
    });
    try {
      HapticFeedback.heavyImpact();
    } catch (_) {}
    _showGameOverDialog();
  }

  void _onTargetTapped(int index) {
    if (!_isPlaying) return;

    if (index == _activeTargetIndex) {
      // Correct tap!
      _combo++;
      if (_combo > _maxCombo) _maxCombo = _combo;
      final points = 10 + (_combo * 2);
      _score += points;

      try {
        HapticFeedback.lightImpact();
      } catch (_) {}

      _pulseController.forward(from: 0.0);

      // Pick new target that is different from previous
      int next;
      do {
        next = _random.nextInt(9);
      } while (next == _activeTargetIndex);

      setState(() {
        _activeTargetIndex = next;
      });
    } else {
      // Miss tap
      _combo = 0;
      if (_score > 5) _score -= 5;
      try {
        HapticFeedback.mediumImpact();
      } catch (_) {}
      setState(() {});
    }
  }

  void _showGameOverDialog() {
    String rank = 'Cyber Rookie 🥉';
    if (_score >= 400) {
      rank = 'Quantum God 👑';
    } else if (_score >= 250) {
      rank = 'Neon Master ⚡';
    } else if (_score >= 120) {
      rank = 'Cyber Striker 🔥';
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF130E26),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFF06B6D4), width: 1.5),
        ),
        title: const Text(
          'TIME OVER! 🏁',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 20),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Final Score: $_score',
              style: const TextStyle(color: Color(0xFF06B6D4), fontSize: 28, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              'Max Combo: $_maxCombo Streak 🔥',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: Colors.white.withOpacity(0.08),
              ),
              child: Text(
                'Rank: $rank',
                style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF06B6D4),
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _startGame();
            },
            icon: const Icon(Icons.replay_rounded),
            label: const Text('Play Again', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text('Exit Game', style: TextStyle(color: Colors.white54)),
          )
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0717),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Cyber Reflex Clash ⚡',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              // Dashboard Metrics Header
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: const Color(0xFF161030),
                  border: Border.all(color: const Color(0xFF06B6D4).withOpacity(0.3)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF06B6D4).withOpacity(0.12),
                      blurRadius: 20,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        const Text('SCORE', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text('$_score', style: const TextStyle(color: Color(0xFF06B6D4), fontSize: 26, fontWeight: FontWeight.w900)),
                      ],
                    ),
                    Container(height: 35, width: 1, color: Colors.white24),
                    Column(
                      children: [
                        const Text('TIME LEFT', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text(
                          '${_secondsLeft}s',
                          style: TextStyle(
                            color: _secondsLeft <= 5 ? Colors.redAccent : Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    Container(height: 35, width: 1, color: Colors.white24),
                    Column(
                      children: [
                        const Text('COMBO', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text('${_combo}x', style: const TextStyle(color: Color(0xFFF59E0B), fontSize: 26, fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Instructions / Status
              Text(
                _isPlaying ? 'TAP THE GLOWING CYBER CORES AS FAST AS POSSIBLE!' : 'Tap "START CLASH" to begin 25s Reflex Rush!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _isPlaying ? Colors.white.withOpacity(0.8) : const Color(0xFF06B6D4),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),

              const SizedBox(height: 20),

              // 3x3 Glowing Target Grid
              Expanded(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: 9,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                    ),
                    itemBuilder: (ctx, i) {
                      final isActive = _isPlaying && i == _activeTargetIndex;
                      return GestureDetector(
                        onTapDown: (_) => _onTargetTapped(i),
                        child: AnimatedBuilder(
                          animation: _scaleAnimation,
                          builder: (context, child) {
                            return Transform.scale(
                              scale: isActive ? _scaleAnimation.value : 1.0,
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  color: isActive ? const Color(0xFF06B6D4) : const Color(0xFF161030),
                                  border: Border.all(
                                    color: isActive ? Colors.white : Colors.white.withOpacity(0.08),
                                    width: isActive ? 2.5 : 1,
                                  ),
                                  boxShadow: isActive
                                      ? [
                                          BoxShadow(
                                            color: const Color(0xFF06B6D4).withOpacity(0.7),
                                            blurRadius: 25,
                                            spreadRadius: 3,
                                          ),
                                          const BoxShadow(
                                            color: Colors.white38,
                                            blurRadius: 10,
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Center(
                                  child: isActive
                                      ? const Icon(Icons.bolt_rounded, color: Colors.black, size: 40)
                                      : Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Colors.white.withOpacity(0.12),
                                          ),
                                        ),
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Start / Restart Button
              if (!_isPlaying)
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF06B6D4),
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 8,
                    ),
                    onPressed: _startGame,
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.play_arrow_rounded, size: 28),
                        SizedBox(width: 8),
                        Text(
                          'START CLASH',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, letterSpacing: 1),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
