import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../game_registry.dart';

class LoveChemistryGame extends BaseGame {
  @override
  String get id => 'love_chemistry';

  @override
  String get title => 'Love Chemistry & Truth Dare';

  @override
  String get subtitle => 'Calculate couple love score & unlock sweet romantic truth/dares!';

  @override
  String get category => 'Couple Romance 💖';

  @override
  IconData get icon => Icons.favorite_rounded;

  @override
  List<Color> get gradient => [const Color(0xFFF43F5E), const Color(0xFFEC4899), const Color(0xFFA855F7)];

  @override
  Widget buildGameScreen(BuildContext context) => const LoveChemistryScreen();
}

class LoveChemistryScreen extends StatefulWidget {
  const LoveChemistryScreen({super.key});

  @override
  State<LoveChemistryScreen> createState() => _LoveChemistryScreenState();
}

class _LoveChemistryScreenState extends State<LoveChemistryScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _name1Controller = TextEditingController(text: 'You');
  final TextEditingController _name2Controller = TextEditingController(text: 'Crush / Partner');

  int? _loveScore;
  String _loveVerdict = '';
  String? _currentTruth;
  String? _currentDare;
  bool _isCalculating = false;

  late AnimationController _heartAnimController;

  static const List<String> _truthQuestions = [
    'What was the very first impression you had of me?',
    'What is your idea of a perfect romantic night out?',
    'What is the sweetest compliment anyone has ever given you?',
    'If we had one full day together with no phones, where would we go?',
    'What is one song that always makes you think of love?',
    'Do you believe in love at first sight, or love after deep conversation?',
    'What is a cute little habit of mine you secretly like?',
    'Late night walks under the moonlight or cozy movie nights under a blanket?',
  ];

  static const List<String> _dareChallenges = [
    'Sing 2 lines of your favorite romantic Hindi/English song right now!',
    'Send a 🌹 rose or heart gift to your partner in the chat.',
    'Say "Aap bohot pyare ho" with your sweetest voice!',
    'Give your partner a 10-second poetic compliment straight from the heart.',
    'Whisper a cute secret nickname you would give your partner.',
    'Tell a 30-second romantic mini-story where both of you are the main heroes.',
  ];

  @override
  void initState() {
    super.initState();
    _heartAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _name1Controller.dispose();
    _name2Controller.dispose();
    _heartAnimController.dispose();
    super.dispose();
  }

  void _calculateCompatibility() {
    final n1 = _name1Controller.text.trim();
    final n2 = _name2Controller.text.trim();
    if (n1.isEmpty || n2.isEmpty) return;

    setState(() => _isCalculating = true);
    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}

    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      // Deterministic fun calculation with high romantic bias (78% - 99%)
      final hash = (n1.toLowerCase().hashCode ^ n2.toLowerCase().hashCode).abs();
      final score = 78 + (hash % 22);

      String verdict;
      if (score >= 95) {
        verdict = '🔥 Soulmates! Your chemistry is off the charts!';
      } else if (score >= 88) {
        verdict = '💖 True Lovers! Deep spiritual connection & sweet vibes.';
      } else {
        verdict = '✨ Romantic Sparks! Beautiful mutual attraction.';
      }

      setState(() {
        _loveScore = score;
        _loveVerdict = verdict;
        _isCalculating = false;
      });
    });
  }

  void _pickTruth() {
    try {
      HapticFeedback.lightImpact();
    } catch (_) {}
    final rng = Random();
    setState(() {
      _currentTruth = _truthQuestions[rng.nextInt(_truthQuestions.length)];
      _currentDare = null;
    });
  }

  void _pickDare() {
    try {
      HapticFeedback.lightImpact();
    } catch (_) {}
    final rng = Random();
    setState(() {
      _currentDare = _dareChallenges[rng.nextInt(_dareChallenges.length)];
      _currentTruth = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0715),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.favorite_rounded, color: Colors.pinkAccent, size: 20),
            SizedBox(width: 8),
            Text('Love Chemistry & Truth Dare', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Column(
          children: [
            // Couple Meter Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  colors: [const Color(0xFF831843).withOpacity(0.45), const Color(0xFF3B0764).withOpacity(0.5)],
                ),
                border: Border.all(color: Colors.pinkAccent.withOpacity(0.35)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.pinkAccent.withOpacity(0.15),
                    blurRadius: 20,
                    spreadRadius: 2,
                  )
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _name1Controller,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          decoration: InputDecoration(
                            labelText: 'Your Name',
                            labelStyle: const TextStyle(color: Colors.pinkAccent),
                            prefixIcon: const Icon(Icons.person_rounded, color: Colors.pinkAccent, size: 18),
                            filled: true,
                            fillColor: Colors.white.withOpacity(0.06),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ScaleTransition(
                        scale: Tween(begin: 0.9, end: 1.15).animate(CurvedAnimation(parent: _heartAnimController, curve: Curves.easeInOut)),
                        child: const Icon(Icons.favorite_rounded, color: Colors.pinkAccent, size: 30),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _name2Controller,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          decoration: InputDecoration(
                            labelText: 'Partner / Crush',
                            labelStyle: const TextStyle(color: Colors.purpleAccent),
                            prefixIcon: const Icon(Icons.favorite_outline_rounded, color: Colors.purpleAccent, size: 18),
                            filled: true,
                            fillColor: Colors.white.withOpacity(0.06),
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _isCalculating ? null : _calculateCompatibility,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.pinkAccent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 8,
                    ),
                    icon: _isCalculating
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: Text(_isCalculating ? 'Reading Aura...' : 'Calculate Love Chemistry 💖', style: const TextStyle(fontWeight: FontWeight.w900)),
                  ),
                  if (_loveScore != null) ...[
                    const SizedBox(height: 18),
                    Text(
                      '$_loveScore%',
                      style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: Colors.pinkAccent, letterSpacing: -1),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _loveVerdict,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Romantic Truth & Dare Section
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Romantic Truth & Dare 🌹',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white),
              ),
            ),
            const SizedBox(height: 6),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Play with your voice partner or crush to break the ice & ignite sweet conversation!',
                style: TextStyle(fontSize: 12, color: Colors.white60),
              ),
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _pickTruth,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.cyan.shade900.withOpacity(0.5),
                      foregroundColor: Colors.cyanAccent,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: const BorderSide(color: Colors.cyanAccent),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    icon: const Icon(Icons.lightbulb_rounded),
                    label: const Text('Ask Truth 💭', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _pickDare,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.pink.shade900.withOpacity(0.5),
                      foregroundColor: Colors.pinkAccent,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      side: const BorderSide(color: Colors.pinkAccent),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    icon: const Icon(Icons.local_fire_department_rounded),
                    label: const Text('Romantic Dare 💋', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),

            if (_currentTruth != null) ...[
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.cyanAccent.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.cyanAccent.withOpacity(0.5)),
                ),
                child: Column(
                  children: [
                    const Text('TRUTH QUESTION', style: TextStyle(color: Colors.cyanAccent, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                    const SizedBox(height: 8),
                    Text(
                      '"$_currentTruth"',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],

            if (_currentDare != null) ...[
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.pinkAccent.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.pinkAccent.withOpacity(0.5)),
                ),
                child: Column(
                  children: [
                    const Text('ROMANTIC DARE', style: TextStyle(color: Colors.pinkAccent, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                    const SizedBox(height: 8),
                    Text(
                      '"$_currentDare"',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}
