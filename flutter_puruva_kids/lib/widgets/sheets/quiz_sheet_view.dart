import 'package:flutter/material.dart';

/// Modular interactive quiz view with optional question image, hint, and 4-option tap targets.
class QuizSheetView extends StatelessWidget {
  final String question;
  final List<String> options;
  final String imageUrl;
  final String hint;
  final int? selectedIndex;
  final ValueChanged<int> onOptionSelected;

  const QuizSheetView({
    super.key,
    required this.question,
    required this.options,
    required this.onOptionSelected,
    this.imageUrl = '',
    this.hint = '',
    this.selectedIndex,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xff161230),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (imageUrl.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(
                imageUrl,
                height: 140,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Text(
            question,
            style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
          ),
          if (hint.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('💡 $hint', style: const TextStyle(color: Color(0xff7dd3fc), fontSize: 12.5)),
          ],
          const SizedBox(height: 12),
          ...List.generate(options.length, (i) {
            final isSelected = selectedIndex == i;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ElevatedButton(
                onPressed: () => onOptionSelected(i),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isSelected ? const Color(0xff10b981) : const Color(0xff231c4a),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: Text(options[i], style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
              ),
            );
          }),
        ],
      ),
    );
  }
}
