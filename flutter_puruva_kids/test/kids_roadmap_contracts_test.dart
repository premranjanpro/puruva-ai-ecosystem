import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pruva_voice/games/game_registry.dart';
import 'package:pruva_voice/services/godot_bridge_service.dart';
import 'package:pruva_voice/services/kids_sheet_coordinator.dart';
import 'package:pruva_voice/services/livekit_game_sync_service.dart';
import 'package:pruva_voice/services/mystery_box_service.dart';
import 'package:pruva_voice/widgets/sheets/flashcard_sheet_view.dart';
import 'package:pruva_voice/widgets/sheets/quiz_sheet_view.dart';

void main() {
  group('GodotBridgeService world allowlist & mapping', () {
    test('maps all 11 AI worlds to canonical Godot adventure IDs', () {
      final bridge = GodotBridgeService.instance;
      expect(bridge.resolveAdventureId('zoo'), 'zoo_explorer_01');
      expect(bridge.resolveAdventureId('jungle'), 'jungle_mystery_01');
      expect(bridge.resolveAdventureId('space'), 'solar_system_01');
      expect(bridge.resolveAdventureId('science'), 'science_museum_01');
      expect(bridge.resolveAdventureId('museum'), 'museum_adventure');
      expect(bridge.resolveAdventureId('water_park'), 'water_park');
      expect(bridge.resolveAdventureId('india'), 'india_adventure');
      expect(bridge.resolveAdventureId('school'), 'puruva_school');
      expect(bridge.resolveAdventureId('park'), 'park_adventure');
      expect(bridge.resolveAdventureId('city'), 'city_adventure');
      expect(bridge.resolveAdventureId('hill_station'), 'hill_station_adventure');
    });

    test('rejects unknown or disallowed world IDs', () {
      final bridge = GodotBridgeService.instance;
      expect(bridge.resolveAdventureId('adult_casino'), isNull);
      expect(bridge.resolveAdventureId(''), isNull);
    });
  });

  group('MysteryBoxService evaluation & idempotency', () {
    test('evaluates Hindi, English, and Hinglish answers accurately', () {
      final service = MysteryBoxService.instance;
      final lion = MysteryChallenge(
        id: 'mb_zoo_lion_test',
        title: 'Lion',
        question: 'King of jungle?',
        options: ['Lion', 'Deer'],
        acceptedAnswers: ['lion', 'sher'],
        hint: 'Roar!',
        extraHint: 'Starts with L!',
        rewardStars: 5,
        worldTag: 'zoo',
      );
      expect(service.evaluateAnswer(lion, '  SHER '), isTrue);
      expect(service.evaluateAnswer(lion, 'Lion'), isTrue);
      expect(service.evaluateAnswer(lion, 'Deer'), isFalse);
      expect(lion.hintForLevel(1), 'Roar!');
      expect(lion.hintForLevel(2), contains('Starts with L!'));
    });
  });

  testWidgets('KidsSheetCoordinator never stacks two bottom sheets', (tester) async {
    late BuildContext rootCtx;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) {
              rootCtx = ctx;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    KidsSheetCoordinator.instance.show(
      context: rootCtx,
      sheetId: 'sheet_one',
      builder: (_) => const Text('Sheet One'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sheet One'), findsOneWidget);

    KidsSheetCoordinator.instance.show(
      context: rootCtx,
      sheetId: 'sheet_two',
      builder: (_) => const Text('Sheet Two'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sheet One'), findsNothing);
    expect(find.text('Sheet Two'), findsOneWidget);

    KidsSheetCoordinator.instance.closeActiveSheet();
    await tester.pumpAndSettle();
    expect(KidsSheetCoordinator.instance.isSheetOpen, isFalse);
  });

  group('GameRegistry & LiveKitGameSyncService', () {
    test('registers all 6 kids games without adult/arcade leftovers', () {
      final ids = GameRegistry.allGames.map((g) => g.id).toSet();
      expect(
        ids,
        containsAll(['memory_match', 'trivia_rush', 'speak_shine', 'math_balloon', 'animal_sound', 'word_builder']),
      );
      expect(ids.contains('neon_duel'), isFalse);
      expect(ids.contains('speed_tap'), isFalse);
    });

    test('parses remote score, ready & finish packets cleanly', () {
      final sync = LiveKitGameSyncService.instance;
      sync.detach();
      sync.handleRawPacket(utf8.encode(jsonEncode({'type': 'game_ready', 'game_id': 'memory_match'})));
      expect(sync.remoteReady.value, isTrue);
      sync.handleRawPacket(utf8.encode(jsonEncode({'type': 'game_score', 'game_id': 'memory_match', 'score': 350})));
      expect(sync.remoteScore.value, 350);
      sync.handleRawPacket(utf8.encode(jsonEncode({'type': 'game_finish', 'game_id': 'memory_match', 'score': 500})));
      expect(sync.remoteFinished.value, isTrue);
      expect(sync.remoteScore.value, 500);
    });
  });

  testWidgets('FlashcardSheetView & QuizSheetView render and handle taps cleanly', (tester) async {
    int selected = -1;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                const FlashcardSheetView(title: 'Lion', subtitle: 'King of Jungle'),
                QuizSheetView(
                  question: 'Which animal roars?',
                  options: const ['Lion', 'Fish'],
                  onOptionSelected: (i) => selected = i,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.text('Lion'), findsWidgets);
    expect(find.text('Which animal roars?'), findsOneWidget);
    await tester.tap(find.text('Fish'));
    await tester.pump();
    expect(selected, 1);
  });
}
