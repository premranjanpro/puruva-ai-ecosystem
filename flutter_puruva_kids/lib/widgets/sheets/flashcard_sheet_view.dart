import 'package:flutter/material.dart';

/// Modular teaching flashcard view with verified image fallback and pronunciation trigger.
class FlashcardSheetView extends StatelessWidget {
  final String title;
  final String subtitle;
  final String imageUrl;
  final String fallbackEmoji;
  final VoidCallback? onSpeak;
  final VoidCallback? onNext;

  const FlashcardSheetView({
    super.key,
    required this.title,
    required this.subtitle,
    this.imageUrl = '',
    this.fallbackEmoji = '✨',
    this.onSpeak,
    this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xff181433),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: imageUrl.isNotEmpty
                ? Image.network(
                    imageUrl,
                    height: 160,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _fallbackBox(),
                  )
                : _fallbackBox(),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 13.5),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (onSpeak != null)
                ElevatedButton.icon(
                  onPressed: onSpeak,
                  icon: const Icon(Icons.volume_up_rounded, size: 18),
                  label: const Text('Speak'),
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xff6366f1), foregroundColor: Colors.white),
                ),
              if (onSpeak != null && onNext != null) const SizedBox(width: 10),
              if (onNext != null)
                OutlinedButton.icon(
                  onPressed: onNext,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: const Text('Next'),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.amberAccent),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _fallbackBox() => Container(
        height: 160,
        width: double.infinity,
        color: const Color(0xff231d4a),
        alignment: Alignment.center,
        child: Text(fallbackEmoji, style: const TextStyle(fontSize: 56)),
      );
}
