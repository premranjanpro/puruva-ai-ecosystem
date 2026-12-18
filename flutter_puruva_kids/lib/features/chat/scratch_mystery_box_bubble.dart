import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

class ScratchMysteryBoxBubble extends StatefulWidget {
  final Map<String, dynamic> box;
  final void Function(int starsAwarded, String revealMessage) onRevealed;

  const ScratchMysteryBoxBubble({
    super.key,
    required this.box,
    required this.onRevealed,
  });

  @override
  State<ScratchMysteryBoxBubble> createState() =>
      _ScratchMysteryBoxBubbleState();
}

class _ScratchMysteryBoxBubbleState extends State<ScratchMysteryBoxBubble> {
  final List<Offset?> _points = [];
  bool _revealed = false;
  bool _questAnswered = false;
  String? _questFeedback;

  String get _title =>
      (widget.box['title'] ?? 'Mystery Surprise Box').toString();
  String get _emoji =>
      (widget.box['badgeEmoji'] ?? widget.box['iconEmoji'] ?? '🎁').toString();
  String get _rarity =>
      (widget.box['rarity'] ?? 'common').toString().toLowerCase();
  String get _theme =>
      (widget.box['animationTheme'] ?? 'gold_sparkle').toString().toLowerCase();
  String? get _rewardBadgeTitle {
    final v = widget.box['rewardBadgeTitle']?.toString().trim();
    return (v != null && v.isNotEmpty) ? v : null;
  }

  String? get _imageUrl {
    final v = widget.box['imageUrl']?.toString().trim();
    return (v != null && v.isNotEmpty) ? v : null;
  }

  int get _rewardStars {
    final raw = widget.box['rewardStars'] ?? widget.box['stars'] ?? 5;
    return raw is int ? raw : int.tryParse(raw.toString()) ?? 5;
  }

  String get _rewardText =>
      (widget.box['surpriseMessage'] ??
              widget.box['rewardText'] ??
              widget.box['description'] ??
              'Shabash! Tumne Mystery Box jeet liya!')
          .toString();

  String? get _questQuestion => widget.box['questQuestion']?.toString();
  List<String> get _questOptions {
    final raw = widget.box['questOptions'];
    if (raw is List) {
      return raw.map((e) => e.toString()).toList();
    }
    final rawJson = widget.box['questOptionsJson']?.toString();
    if (rawJson != null && rawJson.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawJson);
        if (decoded is List) {
          return decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {}
    }
    return const [];
  }

  String? get _questAnswer => widget.box['questAnswer']?.toString();

  List<Color> get _gradientColors {
    switch (_theme) {
      case 'galaxy':
        return const [Color(0xFF1E1B4B), Color(0xFF4C1D95)];
      case 'rainbow':
        return const [Color(0xFF312E81), Color(0xFF831843)];
      case 'confetti':
        return const [Color(0xFF0F172A), Color(0xFF1D4ED8)];
      default:
        return const [Color(0xFF2B1B4D), Color(0xFF1A1033)];
    }
  }

  Color get _rarityColor {
    switch (_rarity) {
      case 'legendary':
        return const Color(0xFFF59E0B);
      case 'epic':
        return const Color(0xFFC084FC);
      case 'rare':
        return const Color(0xFF38BDF8);
      default:
        return const Color(0xFF94A3B8);
    }
  }

