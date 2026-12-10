import 'package:flutter/material.dart';

/// Zero-scroll Game Sheet wrapper:
/// - Floating Back button above the sheet (no wasted header row)
/// - Title + Score / Turn pill
/// - Non-scrolling game board slot so the entire board fits in the viewport
class GameSheetView extends StatelessWidget {
  final String title;
  final String statusLabel;
  final Widget gameBoard;
  final VoidCallback? onReset;
  final VoidCallback? onClose;

  const GameSheetView({
    super.key,
    required this.title,
    required this.statusLabel,
    required this.gameBoard,
    this.onReset,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.72,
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
                      color: Colors.indigo.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.indigo.shade700,
                      ),
                    ),
                  ),
                  if (onReset != null) ...[
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.refresh, size: 20),
                      onPressed: onReset,
                      tooltip: 'Restart',
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Flexible(
                child: Center(child: gameBoard),
              ),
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
