import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'profile_match_model.dart';
import 'profile_match_setup_screen.dart';

class ProfileMatchQuizScreen extends StatefulWidget {
  final String targetUserName;
  final Map<int, int>? targetUserAnswers;
  final bool isSelfTest;

  const ProfileMatchQuizScreen({
    super.key,
    required this.targetUserName,
    this.targetUserAnswers,
    this.isSelfTest = false,
  });

  @override
  State<ProfileMatchQuizScreen> createState() => _ProfileMatchQuizScreenState();
}

class _ProfileMatchQuizScreenState extends State<ProfileMatchQuizScreen> {
  final List<ProfileQuestion> _questions = ProfileMatchData.questions;
  final Map<int, int> _effectiveTargetAnswers = {};
  final Map<int, int> _userGuesses = {};

  int _currentIndex = 0;
  int? _lastSelectedOption;
  bool _isAnswerRevealed = false;
  bool _isQuizCompleted = false;
  ProfileMatchScore? _finalScore;

  @override
  void initState() {
    super.initState();
    _initTargetAnswers();
  }

  void _initTargetAnswers() {
    if (widget.targetUserAnswers != null && widget.targetUserAnswers!.isNotEmpty) {
      _effectiveTargetAnswers.addAll(widget.targetUserAnswers!);
    } else {
      // Default fallback answers if no custom answers exist yet
      // 0: Chai, 1: Beach, 0: Music, 0: Movie, 0: Gut, 0: Reels, 0: 3 days, 1: Food, 0: Teleport, 0: Rain
      final defaultAnswers = {
        1: 0,
        2: 1,
        3: 0,
        4: 0,
        5: 0,
        6: 0,
        7: 0,
        8: 1,
        9: 0,
        10: 0,
      };
      _effectiveTargetAnswers.addAll(defaultAnswers);
    }
  }

