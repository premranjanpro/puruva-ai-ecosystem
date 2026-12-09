import 'dart:async';
import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../services/kids_sheet_coordinator.dart';

String _resolveQuizImgUrl(String raw) {
  final t = raw.trim();
  if (t.startsWith('/')) return '${ApiClient.baseUrl}$t';
  return t;
}

class KidsQuizBottomSheet extends StatefulWidget {
  final Map<String, dynamic> questionData;
  final Function(int optionIndex, String optionText) onOptionSelected;
  final Stream<Map<String, dynamic>>? resultStream;
  final bool isEmbedded;
  final VoidCallback? onDismissed;

  const KidsQuizBottomSheet({
    super.key,
    required this.questionData,
    required this.onOptionSelected,
    this.resultStream,
    this.isEmbedded = false,
    this.onDismissed,
  });

  static Future<void> show(
    BuildContext context, {
    required Map<String, dynamic> questionData,
    required Function(int optionIndex, String optionText) onOptionSelected,
    Stream<Map<String, dynamic>>? resultStream,
    VoidCallback? onDismissed,
  }) {
    return KidsSheetCoordinator.instance.show(
      context: context,
      sheetId: 'kids_quiz',
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      builder: (ctx) => KidsQuizBottomSheet(
        questionData: questionData,
        onOptionSelected: onOptionSelected,
        resultStream: resultStream,
        onDismissed: onDismissed,
      ),
    );
  }

  @override
  State<KidsQuizBottomSheet> createState() => _KidsQuizBottomSheetState();
}

class _KidsQuizBottomSheetState extends State<KidsQuizBottomSheet> with SingleTickerProviderStateMixin {
  late AnimationController _countdownController;
  int _remainingSeconds = 10;
  Timer? _secondTimer;

  int? _selectedOptionIndex;
  bool _hasAnswered = false;
  Map<String, dynamic>? _resultData;
  StreamSubscription? _resultSubscription;

