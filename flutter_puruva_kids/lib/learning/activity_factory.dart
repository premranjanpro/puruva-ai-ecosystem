import 'package:flutter/material.dart';
import '../widgets/sheets/story_sheet_view.dart';
import '../widgets/sheets/learning_grid_sheet_view.dart';

/// Dynamic Activity Renderer Factory.
/// Maps backend `activity_type` to a modular zero-scroll (or story-scroll) sheet
/// with a safe fallback for any future activity types.
class ActivityFactory {
  static Widget build({
    required String activityType,
    required String title,
    required Map<String, dynamic> payload,
    VoidCallback? onClose,
  }) {
    switch (activityType) {
      case 'story':
        return StorySheetView(
          title: title,
          narration: (payload['narration'] ?? '').toString(),
          imageUrl: payload['image_url']?.toString(),
          sceneIndex: (payload['scene_index'] ?? 0) as int,
          totalScenes: (payload['total_scenes'] ?? 1) as int,
          onClose: onClose,
        );
      case 'flashcard':
      case 'image_identification':
      case 'multiple_choice':
      case 'puzzle':
      case 'tracing':
        return LearningGridSheetView(
          title: title,
          badge: activityType.toUpperCase(),
          content: Text(
            (payload['question'] ?? payload['word'] ?? title).toString(),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
          onClose: onClose,
        );
      default:
        return LearningGridSheetView(
          title: title,
          badge: 'NEW',
          content: Text(
            'Activity "$activityType" will be available soon!',
            textAlign: TextAlign.center,
          ),
          onClose: onClose,
        );
    }
  }
}
