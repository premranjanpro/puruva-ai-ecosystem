import 'package:flutter/material.dart';

/// Zero-scroll Story Scene Bottom Sheet:
/// - Top: Scene Image + Scene Counter (e.g. Scene 1 of 4)
/// - Middle: Story Title & Narration
/// - Bottom: Pinned Previous / Next Scene controls
class StorySheetView extends StatelessWidget {
  final String title;
  final String narration;
  final String? imageUrl;
  final int sceneIndex;
  final int totalScenes;
  final VoidCallback? onPreviousScene;
  final VoidCallback? onNextScene;
  final VoidCallback? onClose;

  const StorySheetView({
    super.key,
    required this.title,
    required this.narration,
    this.imageUrl,
    required this.sceneIndex,
    required this.totalScenes,
    this.onPreviousScene,
    this.onNextScene,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final hasPrev = sceneIndex > 0;
    final hasNext = sceneIndex + 1 < totalScenes;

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
              // Header: Title + Scene pill (no back button wasting row space)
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
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.deepPurple.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Scene ${sceneIndex + 1} / $totalScenes',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.deepPurple.shade700,
                      ),
                    ),
                  ),
                ],
              ),
          const SizedBox(height: 10),

          // Top: Scene Image (always visible without scrolling)
          if (imageUrl != null && imageUrl!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                imageUrl!,
                height: 170,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  height: 170,
                  color: Colors.deepPurple.shade50,
                  child: const Icon(Icons.auto_stories, size: 48, color: Colors.deepPurple),
                ),
              ),
            ),
          const SizedBox(height: 12),

          // Middle: Narration text
          Flexible(
            child: SingleChildScrollView(
              child: Text(
                narration,
                style: const TextStyle(fontSize: 16, height: 1.45, color: Colors.black87),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Bottom: Pinned Previous / Next Scene buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: hasPrev ? onPreviousScene : null,
                  icon: const Icon(Icons.chevron_left),
                  label: const Text('Previous'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: hasNext ? onNextScene : onClose,
                  icon: Icon(hasNext ? Icons.chevron_right : Icons.check),
                  label: Text(hasNext ? 'Next Scene' : 'Finish'),
                ),
              ),
            ],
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