  @override
  void initState() {
    super.initState();
    final totalSec = widget.questionData['time_limit_sec'] as int? ?? 10;
    _remainingSeconds = totalSec;

    _countdownController = AnimationController(
      vsync: this,
      duration: Duration(seconds: totalSec),
    )..forward();

    _secondTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_remainingSeconds > 1) {
        setState(() => _remainingSeconds--);
      } else {
        setState(() => _remainingSeconds = 0);
        timer.cancel();
      }
    });

    // Listen for incoming quiz_result events
    if (widget.resultStream != null) {
      _resultSubscription = widget.resultStream!.listen((res) {
        if (!mounted) return;
        setState(() {
          _resultData = res;
          _hasAnswered = true;
        });

        // Only close modal bottom sheet automatically (keep embedded 55% panel open until next activity)
        if (!widget.isEmbedded) {
          Future.delayed(const Duration(milliseconds: 3200), () {
            if (mounted && Navigator.canPop(context)) {
              Navigator.pop(context);
            }
            widget.onDismissed?.call();
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _countdownController.dispose();
    _secondTimer?.cancel();
    _resultSubscription?.cancel();
    super.dispose();
  }

  void _handleSelect(int index, String optionText) {
    if (_hasAnswered) return;
    setState(() {
      _selectedOptionIndex = index;
      _hasAnswered = true;
    });

    widget.onOptionSelected(index, optionText);
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.questionData['category']?.toString() ?? 'Kids Quiz';
    final question = widget.questionData['question']?.toString() ?? '';
    final options = (widget.questionData['options'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final optionImages = (widget.questionData['option_images'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final hasOptionImages = optionImages.any((u) => u.trim().isNotEmpty);
    final stars = _resultData?['stars'] ?? widget.questionData['stars'] ?? 0;
    final score = _resultData?['score'] ?? widget.questionData['total_score'] ?? 0;

    final isCorrect = _resultData?['is_correct'] as bool?;
    final correctIndex = (_resultData?['correct_index'] as int?) ?? (widget.questionData['correct_index'] as int?);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xff18162e),
        borderRadius: widget.isEmbedded ? BorderRadius.circular(24) : const BorderRadius.vertical(top: Radius.circular(28)),
        border: widget.isEmbedded ? Border.all(color: const Color(0x33f97316), width: 1.5) : null,
        boxShadow: const [
          BoxShadow(color: Color(0x66f97316), blurRadius: 30, spreadRadius: 2),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!widget.isEmbedded)
            Center(
              child: Container(
                width: 44,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

          // Header Row: Category Badge, Timer, and Stars
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xfff97316), Color(0xfffb923c)]),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.sports_esports_rounded, color: Colors.white, size: 15),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          category,
                          style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Countdown Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _remainingSeconds <= 3 ? const Color(0xffef4444) : const Color(0xff3b82f6),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.timer_outlined, color: Colors.white, size: 14),
                    const SizedBox(width: 3),
                    Text(
                      '$_remainingSeconds s',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              // Stars badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xff2d2856),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.star_rounded, color: Color(0xfffbbf24), size: 15),
                    const SizedBox(width: 3),
                    Text(
                      '$stars ⭐',
                      style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ),

          SizedBox(height: widget.isEmbedded ? 6 : 12),

          // Animated 10s Countdown Progress Bar
          AnimatedBuilder(
            animation: _countdownController,
            builder: (ctx, _) {
              final progress = 1.0 - _countdownController.value;
              Color barColor = const Color(0xff10b981);
              if (progress < 0.35) {
                barColor = const Color(0xffef4444);
              } else if (progress < 0.65) {
                barColor = const Color(0xfff59e0b);
              }
              return ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 5,
                  backgroundColor: Colors.white12,
                  valueColor: AlwaysStoppedAnimation<Color>(barColor),
                ),
              );
            },
          ),

          SizedBox(height: widget.isEmbedded ? 8 : 18),

          // Question Card
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(widget.isEmbedded ? 10 : 16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff26214d), Color(0xff1e1a3d)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xfff97316).withOpacity(0.3), width: 1.2),
            ),
            child: Text(
              question,
              style: TextStyle(
                color: Colors.white,
                fontSize: widget.isEmbedded ? 14 : 16,
                fontWeight: FontWeight.w700,
                height: 1.3,
              ),
              textAlign: TextAlign.center,
            ),
          ),

          SizedBox(height: widget.isEmbedded ? 8 : 16),

          // 4 Option Cards (2x2 Distinct Image Grid when option_images provided, else clean text list)
          if (hasOptionImages)
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: widget.isEmbedded ? 1.42 : 1.05,
              ),
              itemCount: options.length,
              itemBuilder: (ctx, idx) {
                final opt = options[idx];
                final imgUrl = idx < optionImages.length ? _resolveQuizImgUrl(optionImages[idx]) : '';
                final optLabel = String.fromCharCode(65 + idx);
                Color borderCol = Colors.white24;
                Color bgCol = const Color(0xff221d42);
                if (_hasAnswered) {
                  if (correctIndex != null && idx == correctIndex) {
                    borderCol = const Color(0xff10b981);
                    bgCol = const Color(0x3310b981);
                  } else if (_selectedOptionIndex == idx && isCorrect == false) {
                    borderCol = const Color(0xffef4444);
                    bgCol = const Color(0x33ef4444);
                  }
                } else if (_selectedOptionIndex == idx) {
                  borderCol = const Color(0xfff97316);
                  bgCol = const Color(0x33f97316);
                }
                return InkWell(
                  onTap: () => _handleSelect(idx, opt),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    decoration: BoxDecoration(
                      color: bgCol,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderCol, width: 2),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        Expanded(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (imgUrl.isNotEmpty)
                                Image.network(
                                  imgUrl,
                                  key: ValueKey('opt_${idx}_$imgUrl'),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Center(child: Text('🖼️', style: TextStyle(fontSize: 28))),
                                )
                              else
                                const Center(child: Text('🖼️', style: TextStyle(fontSize: 28))),
                              Positioned(
                                top: 6,
                                left: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.black87,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(optLabel, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                          color: const Color(0xff181433),
                          child: Text(
                            opt,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            )
          else
          ...List.generate(options.length, (idx) {
            final opt = options[idx];
            final optLabel = String.fromCharCode(65 + idx); // A, B, C, D

            Color borderCol = Colors.white12;
            Color bgCol = const Color(0xff221d42);
            Widget? statusIcon;

            if (_hasAnswered) {
              if (correctIndex != null && idx == correctIndex) {
                borderCol = const Color(0xff10b981);
                bgCol = const Color(0x3310b981);
                statusIcon = const Icon(Icons.check_circle_rounded, color: Color(0xff10b981), size: 20);
              } else if (_selectedOptionIndex == idx && isCorrect == false) {
                borderCol = const Color(0xffef4444);
                bgCol = const Color(0x33ef4444);
                statusIcon = const Icon(Icons.cancel_rounded, color: Color(0xffef4444), size: 20);
              }
            } else if (_selectedOptionIndex == idx) {
              borderCol = const Color(0xfff97316);
              bgCol = const Color(0x33f97316);
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                onTap: () => _handleSelect(idx, opt),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: bgCol,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderCol, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xff2d2856),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          optLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          opt,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (statusIcon != null) statusIcon,
                    ],
                  ),
                ),
              ),
            );
          }),

          // Result Celebration Banner
          if (_resultData != null) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isCorrect == true ? const Color(0x2610b981) : const Color(0x26ef4444),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isCorrect == true ? const Color(0xff10b981) : const Color(0xffef4444),
                  width: 1,
                ),
              ),
              child: Row(
                children: [
                  Text(
                    isCorrect == true ? '🎉 Sahi Jawab! (+10 pts)' : '💡 Sahi Jawab: ${options[correctIndex ?? 0]}',
                    style: TextStyle(
                      color: isCorrect == true ? const Color(0xff34d399) : const Color(0xfff87171),
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Score: $score',
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
