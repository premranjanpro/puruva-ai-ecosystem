import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/livekit_game_sync_service.dart';
import '../game_registry.dart';

class TriviaRushGame extends BaseGame {
  @override
  String get id => 'trivia_rush';

  @override
  String get title => 'Trivia Rush Blitz';

  @override
  String get subtitle => '10-second rapid-fire Bollywood, Pop & GK Quiz!';

  @override
  String get category => 'Rapid Quiz';

  @override
  IconData get icon => Icons.quiz_rounded;

  @override
  List<Color> get gradient => [const Color(0xFFF59E0B), const Color(0xFFEA580C), const Color(0xFFE11D48)];

  @override
  Widget buildGameScreen(BuildContext context) => const TriviaRushScreen();
}

class _TriviaQuestion {
  final String question;
  final List<String> options;
  final int correctIndex;
  final String funFact;

  const _TriviaQuestion({
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.funFact,
  });
}

class TriviaRushScreen extends StatefulWidget {
  const TriviaRushScreen({super.key});

  @override
  State<TriviaRushScreen> createState() => _TriviaRushScreenState();
}

class _TriviaRushScreenState extends State<TriviaRushScreen> {
  static const List<_TriviaQuestion> _allQuestions = [
    _TriviaQuestion(
      question: 'Film "Sholay" mein Gabbar Singh ka mashhoor dialogue kya tha?',
      options: ['Kitne aadmi the?', 'Mogambo khush hua!', 'Babu Moshai!', 'Don ko pakadna mushkil hai!'],
      correctIndex: 0,
      funFact: 'Kitne aadmi the? Sambha: Sarkar do!',
    ),
    _TriviaQuestion(
      question: 'Bharat ka National Animal (Rashtriya Pashu) kaun sa hai?',
      options: ['Lion (Sher)', 'Royal Bengal Tiger (Baagh)', 'Elephant (Haathi)', 'Leopard (Cheetah)'],
      correctIndex: 1,
      funFact: 'Royal Bengal Tiger ko 1973 mein national animal banaya gaya tha.',
    ),
    _TriviaQuestion(
      question: 'Film "3 Idiots" mein Rancho ka asal naam kya tha?',
      options: ['Farhan Qureshi', 'Chatur Ramalingam', 'Phunsukh Wangdu', 'Raju Rastogi'],
      correctIndex: 2,
      funFact: 'Rancho Ladakh mein 400 patents ke malik Phunsukh Wangdu nikle!',
    ),
    _TriviaQuestion(
      question: 'Cricket World Cup 1983 mein Bharat ke Captain kaun the?',
      options: ['Sunil Gavaskar', 'Kapil Dev', 'Mohinder Amarnath', 'Ravi Shastri'],
      correctIndex: 1,
      funFact: 'Kapil Dev ki captaincy mein India ne Lord\'s pe pehli baar World Cup jeeta.',
    ),
    _TriviaQuestion(
      question: 'Duniya ki sabse lambi river (nadi) kaun si hai?',
      options: ['Ganga', 'Amazon', 'Nile (Neel)', 'Yangtze'],
      correctIndex: 2,
      funFact: 'Nile River lagbhag 6,650 km lambi hai jo Egypt se hokar behti hai.',
    ),
    _TriviaQuestion(
      question: '"Pushpa: The Rise" mein Allu Arjun ka iconic gesture kya tha?',
      options: ['Thalaiva salute', 'Jhukega nahi saala', 'Aata maajhi satakli', 'Chashma ghumaana'],
      correctIndex: 1,
      funFact: 'Daadhi ke neeche haath pherte hue "Main jhukega nahi" pure desh mein trend ho gaya!',
    ),
    _TriviaQuestion(
      question: 'Computer ka dimaag (Brain of Computer) kise kaha jaata hai?',
      options: ['RAM', 'Hard Disk', 'CPU', 'Monitor'],
      correctIndex: 2,
      funFact: 'CPU (Central Processing Unit) har instruction process karta hai.',
    ),
    _TriviaQuestion(
      question: 'Suraj ki roshni (Sunlight) se hamare jism ko kaun sa Vitamin milta hai?',
      options: ['Vitamin A', 'Vitamin B12', 'Vitamin C', 'Vitamin D'],
      correctIndex: 3,
      funFact: 'Morning sunlight skin mein Vitamin D generate karne mein madad karti hai.',
    ),
    _TriviaQuestion(
      question: '"Mogambo Khush Hua" dialogue kis Bollywood movie ka hai?',
      options: ['Mr. India', 'Shahenshah', 'Agneepath', 'Deewar'],
      correctIndex: 0,
      funFact: 'Amrish Puri ka Mogambo role Indian cinema ka sabse iconic villain bana.',
    ),
    _TriviaQuestion(
      question: 'Solar System ka sabse bada grah (Largest Planet) kaun sa hai?',
      options: ['Earth (Prithvi)', 'Jupiter (Brihaspati)', 'Saturn (Shani)', 'Mars (Mangal)'],
      correctIndex: 1,
      funFact: 'Jupiter itna bada hai ki usme baki sabhi planets sama sakte hain!',
    ),
  ];

