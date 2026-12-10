import 'package:flutter/material.dart';

/// Zero-scroll Learning & Activity Sheet for:
/// - Alphabet (A, B, C, D / "A for Apple")
/// - Hindi Varnamala (अ, आ, इ, ई)
/// - Numbers (1, 2, 3, 4)
/// - Puzzle & Mystery Box
/// Never scrolls: content scales cleanly to fit the sheet height.
class LearningGridSheetView extends StatelessWidget {
  final String title;
  final String badge;
  final Widget content;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onSpeak;
  final VoidCallback? onClose;

  const LearningGridSheetView({
    super.key,
    required this.title,
    required this.badge,
    required this.content,
    this.onPrevious,
    this.onNext,
    this.onSpeak,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.68,
          ),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.teal.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      badge,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.teal.shade700,
                      ),
                    ),
                  ),
                  if (onSpeak != null) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.volume_up, size: 22, color: Colors.teal),
                      onPressed: onSpeak,
                      tooltip: 'Speak',
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Flexible(child: Center(child: content)),
              if (onPrevious != null || onNext != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onPrevious,
                        icon: const Icon(Icons.chevron_left),
                        label: const Text('Previous'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: onNext,
                        icon: const Icon(Icons.chevron_right),
                        label: const Text('Next'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (onClose != null)
          Positioned(
            top: -48,
            left: 12,
            child: Material(
              color: Colors.black54,
              shape: const CircleBorder(),
              child: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new, size: 18, color: Colors.white),
                onPressed: onClose,
                tooltip: 'Back',
              ),
            ),
          ),
      ],
    );
  }
}