  String get _rarityLabel {
    switch (_rarity) {
      case 'legendary':
        return '👑 LEGENDARY';
      case 'epic':
        return '🌟 EPIC';
      case 'rare':
        return '💎 RARE';
      default:
        return '✨ MYSTERY';
    }
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_revealed) return;
    setState(() {
      _points.add(details.localPosition);
      if (_points.whereType<Offset>().length >= 16) {
        _revealed = true;
        widget.onRevealed(_rewardStars, '$_emoji $_rewardText (+$_rewardStars ⭐)');
      }
    });
  }

  void _onPanEnd(DragEndDetails _) {
    if (!_revealed) {
      _points.add(null);
    }
  }

  void _tapReveal() {
    if (_revealed) return;
    setState(() {
      _revealed = true;
    });
    widget.onRevealed(_rewardStars, '$_emoji $_rewardText (+$_rewardStars ⭐)');
  }

  @override
  Widget build(BuildContext context) {
    final hasQuest =
        _questQuestion != null &&
        _questQuestion!.isNotEmpty &&
        _questOptions.isNotEmpty;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: _gradientColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _revealed ? const Color(0xFFFFD166) : _rarityColor.withOpacity(0.85),
          width: 1.6,
        ),
        boxShadow: [
          BoxShadow(
            color: _rarityColor.withOpacity(0.28),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(_emoji, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: _rarityColor.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _rarityColor.withOpacity(0.65)),
                          ),
                          child: Text(
                            _rarityLabel,
                            style: TextStyle(
                              color: _rarityColor,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (_rewardBadgeTitle != null) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '🏅 $_rewardBadgeTitle',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFFFDE68A),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFB703).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFFB703)),
                ),
                child: Text(
                  '+$_rewardStars ⭐',
                  style: const TextStyle(
                    color: Color(0xFFFFD166),
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (hasQuest && !_questAnswered) ...[
            Text(
              'Mini Quest: $_questQuestion',
              style: const TextStyle(
                color: Color(0xFFE0AAFF),
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _questOptions.map((opt) {
                return ActionChip(
                  backgroundColor: const Color(0xFF3C096C),
                  side: const BorderSide(color: Color(0xFF9D4EDD)),
                  label: Text(
                    opt,
                    style: const TextStyle(color: Colors.white, fontSize: 12.5),
                  ),
                  onPressed: () {
                    final isRight =
                        _questAnswer == null ||
                        opt.trim().toLowerCase() ==
                            _questAnswer!.trim().toLowerCase();
                    setState(() {
                      _questAnswered = true;
                      _questFeedback = isRight
                          ? '🎉 Sahi jawab! Ab card scratch karo!'
                          : '😊 Koi baat nahi! Scratch karke apna gift dekho!';
                    });
                  },
                );
              }).toList(),
            ),
          ] else ...[
            if (_questFeedback != null) ...[
              Text(
                _questFeedback!,
                style: const TextStyle(
                  color: Color(0xFF80ED99),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
            ],
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 108,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF3A0CA3), Color(0xFF7209B7)],
                        ),
                      ),
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$_emoji  +$_rewardStars Stars!',
                            style: const TextStyle(
                              color: Color(0xFFFFD166),
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _rewardText,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                            ),
                          ),
                          if (_revealed && _imageUrl != null) ...[
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                _imageUrl!,
                                height: 34,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (!_revealed)
                      GestureDetector(
                        onPanUpdate: _onPanUpdate,
                        onPanEnd: _onPanEnd,
                        onTap: _tapReveal,
                        child: CustomPaint(
                          painter: _ScratchFoilPainter(_points),
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.28),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                '👆 Ungli se Scratch ya Tap karo!',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ScratchFoilPainter extends CustomPainter {
  final List<Offset?> points;

  _ScratchFoilPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.saveLayer(Offset.zero & size, Paint());
    final foilPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(size.width, size.height),
        const [
          Color(0xFFD4AF37),
          Color(0xFFF6E27A),
          Color(0xFFC59B27),
        ],
      );
    canvas.drawRect(Offset.zero & size, foilPaint);

    final clearPaint = Paint()
      ..blendMode = BlendMode.clear
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 28.0;

    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      if (p == null) continue;
      if (i + 1 < points.length && points[i + 1] != null) {
        canvas.drawLine(p, points[i + 1]!, clearPaint);
      } else {
        canvas.drawCircle(p, 14.0, clearPaint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ScratchFoilPainter oldDelegate) => true;
}
