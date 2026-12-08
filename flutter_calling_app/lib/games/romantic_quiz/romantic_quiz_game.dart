import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../game_registry.dart';

class RomanticQuizGame extends BaseGame {
  @override
  String get id => 'romantic_quiz';

  @override
  String get title => 'Couple Romance Dilemma';

  @override
  String get subtitle => 'Romantic Would You Rather game to test desires & bond!';

  @override
  String get category => 'Couple Romance 💖';

  @override
  IconData get icon => Icons.volunteer_activism_rounded;

  @override
  List<Color> get gradient => [const Color(0xFFE11D48), const Color(0xFFBE185D), const Color(0xFF9333EA)];

  @override
  Widget buildGameScreen(BuildContext context) => const RomanticQuizScreen();
}

class RomanticQuizScreen extends StatefulWidget {
  const RomanticQuizScreen({super.key});

  @override
  State<RomanticQuizScreen> createState() => _RomanticQuizScreenState();
}

class _RomanticQuizScreenState extends State<RomanticQuizScreen> {
  int _currentIdx = 0;
  int _sweetVibesScore = 0;
  bool _isFinished = false;

  static const List<Map<String, dynamic>> _dilemmas = [
    {
      'question': 'How would you prefer to spend a romantic Saturday evening?',
      'optA': '🚗 Late night long drive with slow romantic melodies',
      'optB': '🕯️ Cozy rooftop candle light dinner under the stars',
    },
    {
      'question': 'Which sweet surprise would melt your heart faster?',
      'optA': '💌 A deeply heartfelt handwritten love letter',
      'optB': '🎂 Unexpected midnight surprise with flowers & chocolates',
    },
    {
      'question': 'What is your favorite type of sweet physical affection?',
      'optA': '✨ Gentle forehead kiss and playing with hair',
      'optB': '🤝 Interlocking fingers tightly while walking in the rain',
    },
    {
      'question': 'In a cute silly argument, who should apologize first?',
      'optA': '🥰 Whoever hugs first with a warm smile wins',
      'optB': '🍦 Let us order ice cream together and forget it instantly',
    },
    {
      'question': 'If we could teleport right now, where are we going?',
      'optA': '🏖️ Quiet serene beach listening to ocean waves',
      'optB': '🏔️ Cozy wooden cabin in snowy misty hills',
    },
  ];

  void _chooseOption(int optionIndex) {
    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}

    setState(() {
      _sweetVibesScore += (optionIndex == 0 ? 20 : 25);
      if (_currentIdx < _dilemmas.length - 1) {
        _currentIdx++;
      } else {
        _isFinished = true;
      }
    });
  }

  void _restart() {
    setState(() {
      _currentIdx = 0;
      _sweetVibesScore = 0;
      _isFinished = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = _dilemmas[_currentIdx];

    return Scaffold(
      backgroundColor: const Color(0xFF140A18),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Couple Romance Dilemma', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17)),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded, color: Colors.pinkAccent), onPressed: _restart),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: _isFinished
              ? _buildResultsView()
              : Column(
                  children: [
                    // Progress Indicator
                    Row(
                      children: List.generate(_dilemmas.length, (i) {
                        final isPassed = i <= _currentIdx;
                        return Expanded(
                          child: Container(
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(3),
                              color: isPassed ? Colors.pinkAccent : Colors.white12,
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 24),

                    Text(
                      'QUESTION ${_currentIdx + 1} OF ${_dilemmas.length}',
                      style: const TextStyle(color: Colors.pinkAccent, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 1.5),
                    ),
                    const SizedBox(height: 14),

                    Text(
                      d['question'] as String,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white, height: 1.35),
                    ),
                    const Spacer(),

                    // Option A
                    _buildOptionCard(
                      label: 'OPTION A',
                      text: d['optA'] as String,
                      color: const Color(0xFFF43F5E),
                      onTap: () => _chooseOption(0),
                    ),
                    const SizedBox(height: 16),

                    // "OR" Divider
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white10,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text('OR', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w900, fontSize: 12)),
                    ),
                    const SizedBox(height: 16),

                    // Option B
                    _buildOptionCard(
                      label: 'OPTION B',
                      text: d['optB'] as String,
                      color: const Color(0xFFA855F7),
                      onTap: () => _chooseOption(1),
                    ),
                    const Spacer(),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildOptionCard({required String label, required String text, required Color color, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            colors: [color.withOpacity(0.35), color.withOpacity(0.12)],
          ),
          border: Border.all(color: color.withOpacity(0.6), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.18),
              blurRadius: 15,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: Column(
          children: [
            Text(label, style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
            const SizedBox(height: 8),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold, height: 1.3),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsView() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(
            colors: [Color(0xFF831843), Color(0xFF4C0519)],
          ),
          border: Border.all(color: Colors.pinkAccent.withOpacity(0.5)),
          boxShadow: [
            BoxShadow(color: Colors.pinkAccent.withOpacity(0.25), blurRadius: 25),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.favorite_rounded, color: Colors.pinkAccent, size: 64),
            const SizedBox(height: 12),
            const Text(
              'Romantic Desire Synced! 💖',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your romantic affinity is deeply heartwarming and pure. Share these answers with your partner on the voice call!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _restart,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.pinkAccent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Play Again with Partner', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}
