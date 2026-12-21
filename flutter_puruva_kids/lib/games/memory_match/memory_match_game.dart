import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/livekit_game_sync_service.dart';
import '../../services/signalr_service.dart';
import '../game_registry.dart';

class MemoryMatchGame extends BaseGame {
  @override
  String get id => 'memory_match';

  @override
  String get title => 'Cyber Memory Flip';

  @override
  String get subtitle => 'Match glowing neon emoji pairs against the clock!';

  @override
  String get category => 'Brain Blitz';

  @override
  IconData get icon => Icons.psychology_rounded;

  @override
  List<Color> get gradient => [const Color(0xFF0D9488), const Color(0xFF06B6D4), const Color(0xFF3B82F6)];

  @override
  Widget buildGameScreen(BuildContext context) => const MemoryMatchScreen();
}

class _CardItem {
  final int id;
  final String emoji;
  final Color glowColor;
  bool isFlipped = false;
  bool isMatched = false;

  _CardItem({
    required this.id,
    required this.emoji,
    required this.glowColor,
  });
}

class MemoryMatchScreen extends StatefulWidget {
  final String? roomId;
  final String? opponentName;
  final int? seed;

  const MemoryMatchScreen({
    super.key,
    this.roomId,
    this.opponentName,
    this.seed,
  });

  @override
  State<MemoryMatchScreen> createState() => _MemoryMatchScreenState();
}

class _MemoryMatchScreenState extends State<MemoryMatchScreen> with SingleTickerProviderStateMixin {
  static const List<Map<String, dynamic>> _emojiBank = [
    {'emoji': '🚀', 'color': Color(0xFFEC4899)},
    {'emoji': '💎', 'color': Color(0xFF06B6D4)},
    {'emoji': '⚡', 'color': Color(0xFFFBBF24)},
    {'emoji': '💖', 'color': Color(0xFFF43F5E)},
    {'emoji': '🔮', 'color': Color(0xFFA855F7)},
    {'emoji': '🎧', 'color': Color(0xFF10B981)},
    {'emoji': '🌟', 'color': Color(0xFFF59E0B)},
    {'emoji': '🕹️', 'color': Color(0xFF6366F1)},
  ];

  List<_CardItem> _cards = [];
  int? _firstSelectedIndex;
  int? _secondSelectedIndex;
  bool _isProcessing = false;

  int _moves = 0;
  int _pairsMatched = 0;
  int _comboStreak = 0;
  int _bestCombo = 0;
  int _score = 0;

  Timer? _timer;
  int _secondsElapsed = 0;
  bool _isPlaying = false;
  bool _isFinished = false;
  int _opponentScore = 0;
  StreamSubscription<Map<String, dynamic>>? _mpSub;

  @override
  void initState() {
    super.initState();
    if (widget.roomId != null && widget.roomId!.isNotEmpty) {
      SignalRService().joinGameRoom(widget.roomId!);
      _mpSub = SignalRService().gameEventStream.listen((evt) {
        if (evt['roomId'] != widget.roomId) return;
        final payload = evt['payload'];
        if (payload is Map && payload['score'] is num && mounted) {
          setState(() => _opponentScore = (payload['score'] as num).toInt());
        }
      });
    }
    _startNewGame();
  }

  @override
  void dispose() {
    _mpSub?.cancel();
    if (widget.roomId != null && widget.roomId!.isNotEmpty) {
      SignalRService().leaveGameRoom(widget.roomId!);
    }
    _timer?.cancel();
    super.dispose();
  }

