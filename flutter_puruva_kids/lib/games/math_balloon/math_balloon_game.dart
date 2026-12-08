import 'dart:math';
import 'package:flutter/material.dart';
import '../game_registry.dart';
import '../../services/livekit_game_sync_service.dart';

class MathBalloonGame extends BaseGame {
  @override
  String get id => 'math_balloon';
  @override
  String get title => 'Math Balloon Pop';
  @override
  String get subtitle => 'Ages 4–9 • Pop the Right Number Balloon!';
  @override
  String get category => 'Math & Logic';
  @override
  IconData get icon => Icons.calculate_rounded;
  @override
  List<Color> get gradient => const [Color(0xFFF59E0B), Color(0xFFEF4444)];
  @override
  Widget buildGameScreen(BuildContext context) => const _MathBalloonScreen();
}

class _MathBalloonScreen extends StatefulWidget {
  const _MathBalloonScreen();
  @override
  State<_MathBalloonScreen> createState() => _MathBalloonScreenState();
}

class _MathBalloonScreenState extends State<_MathBalloonScreen> {
  final _rng = Random();
  int _a = 2, _b = 3, _score = 0;
  List<int> _options = [4, 5, 6, 7];
  String _feedback = '';

  @override
  void initState() {
    super.initState();
    _nextRound();
  }

  void _nextRound() {
    _a = _rng.nextInt(9) + 1;
    _b = _rng.nextInt(9) + 1;
    final ans = _a + _b;
    final set = <int>{ans};
    while (set.length < 4) {
      set.add((ans + _rng.nextInt(7) - 3).clamp(2, 20));
    }
    _options = set.toList()..shuffle(_rng);
  }

  void _tapBalloon(int val) {
    final ans = _a + _b;
    setState(() {
      if (val == ans) {
        _score += 10;
        _feedback = 'Pop! $_a + $_b = $ans! 🎉';
        _nextRound();
      } else {
        _feedback = 'Oops! Try another balloon!';
      }
    });
    LiveKitGameSyncService.instance.sendScoreUpdate('math_balloon', _score);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0F19),
      appBar: AppBar(title: const Text('Math Balloon Pop 🎈')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Score: $_score ⭐', style: const TextStyle(color: Colors.amber, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            Text('$_a + $_b = ?', style: const TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w900)),
            const SizedBox(height: 28),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              alignment: WrapAlignment.center,
              children: _options.map((opt) {
                return ElevatedButton(
                  onPressed: () => _tapBalloon(opt),
                  style: ElevatedButton.styleFrom(
                    shape: const CircleBorder(),
                    padding: const EdgeInsets.all(26),
                    backgroundColor: Colors.deepOrangeAccent,
                    foregroundColor: Colors.white,
                  ),
                  child: Text('$opt', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),
            Text(_feedback, style: const TextStyle(color: Colors.greenAccent, fontSize: 16, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
