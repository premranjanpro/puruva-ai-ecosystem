import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'profile_match_model.dart';
import 'profile_match_quiz_screen.dart';

class ProfileMatchSetupScreen extends StatefulWidget {
  const ProfileMatchSetupScreen({super.key});

  @override
  State<ProfileMatchSetupScreen> createState() => _ProfileMatchSetupScreenState();
}

class _ProfileMatchSetupScreenState extends State<ProfileMatchSetupScreen> {
  final List<ProfileQuestion> _questions = ProfileMatchData.questions;
  final Map<int, int> _selectedAnswers = {};
  int _currentIndex = 0;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadExistingAnswers();
  }

  Future<void> _loadExistingAnswers() async {
    final existing = await ProfileMatchData.loadMyAnswers();
    if (mounted) {
      setState(() {
        _selectedAnswers.addAll(existing);
        _isLoading = false;
      });
    }
  }

  void _selectOption(int optionIndex) {
    try {
      HapticFeedback.selectionClick();
    } catch (_) {}
    setState(() {
      final currentQuestion = _questions[_currentIndex];
      _selectedAnswers[currentQuestion.id] = optionIndex;
    });
  }

  void _goToPrevious() {
    if (_currentIndex > 0) {
      setState(() {
        _currentIndex--;
      });
    }
  }

  Future<void> _goToNextOrFinish() async {
    final currentQuestion = _questions[_currentIndex];
    if (!_selectedAnswers.containsKey(currentQuestion.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an option to continue')),
      );
      return;
    }

    if (_currentIndex < _questions.length - 1) {
      setState(() {
        _currentIndex++;
      });
    } else {
      // Finished all 10 questions! Save!
      setState(() {
        _isSaving = true;
      });
      final success = await ProfileMatchData.saveMyAnswers(_selectedAnswers);
      setState(() {
        _isSaving = false;
      });

      if (!mounted) return;
      if (success) {
        _showSuccessDialog();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to save answers. Please try again.')),
        );
      }
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1F2E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Text('🎉', style: TextStyle(fontSize: 26)),
              SizedBox(width: 8),
              Text(
                'Profile Quiz Ready!',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: const Text(
            'Your 10 personal answers are locked in! Now your friends can guess your answers and test how well they truly know you.',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx); // Close dialog
                Navigator.pop(context); // Close setup screen
              },
              child: const Text('Back to Home', style: TextStyle(color: Colors.white60)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purpleAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProfileMatchQuizScreen(
                      targetUserName: 'Your Friend',
                      targetUserAnswers: _selectedAnswers,
                      isSelfTest: true,
                    ),
                  ),
                );
              },
              child: const Text('Preview Quiz', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFF10111A),
        body: Center(child: CircularProgressIndicator(color: Colors.purpleAccent)),
      );
    }

    final question = _questions[_currentIndex];
    final selectedOption = _selectedAnswers[question.id];
    final progress = (_currentIndex + 1) / _questions.length;

    return Scaffold(
      backgroundColor: const Color(0xFF0F101A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF161726),
        elevation: 0,
        title: const Text(
          'Who Knows Me Better? 💖',
          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Top Progress Tracker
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
                        '${(progress * 100).toInt()}% Done',
                        style: const TextStyle(color: Colors.purpleAccent, fontSize: 13, fontWeight: FontWeight.bold),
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

            // Question Box
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Category Badge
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

                    // Emoji & Question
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

                    // Options list
                    ...question.options.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final text = entry.value;
                      final isSelected = selectedOption == idx;

                      return GestureDetector(
                        onTap: () => _selectOption(idx),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            gradient: isSelected
                                ? LinearGradient(
                                    colors: [
                                      Colors.purple.shade900.withOpacity(0.8),
                                      Colors.indigo.shade900.withOpacity(0.8),
                                    ],
                                  )
                                : null,
                            color: isSelected ? null : const Color(0xFF1E1F2E),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected ? Colors.purpleAccent : Colors.white.withOpacity(0.08),
                              width: isSelected ? 1.8 : 1.0,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: Colors.purpleAccent.withOpacity(0.25),
                                      blurRadius: 10,
                                      spreadRadius: 1,
                                    )
                                  ]
                                : null,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isSelected ? Colors.purpleAccent : Colors.transparent,
                                  border: Border.all(
                                    color: isSelected ? Colors.purpleAccent : Colors.white38,
                                    width: 2,
                                  ),
                                ),
                                child: isSelected
                                    ? const Icon(Icons.check, size: 14, color: Colors.white)
                                    : null,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  text,
                                  style: TextStyle(
                                    color: isSelected ? Colors.white : Colors.white70,
                                    fontSize: 14.5,
                                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),

            // Bottom Navigation Controls
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF161726),
                border: Border(top: BorderSide(color: Colors.white.withOpacity(0.06))),
              ),
              child: Row(
                children: [
                  if (_currentIndex > 0) ...[
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.white.withOpacity(0.2)),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _goToPrevious,
                      icon: const Icon(Icons.arrow_back_ios_new, size: 14, color: Colors.white70),
                      label: const Text('Back', style: TextStyle(color: Colors.white70)),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: selectedOption != null ? const Color(0xFF8B5CF6) : Colors.white12,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: selectedOption != null ? 6 : 0,
                      ),
                      onPressed: _isSaving ? null : _goToNextOrFinish,
                      child: _isSaving
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : Text(
                              _currentIndex == _questions.length - 1 ? 'Save All 10 Answers 🎉' : 'Next Question ➔',
                              style: TextStyle(
                                color: selectedOption != null ? Colors.white : Colors.white38,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
