import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../game_registry.dart';

class SecretCrushGame extends BaseGame {
  @override
  String get id => 'secret_crush';

  @override
  String get title => 'Secret Crush Fortune';

  @override
  String get subtitle => 'Draw mystical romantic cards & uncover sweet love fortunes!';

  @override
  String get category => 'Flirty & Fun ✨';

  @override
  IconData get icon => Icons.auto_awesome_rounded;

  @override
  List<Color> get gradient => [const Color(0xFF8B5CF6), const Color(0xFFD946EF), const Color(0xFFF43F5E)];

  @override
  Widget buildGameScreen(BuildContext context) => const SecretCrushScreen();
}

class SecretCrushScreen extends StatefulWidget {
  const SecretCrushScreen({super.key});

  @override
  State<SecretCrushScreen> createState() => _SecretCrushScreenState();
}

class _SecretCrushScreenState extends State<SecretCrushScreen> {
  int? _selectedCardIndex;
  bool _isRevealed = false;

  static const List<Map<String, String>> _crushFortunes = [
    {
      'title': 'The Destiny Rose 🌹',
      'fortune': 'Your partner secretly adores your smile and thinks of you right before falling asleep.',
      'blessing': 'High Romantic Attraction Today',
    },
    {
      'title': 'The Moonlit Bond 🌙',
      'fortune': 'A sweet late-night deep talk between you two will unlock lifelong emotional closeness.',
      'blessing': 'Spiritual Soul Alignment',
    },
    {
      'title': 'The Golden Key 🗝️',
      'fortune': 'Your voice creates an instant calming sanctuary for your partner. Keep speaking softly.',
      'blessing': 'Heart Resonance Overload',
    },
    {
      'title': 'The Cupids Arrow 💘',
      'fortune': 'A surprise compliment from you today will leave your partner blushing for hours!',
      'blessing': 'Magnetic Romance In Flight',
    },
  ];

  void _drawCard(int idx) {
    if (_isRevealed) return;
    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}

    setState(() {
      _selectedCardIndex = idx;
      _isRevealed = true;
    });
  }

  void _reset() {
    setState(() {
      _selectedCardIndex = null;
      _isRevealed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D0614),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Secret Crush Fortune', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded, color: Colors.pinkAccent), onPressed: _reset),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Column(
            children: [
              const Text(
                'Choose a Mystical Love Card',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white),
              ),
              const SizedBox(height: 6),
              const Text(
                'Tap any card to reveal your secret romantic aura and destiny!',
                style: TextStyle(fontSize: 12, color: Colors.white60),
              ),
              const SizedBox(height: 24),

              // 4 Mystical Cards Grid
              Expanded(
                child: GridView.builder(
                  itemCount: 4,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                    childAspectRatio: 0.82,
                  ),
                  itemBuilder: (ctx, i) {
                    final isSelected = _selectedCardIndex == i;
                    return GestureDetector(
                      onTap: () => _drawCard(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 350),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: isSelected
                                ? [const Color(0xFFD946EF), const Color(0xFF8B5CF6)]
                                : [const Color(0xFF1F1235), const Color(0xFF0F061F)],
                          ),
                          border: Border.all(
                            color: isSelected ? Colors.pinkAccent : Colors.white12,
                            width: isSelected ? 2.5 : 1,
                          ),
                          boxShadow: [
                            if (isSelected)
                              BoxShadow(color: Colors.pinkAccent.withOpacity(0.4), blurRadius: 20, spreadRadius: 2),
                          ],
                        ),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                isSelected ? Icons.auto_awesome_rounded : Icons.star_border_rounded,
                                size: 40,
                                color: isSelected ? Colors.white : Colors.purpleAccent,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                isSelected ? 'REVEALED' : 'CARD #${i + 1}',
                                style: TextStyle(
                                  color: isSelected ? Colors.white : Colors.white70,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              if (_isRevealed && _selectedCardIndex != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(colors: [Color(0xFF581C87), Color(0xFF831843)]),
                    boxShadow: [
                      BoxShadow(color: Colors.purpleAccent.withOpacity(0.3), blurRadius: 25),
                    ],
                  ),
                  child: Column(
                    children: [
                      Text(
                        _crushFortunes[_selectedCardIndex!]['title']!,
                        style: const TextStyle(color: Colors.amberAccent, fontSize: 16, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '"${_crushFortunes[_selectedCardIndex!]['fortune']!}"',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, height: 1.35),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white12,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _crushFortunes[_selectedCardIndex!]['blessing']!,
                          style: const TextStyle(color: Colors.pinkAccent, fontSize: 11, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