  void _handleOptionGuess(int optionIndex) {
    if (_isAnswerRevealed) return;

    final currentQ = _questions[_currentIndex];
    final actualAnswer = _effectiveTargetAnswers[currentQ.id] ?? 0;
    final isCorrect = (optionIndex == actualAnswer);

    try {
      if (isCorrect) {
        HapticFeedback.heavyImpact();
      } else {
        HapticFeedback.mediumImpact();
      }
    } catch (_) {}

    setState(() {
      _lastSelectedOption = optionIndex;
      _userGuesses[currentQ.id] = optionIndex;
      _isAnswerRevealed = true;
    });

    // Auto proceed to next question after 1.4s
    Timer(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      if (_currentIndex < _questions.length - 1) {
        setState(() {
          _currentIndex++;
          _lastSelectedOption = null;
          _isAnswerRevealed = false;
        });
      } else {
        // Compute final score
        final score = ProfileMatchData.calculateScore(
          actualAnswers: _effectiveTargetAnswers,
          guessedAnswers: _userGuesses,
        );
        setState(() {
          _finalScore = score;
          _isQuizCompleted = true;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F101A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF161726),
        elevation: 0,
        title: Text(
          _isQuizCompleted
              ? 'Match Results 💖'
              : 'Guessing ${widget.targetUserName}\'s Vibe',
          style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: _isQuizCompleted ? _buildResultsView() : _buildQuizView(),
      ),
    );
  }

  Widget _buildQuizView() {
    final question = _questions[_currentIndex];
    final actualAnswer = _effectiveTargetAnswers[question.id] ?? 0;
    final progress = (_currentIndex + 1) / _questions.length;

    return Column(
      children: [
        // Progress header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          color: const Color(0xFF161726),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Question ${_currentIndex + 1} of ${_questions.length}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    'Guess what they picked!',
                    style: const TextStyle(color: Colors.amberAccent, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress,
                  backgroundColor: Colors.white12,
                  valueColor: const AlwaysStoppedAnimation(Colors.purpleAccent),
                  minHeight: 6,
                ),
              ),
            ],
          ),
        ),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category tag
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.purpleAccent.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.purpleAccent.withOpacity(0.3)),
                  ),
                  child: Text(
                    question.category.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.purpleAccent,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Emoji + Question
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(question.emoji, style: const TextStyle(fontSize: 32)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        question.question,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // 4 Options
                ...question.options.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final text = entry.value;

                  Color cardBg = const Color(0xFF1E1F2E);
                  Color borderColor = Colors.white.withOpacity(0.08);
                  Widget? trailingIcon;

                  if (_isAnswerRevealed) {
                    if (idx == actualAnswer) {
                      // Correct answer card
                      cardBg = Colors.green.shade900.withOpacity(0.4);
                      borderColor = Colors.greenAccent;
                      trailingIcon = const Icon(Icons.check_circle_rounded, color: Colors.greenAccent, size: 22);
                    } else if (idx == _lastSelectedOption) {
                      // User guessed wrong here
                      cardBg = Colors.red.shade900.withOpacity(0.4);
                      borderColor = Colors.redAccent;
                      trailingIcon = const Icon(Icons.cancel_rounded, color: Colors.redAccent, size: 22);
                    }
                  }

                  return GestureDetector(
                    onTap: () => _handleOptionGuess(idx),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor, width: _isAnswerRevealed && (idx == actualAnswer || idx == _lastSelectedOption) ? 1.8 : 1.0),
                        boxShadow: _isAnswerRevealed && idx == actualAnswer
                            ? [
                                BoxShadow(
                                  color: Colors.greenAccent.withOpacity(0.2),
                                  blurRadius: 10,
                                  spreadRadius: 1,
                                )
                              ]
                            : null,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              text,
                              style: TextStyle(
                                color: _isAnswerRevealed && idx == actualAnswer
                                    ? Colors.greenAccent.shade100
                                    : (_isAnswerRevealed && idx == _lastSelectedOption ? Colors.redAccent.shade100 : Colors.white),
                                fontSize: 14.5,
                                fontWeight: _isAnswerRevealed && idx == actualAnswer ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                          ),
                          if (trailingIcon != null) trailingIcon,
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResultsView() {
    final score = _finalScore;
    if (score == null) return const SizedBox.shrink();

    final pct = score.matchPercentage;
    final tierTitle = score.tierTitle;
    final tierDesc = score.tierDescription;

    Color dialColor = Colors.purpleAccent;
    if (pct >= 80) {
      dialColor = Colors.pinkAccent;
    } else if (pct >= 60) {
      dialColor = Colors.purpleAccent;
    } else {
      dialColor = Colors.cyanAccent;
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          // Circular Match Dial Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF261D3B),
                  const Color(0xFF1B1D30),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: dialColor.withOpacity(0.3), width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: dialColor.withOpacity(0.2),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Column(
              children: [
                // Glowing circular ring
                Container(
                  width: 140,
                  height: 140,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: dialColor, width: 6),
                    boxShadow: [
                      BoxShadow(
                        color: dialColor.withOpacity(0.4),
                        blurRadius: 18,
                        spreadRadius: 4,
                      )
                    ],
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$pct%',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 36,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1,
                          ),
                        ),
                        const Text(
                          'MATCH',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  tierTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    tierDesc,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${score.correctMatches} of ${score.totalQuestions} Questions Matched',
                    style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Breakdown section
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Answers Breakdown',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 12),

          ..._questions.asMap().entries.map((entry) {
            final idx = entry.key;
            final q = entry.value;
            final isMatch = score.questionMatches[idx];
            final actualIdx = _effectiveTargetAnswers[q.id] ?? 0;
            final guessedIdx = _userGuesses[q.id] ?? 0;

            final actualText = q.options[actualIdx];
            final guessedText = q.options[guessedIdx];

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1B28),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isMatch ? Colors.greenAccent.withOpacity(0.3) : Colors.redAccent.withOpacity(0.3),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    isMatch ? Icons.check_circle_rounded : Icons.cancel_rounded,
                    color: isMatch ? Colors.greenAccent : Colors.redAccent,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${q.emoji} ${q.question}',
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        if (isMatch)
                          Text(
                            'Both picked: $actualText',
                            style: const TextStyle(color: Colors.greenAccent, fontSize: 12),
                          )
                        else ...[
                          Text(
                            'They picked: $actualText',
                            style: const TextStyle(color: Colors.amberAccent, fontSize: 12),
                          ),
                          Text(
                            'Your guess: $guessedText',
                            style: const TextStyle(color: Colors.white54, fontSize: 11),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),

          const SizedBox(height: 20),

          // Actions
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.white.withOpacity(0.2)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    setState(() {
                      _currentIndex = 0;
                      _lastSelectedOption = null;
                      _isAnswerRevealed = false;
                      _isQuizCompleted = false;
                      _finalScore = null;
                      _userGuesses.clear();
                    });
                  },
                  child: const Text('Try Again', style: TextStyle(color: Colors.white)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.purpleAccent,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ProfileMatchSetupScreen()),
                    );
                  },
                  child: const Text('Set My 10 Answers', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