  late List<_TriviaQuestion> _quizQuestions;
  int _currentIndex = 0;
  int _score = 0;
  int _correctCount = 0;
  int _comboStreak = 0;
  int _bestCombo = 0;

  int? _selectedOption;
  bool _isAnswered = false;

  Timer? _countdownTimer;
  double _timeRemaining = 10.0; // 10 seconds per question
  bool _isFinished = false;

  @override
  void initState() {
    super.initState();
    _startQuiz();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _startQuiz() {
    _countdownTimer?.cancel();

    // Shuffle and pick 8 questions
    final list = List<_TriviaQuestion>.from(_allQuestions)..shuffle();
    _quizQuestions = list.take(8).toList();

    setState(() {
      _currentIndex = 0;
      _score = 0;
      _correctCount = 0;
      _comboStreak = 0;
      _bestCombo = 0;
      _selectedOption = null;
      _isAnswered = false;
      _isFinished = false;
    });

    _startQuestionTimer();
  }

  void _startQuestionTimer() {
    _countdownTimer?.cancel();
    _timeRemaining = 10.0;
    _selectedOption = null;
    _isAnswered = false;

    _countdownTimer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted) return;
      setState(() {
        _timeRemaining -= 0.1;
        if (_timeRemaining <= 0) {
          _timeRemaining = 0;
          _handleTimeOut();
        }
      });
    });
  }

  void _handleTimeOut() {
    _countdownTimer?.cancel();
    _isAnswered = true;
    _comboStreak = 0;
    HapticFeedback.mediumImpact();

    Future.delayed(const Duration(milliseconds: 1400), _nextQuestion);
  }

  void _selectAnswer(int optionIndex) {
    if (_isAnswered) return;

    _countdownTimer?.cancel();
    _selectedOption = optionIndex;
    _isAnswered = true;

    final q = _quizQuestions[_currentIndex];
    final isCorrect = optionIndex == q.correctIndex;

    if (isCorrect) {
      HapticFeedback.heavyImpact();
      _correctCount++;
      _comboStreak++;
      if (_comboStreak > _bestCombo) _bestCombo = _comboStreak;

      // Score: Base 100 + Speed points (up to 100) + Combo bonus
      final speedBonus = (_timeRemaining * 10).toInt();
      final comboBonus = _comboStreak * 25;
      _score += (100 + speedBonus + comboBonus);
      LiveKitGameSyncService.instance.sendScoreUpdate('trivia_rush', _score);
    } else {
      HapticFeedback.vibrate();
      _comboStreak = 0;
    }

    setState(() {});

    Future.delayed(const Duration(milliseconds: 1400), _nextQuestion);
  }

  void _nextQuestion() {
    if (!mounted) return;

    if (_currentIndex + 1 < _quizQuestions.length) {
      setState(() {
        _currentIndex++;
      });
      _startQuestionTimer();
    } else {
      setState(() {
        _isFinished = true;
      });
    }
  }

  String _getRankTitle() {
    final pct = (_correctCount / _quizQuestions.length) * 100;
    if (pct >= 85) return '👑 Trivia Emperor';
    if (pct >= 65) return '🧠 Sharp Genius';
    if (pct >= 45) return '🔥 Rising Star';
    return '🎮 Trivia Explorer';
  }

  @override
  Widget build(BuildContext context) {
    final q = _quizQuestions[_currentIndex];

    return Scaffold(
      backgroundColor: const Color(0xFF0C0A1D),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Trivia Blitz (${_currentIndex + 1}/${_quizQuestions.length})',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 17),
        ),
        actions: [
          IconButton(
            tooltip: 'Restart',
            icon: const Icon(Icons.refresh_rounded, color: Colors.amberAccent),
            onPressed: _startQuiz,
          ),
        ],
      ),
      body: Stack(
        children: [
          // Background ambient gradient
          Positioned(
            top: -40,
            right: -40,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFF59E0B).withOpacity(0.18),
              ),
            ),
          ),
          Positioned(
            bottom: -60,
            left: -60,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFE11D48).withOpacity(0.16),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Top HUD: Score & Streak
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.amberAccent.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.amberAccent.withOpacity(0.4)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.bolt_rounded, color: Colors.amberAccent, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              '$_score PTS',
                              style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.w900, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      if (_comboStreak > 1)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.pinkAccent.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: Colors.pinkAccent.withOpacity(0.5)),
                          ),
                          child: Text(
                            '🔥 ${_comboStreak}x STREAK',
                            style: const TextStyle(color: Colors.pinkAccent, fontWeight: FontWeight.w900, fontSize: 12),
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white.withOpacity(0.15)),
                        ),
                        child: Text(
                          'Correct: $_correctCount',
                          style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),

                // 10-Second Timer Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'TIME LEFT',
                            style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '${_timeRemaining.toStringAsFixed(1)}s',
                            style: TextStyle(
                              color: _timeRemaining < 3.0 ? Colors.redAccent : Colors.cyanAccent,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: _timeRemaining / 10.0,
                          minHeight: 7,
                          backgroundColor: Colors.white.withOpacity(0.1),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            _timeRemaining < 3.0
                                ? Colors.redAccent
                                : (_timeRemaining < 6.0 ? Colors.amberAccent : Colors.cyanAccent),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Question Card
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1F1B3E), Color(0xFF13112E)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(color: Colors.purpleAccent.withOpacity(0.35), width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.purpleAccent.withOpacity(0.15),
                          blurRadius: 20,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.purpleAccent.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'QUESTION ${_currentIndex + 1} OF ${_quizQuestions.length}',
                            style: const TextStyle(color: Colors.purpleAccent, fontSize: 9.5, fontWeight: FontWeight.w900),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          q.question,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                // 4 Choices
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    itemCount: q.options.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (ctx, idx) {
                      return _buildOptionButton(q, idx);
                    },
                  ),
                ),

                // Fun Fact snippet if answered
                if (_isAnswered)
                  Container(
                    margin: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withOpacity(0.15)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.lightbulb_rounded, color: Colors.amberAccent, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            q.funFact,
                            style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          // Victory Summary Dialog
          if (_isFinished) _buildVictoryDialog(),
        ],
      ),
    );
  }

  Widget _buildOptionButton(_TriviaQuestion q, int index) {
    final isSelected = _selectedOption == index;
    final isCorrect = index == q.correctIndex;

    Color borderColor = Colors.white.withOpacity(0.12);
    Color bgColor = Colors.white.withOpacity(0.04);
    Widget icon = Text(
      String.fromCharCode(65 + index), // A, B, C, D
      style: const TextStyle(color: Colors.white60, fontWeight: FontWeight.w900, fontSize: 13),
    );

    if (_isAnswered) {
      if (isCorrect) {
        borderColor = Colors.greenAccent;
        bgColor = Colors.greenAccent.withOpacity(0.18);
        icon = const Icon(Icons.check_circle_rounded, color: Colors.greenAccent, size: 18);
      } else if (isSelected) {
        borderColor = Colors.redAccent;
        bgColor = Colors.redAccent.withOpacity(0.18);
        icon = const Icon(Icons.cancel_rounded, color: Colors.redAccent, size: 18);
      }
    }

    return GestureDetector(
      onTap: () => _selectAnswer(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: bgColor,
          border: Border.all(color: borderColor, width: isSelected || (_isAnswered && isCorrect) ? 2 : 1),
        ),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.06),
              ),
              child: Center(child: icon),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                q.options[index],
                style: TextStyle(
                  color: Colors.white.withOpacity(0.95),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVictoryDialog() {
    final rank = _getRankTitle();

    return Container(
      color: Colors.black.withOpacity(0.88),
      alignment: Alignment.center,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 26),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(
            colors: [Color(0xFF1E1B4B), Color(0xFF2E1065), Color(0xFF0F172A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: Colors.amberAccent.withOpacity(0.5), width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.amberAccent.withOpacity(0.3),
              blurRadius: 30,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎯', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 8),
            Text(
              rank,
              style: const TextStyle(
                color: Colors.amberAccent,
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  _buildSummaryRow('Correct Answers', '$_correctCount / ${_quizQuestions.length}'),
                  const SizedBox(height: 6),
                  _buildSummaryRow('Best Streak', '${_bestCombo}x Combo'),
                  const Divider(color: Colors.white12, height: 16),
                  _buildSummaryRow('Total Score', '$_score PTS', isHighlight: true),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.white.withOpacity(0.3)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Exit', style: TextStyle(color: Colors.white70)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amberAccent.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: _startQuiz,
                    child: const Text('Play Again ⚡', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String title, String value, {bool isHighlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            color: Colors.white.withOpacity(0.7),
            fontSize: 12,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: isHighlight ? Colors.amberAccent : Colors.white,
            fontSize: isHighlight ? 15 : 12,
            fontWeight: isHighlight ? FontWeight.w900 : FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
