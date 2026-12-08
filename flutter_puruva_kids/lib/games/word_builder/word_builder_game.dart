import 'dart:math';
import 'package:flutter/material.dart';
import '../game_registry.dart';
import '../../services/livekit_game_sync_service.dart';

class WordBuilderGame extends BaseGame {
  @override
  String get id => 'word_builder';
  @override
  String get title => 'Word Builder';
  @override
  String get subtitle => 'Ages 5–10 • Tap Letters to Spell Words!';
  @override
  String get category => 'Language & Speaking';
  @override
  IconData get icon => Icons.spellcheck_rounded;
  @override
  List<Color> get gradient => const [Color(0xFF8B5CF6), Color(0xFFEC4899)];
  @override
  Widget buildGameScreen(BuildContext context) => const _WordBuilderScreen();
}

class _WordBuilderScreen extends StatefulWidget {
  const _WordBuilderScreen();
  @override
  State<_WordBuilderScreen> createState() => _WordBuilderScreenState();
}

class _WordBuilderScreenState extends State<_WordBuilderScreen> {
  static const _words = [
    {'word': 'CAT', 'hint': '🐱 Meow Meow!'},
    {'word': 'DOG', 'hint': '🐶 Woof Woof!'},
    {'word': 'LION', 'hint': '🦁 King of Jungle!'},
    {'word': 'SUN', 'hint': '☀️ Bright in the sky!'},
    {'word': 'TREE', 'hint': '🌳 Gives us shade & fruit!'},
  ];

  int _idx = 0, _score = 0;
  String _built = '';
  List<String> _letters = [];

  @override
  void initState() {
    super.initState();
    _loadWord();
  }

  void _loadWord() {
    _built = '';
    _letters = _words[_idx]['word']!.split('')..shuffle(Random());
  }

  void _tapLetter(String ch) {
    final target = _words[_idx]['word']!;
    setState(() {
      _built += ch;
      if (_built == target) {
        _score += 15;
        _idx = (_idx + 1) % _words.length;
        _loadWord();
      } else if (!target.startsWith(_built)) {
        _built = '';
      }
    });
    LiveKitGameSyncService.instance.sendScoreUpdate('word_builder', _score);
  }

  @override
  Widget build(BuildContext context) {
    final cur = _words[_idx];
    return Scaffold(
      backgroundColor: const Color(0xFF0B0F19),
      appBar: AppBar(title: const Text('Word Builder 🔤')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Score: $_score ⭐', style: const TextStyle(color: Colors.amber, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Text(cur['hint']!, style: const TextStyle(color: Colors.white70, fontSize: 22)),
            const SizedBox(height: 20),
            Text(_built.isEmpty ? '_ ' * cur['word']!.length : _built, style: const TextStyle(color: Colors.cyanAccent, fontSize: 36, letterSpacing: 6, fontWeight: FontWeight.w900)),
            const SizedBox(height: 28),
            Wrap(
              spacing: 12,
              children: _letters.map((ch) => ElevatedButton(
                onPressed: () => _tapLetter(ch),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1), foregroundColor: Colors.white),
                child: Text(ch, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              )).toList(),
            ),
            const SizedBox(height: 16),
            TextButton(onPressed: () => setState(() => _built = ''), child: const Text('Reset Word')),
          ],
        ),
      ),
    );
  }
}
