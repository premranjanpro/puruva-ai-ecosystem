import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../game_registry.dart';
import '../../services/livekit_game_sync_service.dart';

class AnimalSoundGame extends BaseGame {
  @override
  String get id => 'animal_sound';
  @override
  String get title => 'Animal Sound Match';
  @override
  String get subtitle => 'Ages 3–7 • Funny Animal Voices & Guess!';
  @override
  String get category => 'Funny & Nature';
  @override
  IconData get icon => Icons.pets_rounded;
  @override
  List<Color> get gradient => const [Color(0xFF10B981), Color(0xFF059669)];
  @override
  Widget buildGameScreen(BuildContext context) => const _AnimalSoundScreen();
}

class _AnimalSoundScreen extends StatefulWidget {
  const _AnimalSoundScreen();
  @override
  State<_AnimalSoundScreen> createState() => _AnimalSoundScreenState();
}

class _AnimalSoundScreenState extends State<_AnimalSoundScreen> {
  final _tts = FlutterTts();
  final _rng = Random();
  int _idx = 0, _score = 0;
  String _feedback = '';

  static const _animals = [
    {'name': 'Lion 🦁', 'sound': 'Roaaar! Grrrr! Jungle ka raja!'},
    {'name': 'Dog 🐶', 'sound': 'Woof Woof! Bhow Bhow!'},
    {'name': 'Cat 🐱', 'sound': 'Meow Meow! Doodh peeti hoon!'},
    {'name': 'Duck 🦆', 'sound': 'Quack Quack! Paani me tairti hoon!'},
    {'name': 'Cow 🐄', 'sound': 'Mooo! Meetha doodh deti hoon!'},
  ];

  void _pick(String chosen) {
    final target = _animals[_idx]['name']!;
    setState(() {
      if (chosen == target) {
        _score += 10;
        _feedback = 'Yay! It was $target! 🎉';
        _idx = _rng.nextInt(_animals.length);
      } else {
        _feedback = 'Haha, listen again and try!';
      }
    });
    LiveKitGameSyncService.instance.sendScoreUpdate('animal_sound', _score);
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cur = _animals[_idx];
    return Scaffold(
      backgroundColor: const Color(0xFF0B0F19),
      appBar: AppBar(title: const Text('Animal Sound Match 🐾')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Score: $_score ⭐', style: const TextStyle(color: Colors.amber, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: const Color(0xFF162421), borderRadius: BorderRadius.circular(18)),
              child: Text(cur['sound']!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () => _tts.speak(cur['sound']!),
              icon: const Icon(Icons.volume_up_rounded, color: Colors.greenAccent),
              label: const Text('Play Sound Clue', style: TextStyle(color: Colors.greenAccent)),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: _animals.map((a) => ActionChip(
                label: Text(a['name']!, style: const TextStyle(fontSize: 16)),
                onPressed: () => _pick(a['name']!),
              )).toList(),
            ),
            const SizedBox(height: 18),
            Text(_feedback, style: const TextStyle(color: Colors.amberAccent, fontSize: 16)),
          ],
        ),
      ),
    );
  }
}