  void _startNewGame() {
    _timer?.cancel();

    // Prepare 8 pairs (16 cards)
    final List<_CardItem> deck = [];
    int cardId = 0;

    for (final item in _emojiBank) {
      // 1st copy
      deck.add(_CardItem(
        id: cardId++,
        emoji: item['emoji'] as String,
        glowColor: item['color'] as Color,
      ));
      // 2nd copy
      deck.add(_CardItem(
        id: cardId++,
        emoji: item['emoji'] as String,
        glowColor: item['color'] as Color,
      ));
    }

    // Shuffle deck deterministically when playing 2-player online with a shared seed
    deck.shuffle(widget.seed != null ? Random(widget.seed!) : Random());

    setState(() {
      _cards = deck;
      _firstSelectedIndex = null;
      _secondSelectedIndex = null;
      _isProcessing = false;
      _moves = 0;
      _pairsMatched = 0;
      _comboStreak = 0;
      _bestCombo = 0;
      _score = 0;
      _secondsElapsed = 0;
      _isPlaying = true;
      _isFinished = false;
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _secondsElapsed++);
    });
  }

  void _handleCardTap(int index) {
    if (!_isPlaying || _isProcessing || _isFinished) return;
    final card = _cards[index];
    if (card.isFlipped || card.isMatched) return;

    HapticFeedback.lightImpact();

    setState(() {
      card.isFlipped = true;
    });

    if (_firstSelectedIndex == null) {
      _firstSelectedIndex = index;
    } else if (_secondSelectedIndex == null) {
      _secondSelectedIndex = index;
      _moves++;
      _checkMatch();
    }
  }

  void _checkMatch() {
    _isProcessing = true;
    final idx1 = _firstSelectedIndex!;
    final idx2 = _secondSelectedIndex!;
    final card1 = _cards[idx1];
    final card2 = _cards[idx2];

    if (card1.emoji == card2.emoji) {
      // MATCH!
      HapticFeedback.heavyImpact();
      _comboStreak++;
      if (_comboStreak > _bestCombo) _bestCombo = _comboStreak;

      // Base score 100 + combo multiplier bonus
      final bonus = _comboStreak * 50;
      _score += (100 + bonus);
      _pairsMatched++;
      LiveKitGameSyncService.instance.sendScoreUpdate('memory_match', _score);
      if (widget.roomId != null && widget.roomId!.isNotEmpty) {
        SignalRService().sendGameEvent(roomId: widget.roomId!, eventType: 'score', payload: {'score': _score, 'pairs': _pairsMatched});
      }

      setState(() {
        card1.isMatched = true;
        card2.isMatched = true;
        _firstSelectedIndex = null;
        _secondSelectedIndex = null;
        _isProcessing = false;
      });

      if (_pairsMatched == _emojiBank.length) {
        _handleGameComplete();
      }
    } else {
      // MISMATCH
      HapticFeedback.mediumImpact();
      _comboStreak = 0;

      Future.delayed(const Duration(milliseconds: 750), () {
        if (!mounted) return;
        setState(() {
          card1.isFlipped = false;
          card2.isFlipped = false;
          _firstSelectedIndex = null;
          _secondSelectedIndex = null;
          _isProcessing = false;
        });
      });
    }
  }

  void _handleGameComplete() {
    _timer?.cancel();
    _isPlaying = false;
    _isFinished = true;

    // Time speed bonus: faster gives higher score
    final timePenalty = _secondsElapsed * 2;
    final finalScore = max(100, _score + 500 - timePenalty);
    _score = finalScore;
    LiveKitGameSyncService.instance.sendScoreUpdate('memory_match', _score);
    if (widget.roomId != null && widget.roomId!.isNotEmpty) {
      SignalRService().sendGameEvent(roomId: widget.roomId!, eventType: 'finish', payload: {'score': _score});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _score >= _opponentScore
                ? '🏆 You $_score vs ${widget.opponentName ?? 'Buddy'} $_opponentScore!'
                : '👏 Great game! You $_score vs ${widget.opponentName ?? 'Buddy'} $_opponentScore!',
          ),
        ),
      );
    }

    setState(() {});
  }

  String _formatTimer(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  int _calculateStarRating() {
    if (_moves <= 10 && _secondsElapsed <= 25) return 3;
    if (_moves <= 16 && _secondsElapsed <= 45) return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF090D16),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Cyber Memory Flip',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: 'Restart',
            icon: const Icon(Icons.refresh_rounded, color: Colors.cyanAccent),
            onPressed: _startNewGame,
          ),
        ],
      ),
      body: Stack(
        children: [
          // Background ambient gradient circles
          Positioned(
            top: -60,
            left: -60,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF0D9488).withOpacity(0.18),
              ),
            ),
          ),
          Positioned(
            bottom: -60,
            right: -60,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF3B82F6).withOpacity(0.15),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Top HUD Stats Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      color: Colors.white.withOpacity(0.05),
                      border: Border.all(color: Colors.cyanAccent.withOpacity(0.2)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatColumn('TIME', _formatTimer(_secondsElapsed), Icons.timer_outlined, Colors.cyanAccent),
                        _buildStatColumn('MOVES', '$_moves', Icons.touch_app_outlined, Colors.purpleAccent),
                        _buildStatColumn('PAIRS', '$_pairsMatched/8', Icons.extension_outlined, Colors.pinkAccent),
                        _buildStatColumn('SCORE', '$_score', Icons.bolt_rounded, Colors.amberAccent),
                      ],
                    ),
                  ),
                ),

                // Combo Streak indicator
                if (_comboStreak > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.amberAccent.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.amberAccent.withOpacity(0.5)),
                      ),
                      child: Text(
                        '🔥 ${_comboStreak}x COMBO STREAK!',
                        style: const TextStyle(
                          color: Colors.amberAccent,
                          fontWeight: FontWeight.w900,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),

                const SizedBox(height: 12),

                // 4x4 Dynamic Full-Screen Responsive Grid of Cards
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        const spacing = 10.0;
                        const cols = 4;
                        const rows = 4;
                        final cardWidth = (constraints.maxWidth - ((cols - 1) * spacing)) / cols;
                        final cardHeight = (constraints.maxHeight - ((rows - 1) * spacing)) / rows;
                        final aspectRatio = cardWidth / cardHeight;

                        return GridView.builder(
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _cards.length,
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: cols,
                            mainAxisSpacing: spacing,
                            crossAxisSpacing: spacing,
                            childAspectRatio: aspectRatio > 0 ? aspectRatio : 0.88,
                          ),
                          itemBuilder: (ctx, idx) {
                            final card = _cards[idx];
                            return _buildCardWidget(card, idx);
                          },
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),

          // Victory Overlay Dialog
          if (_isFinished) _buildVictoryDialog(),
        ],
      ),
    );
  }

  Widget _buildStatColumn(String label, String value, IconData icon, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 10, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(color: color, fontSize: 15, fontWeight: FontWeight.w900),
        ),
      ],
    );
  }

  Widget _buildCardWidget(_CardItem card, int index) {
    final showFace = card.isFlipped || card.isMatched;

    return GestureDetector(
      onTap: () => _handleCardTap(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: card.isMatched
              ? card.glowColor.withOpacity(0.2)
              : showFace
                  ? const Color(0xFF1E293B)
                  : const Color(0xFF111827),
          border: Border.all(
            color: card.isMatched
                ? card.glowColor
                : showFace
                    ? card.glowColor.withOpacity(0.8)
                    : Colors.white.withOpacity(0.12),
            width: card.isMatched ? 2.2 : (showFace ? 1.8 : 1.2),
          ),
          boxShadow: [
            if (card.isMatched || showFace)
              BoxShadow(
                color: card.glowColor.withOpacity(0.35),
                blurRadius: 12,
                spreadRadius: 1,
              ),
          ],
        ),
        child: Center(
          child: showFace
              ? Text(
                  card.emoji,
                  style: const TextStyle(fontSize: 32),
                )
              : Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.05),
                    border: Border.all(color: Colors.cyanAccent.withOpacity(0.3)),
                  ),
                  child: const Icon(
                    Icons.fingerprint_rounded,
                    color: Colors.cyanAccent,
                    size: 18,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildVictoryDialog() {
    final stars = _calculateStarRating();

    return Container(
      color: Colors.black.withOpacity(0.85),
      alignment: Alignment.center,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 28),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(
            colors: [Color(0xFF0F172A), Color(0xFF134E4A), Color(0xFF042F2E)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: Colors.cyanAccent.withOpacity(0.5), width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.cyanAccent.withOpacity(0.3),
              blurRadius: 30,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🏆', style: TextStyle(fontSize: 48)),
            const SizedBox(height: 8),
            const Text(
              'VICTORY!',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 10),

            // Stars
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(3, (i) {
                final isFilled = i < stars;
                return Icon(
                  Icons.star_rounded,
                  size: 36,
                  color: isFilled ? Colors.amberAccent : Colors.white24,
                );
              }),
            ),

            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  _buildSummaryRow('Time Taken', _formatTimer(_secondsElapsed)),
                  const SizedBox(height: 6),
                  _buildSummaryRow('Total Moves', '$_moves moves'),
                  const SizedBox(height: 6),
                  _buildSummaryRow('Best Combo', '${_bestCombo}x Streak'),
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
                      backgroundColor: Colors.cyanAccent.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: _startNewGame,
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
