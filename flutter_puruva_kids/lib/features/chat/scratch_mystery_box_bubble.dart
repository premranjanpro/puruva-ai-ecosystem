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
  String get _emoji => (widget.box['iconEmoji'] ?? '🎁').toString();
  int get _rewardStars {
    final raw = widget.box['rewardStars'] ?? widget.box['stars'] ?? 5;
    return raw is int ? raw : int.tryParse(raw.toString()) ?? 5;
  }

  String get _rewardText =>
      (widget.box['rewardText'] ??
              widget.box['description'] ??
              'Shabash! Tumne Mystery Box jeet liya!')
          .toString();

  String? get _questQuestion => widget.box['questQuestion']?.toString();
  List<String> get _questOptions {
    final raw = widget.box['questOptions'];
    if (raw is List) {
      return raw.map((e) => e.toString()).toList();
    }
    return const [];
  }

  String? get _questAnswer => widget.box['questAnswer']?.toString();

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
        gradient: const LinearGradient(
          colors: [Color(0xFF2B1B4D), Color(0xFF1A1033)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _revealed
              ? const Color(0xFFFFD166)
              : const Color(0xFF7B2CBF).withOpacity(0.75),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7B2CBF).withOpacity(0.25),
            blurRadius: 12,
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
                child: Text(
                  _title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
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
