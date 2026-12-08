import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// GodotBridgeService — Flutter-side bridge to the Godot 4.3 runtime.
///
/// Communicates via two platform channels:
///   MethodChannel  'puruva/godot_bridge' — Flutter sends actions to Godot
///   EventChannel   'puruva/godot_events' — Godot sends events to Flutter
///
/// Usage:
///   final bridge = GodotBridgeService.instance;
///   bridge.godotEvents.listen((event) { ... });
///   bridge.sendAction({'type': 'highlight_object', 'object_id': 'footprints'});
class GodotBridgeService {
  GodotBridgeService._();
  static final GodotBridgeService instance = GodotBridgeService._();

  static const _methodChannel = MethodChannel('puruva/godot_bridge');
  static const _eventChannel = EventChannel('puruva/godot_events');

  // ── Event stream from Godot ───────────────────────────────────────────────

  Stream<Map<String, dynamic>>? _godotEventStream;

  /// Live stream of structured events from the Godot world.
  /// Subscribe to this to receive all Godot → Agent events.
  Stream<Map<String, dynamic>> get godotEvents {
    _godotEventStream ??= _eventChannel
        .receiveBroadcastStream()
        .map((raw) => _parseEvent(raw as String))
        .where((event) => event != null)
        .cast<Map<String, dynamic>>()
        .handleError((err) {
          debugPrint('[GodotBridge] Event stream error: $err');
        });
    return _godotEventStream!;
  }

  // ── Actions: Flutter → Godot ──────────────────────────────────────────────

  /// Send a structured action to the Godot world.
  /// Actions are dispatched by AIBridge.gd → EventBus signals.
  Future<void> sendAction(Map<String, dynamic> action) async {
    try {
      await _methodChannel.invokeMethod('send_action', {
        'action': json.encode(action),
      });
    } on PlatformException catch (e) {
      debugPrint('[GodotBridge] sendAction failed: ${e.message}');
    }
  }

  // ── Shorthand action helpers ──────────────────────────────────────────────

  Future<void> highlightObject(String objectId) =>
      sendAction({'type': 'highlight_object', 'object_id': objectId});

  Future<void> showHint(String text, {int level = 1}) =>
      sendAction({'type': 'show_hint', 'text': text, 'level': level});

  Future<void> unlockArea(String area) =>
      sendAction({'type': 'unlock_area', 'area': area});

  Future<void> startPuzzle(String puzzleId) =>
      sendAction({'type': 'start_puzzle', 'puzzle_id': puzzleId});

  Future<void> puruvaAction(
    String animation, {
    String target = '',
    String speech = '',
  }) =>
      sendAction({
        'type': 'puruva_action',
        'animation': animation,
        'target': target,
        'speech': speech,
      });

  Future<void> puruvaCelebrate() => puruvaAction('puruva_celebrate');
  Future<void> puruvaWave() => puruvaAction('puruva_wave');
  Future<void> puruvaThink() => puruvaAction('puruva_think');
  Future<void> puruvaGiveHint(String objectId, String hintText) =>
      sendAction({
        'type': 'puruva_sequence',
        'actions': [
          {'type': 'puruva_action', 'animation': 'puruva_face_player'},
          {'type': 'puruva_action', 'animation': 'puruva_move_to', 'target': 'near_player'},
          {'type': 'puruva_action', 'animation': 'puruva_point', 'target': objectId},
          {'type': 'show_hint', 'text': hintText, 'level': 1},
        ],
      });

  Future<void> returnToFlutter() =>
      sendAction({'type': 'return_to_flutter'});

  // ── World state ───────────────────────────────────────────────────────────

  /// Returns the current Godot world state snapshot as a Map.
  Future<Map<String, dynamic>> getWorldState() async {
    try {
      final result = await _methodChannel.invokeMethod<String>('get_world_state');
      if (result != null) return json.decode(result) as Map<String, dynamic>;
    } on PlatformException catch (e) {
      debugPrint('[GodotBridge] getWorldState failed: ${e.message}');
    }
    return {};
  }

  Future<bool> isGodotRunning() async {
    try {
      final result = await _methodChannel.invokeMethod<bool>('is_godot_running');
      return result ?? false;
    } on PlatformException {
      return false;
    }
  }

  static const Map<String, String> _worldToAdventureId = {
    'zoo': 'zoo_explorer_01',
    'zoo_explorer_01': 'zoo_explorer_01',
    'zoo_adventure': 'zoo_explorer_01',
    'jungle': 'jungle_mystery_01',
    'jungle_mystery_01': 'jungle_mystery_01',
    'jungle_adventure': 'jungle_mystery_01',
    'space': 'solar_system_01',
    'solar_system_01': 'solar_system_01',
    'space_adventure': 'solar_system_01',
    'science': 'science_museum_01',
    'science_museum_01': 'science_museum_01',
    'museum': 'museum_adventure',
    'museum_adventure': 'museum_adventure',
    'water_park': 'water_park',
    'india': 'india_adventure',
    'india_adventure': 'india_adventure',
    'school': 'puruva_school',
    'puruva_school': 'puruva_school',
    'park': 'park_adventure',
    'park_adventure': 'park_adventure',
    'city': 'city_adventure',
    'city_adventure': 'city_adventure',
    'hill_station': 'hill_station_adventure',
    'hill_station_adventure': 'hill_station_adventure',
  };

  /// Resolve a canonical Godot adventureId from AI world tags or return null if disallowed.
  String? resolveAdventureId(String worldOrId) {
    final key = worldOrId.trim().toLowerCase();
    return _worldToAdventureId[key];
  }

  Future<bool> launchAdventure(String adventureId) async {
    final resolved = resolveAdventureId(adventureId) ?? adventureId;
    try {
      final result = await _methodChannel.invokeMethod<bool>(
        'launch_adventure',
        {'adventure_id': resolved},
      );
      return result ?? false;
    } on PlatformException catch (e) {
      debugPrint('[GodotBridge] launchAdventure failed: ${e.message}');
      return false;
    }
  }

  Future<void> closeAdventure() =>
      _methodChannel.invokeMethod('close_adventure');

  // ── Internal ──────────────────────────────────────────────────────────────

  Map<String, dynamic>? _parseEvent(String raw) {
    try {
      return json.decode(raw) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[GodotBridge] Failed to parse event: $raw | error: $e');
      return null;
    }
  }
}
