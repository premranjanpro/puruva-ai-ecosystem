import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../game_registry.dart';
import '../../services/livekit_game_sync_service.dart';

class SpeakShineGame extends BaseGame {
  @override
  String get id => 'speak_shine';
  @override
  String get title => 'Speak & Shine';
  @override
  String get subtitle => 'Ages 3–9 • Hindi & English Speaking Practice';
  @override
  String get category => 'Language & Speaking';
  @override
  IconData get icon => Icons.record_voice_over_rounded;
  @override
  List<Color> get gradient => const [Color(0xFF0EA5E9), Color(0xFF6366F1)];
  @override
  Widget buildGameScreen(BuildContext context) => const _SpeakShineScreen();
}

class _SpeakShineScreen extends StatefulWidget {
  const _SpeakShineScreen();
  @override
  State<_SpeakShineScreen> createState() => _SpeakShineScreenState();
}

class _SpeakShineScreenState extends State<_SpeakShineScreen> {
  final _tts = FlutterTts();
  int _idx = 0;
  int _score = 0;

  static const _cards = [
    {'en': 'Apple', 'hi': 'सेब (Seb)', 'say': 'A for Apple! Seb!'},
    {'en': 'Lion', 'hi': 'शेर (Sher)', 'say': 'L for Lion! Jungle ka raja Sher!'},
    {'en': 'Sun', 'hi': 'सूरज (Suraj)', 'say': 'S for Sun! Chamakta Suraj!'},
    {'en': 'Water', 'hi': 'पानी (Paani)', 'say': 'W for Water! Saaf Paani!'},
    {'en': 'Friend', 'hi': 'दोस्त (Dost)', 'say': 'F for Friend! Pyara Dost!'},
  ];

  Future<void> _speak(String text, {String lang = 'en-IN'}) async {
    await _tts.setLanguage(lang);
    await _tts.setSpeechRate(0.45);
    await _tts.speak(text);
  }

  void _markPracticed() {
    setState(() {
      _score += 10;
      _idx = (_idx + 1) % _cards.length;
    });
    LiveKitGameSyncService.instance.sendScoreUpdate('speak_shine', _score);
    _speak(_cards[_idx]['say']!);
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final card = _cards[_idx];
    return Scaffold(
      backgroundColor: const Color(0xFF0B0F19),
      appBar: AppBar(title: const Text('Speak & Shine (Hindi + English)')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Stars Score: $_score ⭐', style: const TextStyle(color: Colors.amber, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF171C36),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.lightBlueAccent.withOpacity(0.4)),
              ),
              child: Column(
                children: [
                  Text(card['en']!, style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  Text(card['hi']!, style: const TextStyle(color: Colors.cyanAccent, fontSize: 22, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _speak(card['en']!, lang: 'en-IN'),
                  icon: const Icon(Icons.volume_up_rounded),
                  label: const Text('Hear English'),
                ),
                ElevatedButton.icon(
                  onPressed: () => _speak(card['hi']!, lang: 'hi-IN'),
                  icon: const Icon(Icons.volume_up_rounded),
                  label: const Text('Hear Hindi'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _markPracticed,
              icon: const Icon(Icons.check_circle_rounded),
              label: const Text('I Spoke It! (+10 Stars)'),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14)),
            ),
          ],
        ),
      ),
    );
  }
}
