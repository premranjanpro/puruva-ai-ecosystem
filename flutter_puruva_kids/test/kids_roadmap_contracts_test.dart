import 'package:flutter_test/flutter_test.dart';
import 'package:pruva_voice/services/godot_bridge_service.dart';
import 'package:pruva_voice/services/mystery_box_service.dart';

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
}
