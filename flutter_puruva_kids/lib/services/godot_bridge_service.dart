import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:livekit_client/livekit_client.dart';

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
  StreamSubscription<Map<String, dynamic>>? _roomForwardSub;
  final StreamController<Map<String, dynamic>> _outboundActionStream =
      StreamController<Map<String, dynamic>>.broadcast();
  bool _external3DActive = false;
  Room? _attachedRoom;
  bool _roomConnected = false;

  /// Live stream of AI/Flutter commands for the unified Three.js 3D adventure view.
  Stream<Map<String, dynamic>> get incomingActions => _outboundActionStream.stream;

  void setExternal3DActive(bool active) {
    _external3DActive = active;
    if (active && _pendingGodotActions.isNotEmpty) {
      while (_pendingGodotActions.isNotEmpty) {
        _outboundActionStream.add(_pendingGodotActions.removeFirst());
      }
    }
  }

  /// Forward an event from the unified Three.js 3D view to the active LiveKit room.
  void emitExternalEvent(Map<String, dynamic> event) {
    _forwardEventToRoom(event);
  }

  int _seq = 0;
  static const int _maxQueuedEvents = 64;
  static const int _maxQueuedActions = 32;
  static const int _maxSeenEventIds = 256;

  final ListQueue<Map<String, dynamic>> _pendingRoomEvents = ListQueue();
  final ListQueue<Map<String, dynamic>> _pendingGodotActions = ListQueue();
  final LinkedHashSet<String> _seenEventIds = LinkedHashSet<String>();
  final Map<String, Map<String, dynamic>> _unackedRoomEvents = {};
  final Map<String, int> _retryCounts = {};
  Timer? _retryTimer;

  /// Attach the active LiveKit Room so Godot events reliably forward to the AI Agent
  /// with event_id, ack tracking, deduplication, and reconnect flushing.
  void attachRoom(Room? room, {required bool isConnected}) {
    _attachedRoom = room;
    _roomConnected = isConnected && room != null;
    _roomForwardSub ??= godotEvents.listen(_forwardEventToRoom);
    if (_roomConnected) {
      flushPendingRoomEvents();
    }
  }

  void detachRoom() {
    _roomConnected = false;
    _attachedRoom = null;
  }

  void _forwardEventToRoom(Map<String, dynamic> event) {
    final type = (event['type'] ?? '').toString();
    if (type == 'action_ack') {
      _publishRawToRoom(event);
      return;
    }
    final evtId = (event['event_id'] ?? 'ge_${DateTime.now().millisecondsSinceEpoch}_${++_seq}').toString();
    if (_seenEventIds.contains(evtId)) return;
    _seenEventIds.add(evtId);
    while (_seenEventIds.length > _maxSeenEventIds) {
      _seenEventIds.remove(_seenEventIds.first);
    }
    final packet = <String, dynamic>{
      'type': 'godot_event',
      'event_id': evtId,
      'seq': event['seq'] ?? _seq,
      ...event,
    };
    if (!_roomConnected || _attachedRoom?.localParticipant == null) {
      if (_pendingRoomEvents.length >= _maxQueuedEvents) {
        _pendingRoomEvents.removeFirst();
      }
      _pendingRoomEvents.addLast(packet);
      return;
    }
    _unackedRoomEvents[evtId] = packet;
    _retryCounts[evtId] = 0;
    _publishRawToRoom(packet);
    _ensureRetryTimer();
  }

  void _publishRawToRoom(Map<String, dynamic> packet) {
    try {
      _attachedRoom?.localParticipant?.publishData(
        utf8.encode(json.encode(packet)),
        reliable: true,
      );
    } catch (e) {
      debugPrint('[GodotBridge] LiveKit publishData error: $e');
    }
  }

  void _ensureRetryTimer() {
    _retryTimer ??= Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_roomConnected || _attachedRoom?.localParticipant == null || _unackedRoomEvents.isEmpty) {
        if (_unackedRoomEvents.isEmpty) {
          _retryTimer?.cancel();
          _retryTimer = null;
        }
        return;
      }
      final keys = _unackedRoomEvents.keys.toList();
      for (final evtId in keys) {
        final attempts = _retryCounts[evtId] ?? 0;
        if (attempts >= 2) {
          _unackedRoomEvents.remove(evtId);
          _retryCounts.remove(evtId);
          continue;
        }
        _retryCounts[evtId] = attempts + 1;
        final pkt = _unackedRoomEvents[evtId];
        if (pkt != null) _publishRawToRoom(pkt);
      }
    });
  }

  /// Flush any Godot events buffered while LiveKit was disconnected/reconnecting.
  void flushPendingRoomEvents() {
    if (!_roomConnected || _attachedRoom?.localParticipant == null) return;
    while (_pendingRoomEvents.isNotEmpty) {
      final pkt = _pendingRoomEvents.removeFirst();
      final evtId = pkt['event_id']?.toString();
      if (evtId != null) {
        _unackedRoomEvents[evtId] = pkt;
        _retryCounts[evtId] = 0;
      }
      _publishRawToRoom(pkt);
    }
    if (_unackedRoomEvents.isNotEmpty) _ensureRetryTimer();
  }

  /// Handle event_ack or Agent -> Godot commands received over LiveKit DataChannel.
  Future<void> handleIncomingDataPacket(Map<String, dynamic> data) async {
    final type = (data['type'] ?? '').toString();
    if (type == 'event_ack') {
      final evtId = (data['event_id'] ?? '').toString();
      if (evtId.isNotEmpty) {
        _unackedRoomEvents.remove(evtId);
        _retryCounts.remove(evtId);
      }
      return;
    }
    if (type == 'godot_command' || type == 'enter_world' || type == 'puruva_action' || type == 'highlight_object') {
      final cid = (data['correlation_id'] ?? '').toString();
      if (type == 'enter_world') {
        final rawWorld = (data['world'] ?? data['adventure_id'] ?? '').toString();
        final resolvedId = resolveAdventureId(rawWorld);
        if (resolvedId == null) {
          _publishRawToRoom({'type': 'action_ack', 'correlation_id': cid, 'action': type, 'world': rawWorld, 'status': 'error', 'reason': 'unsupported_world'});
          return;
        }
        final launched = await launchAdventure(resolvedId);
        _publishRawToRoom({'type': 'action_ack', 'correlation_id': cid, 'action': type, 'world': rawWorld, 'adventure_id': resolvedId, 'status': launched ? 'ok' : 'error'});
        if (launched) await flushPendingActions();
        return;
      }
      if (_external3DActive) {
        await sendAction(Map<String, dynamic>.from(data));
        _publishRawToRoom({'type': 'action_ack', 'correlation_id': cid, 'action': type, 'status': 'ok'});
        return;
      }
      final running = await isGodotRunning();
      if (!running) {
        if (_pendingGodotActions.length >= _maxQueuedActions) _pendingGodotActions.removeFirst();
        _pendingGodotActions.addLast(Map<String, dynamic>.from(data));
        _publishRawToRoom({'type': 'action_ack', 'correlation_id': cid, 'action': type, 'status': 'queued', 'reason': 'godot_starting'});
      } else {
        await sendAction(Map<String, dynamic>.from(data));
        _publishRawToRoom({'type': 'action_ack', 'correlation_id': cid, 'action': type, 'status': 'ok'});
      }
    }
  }

  Future<void> flushPendingActions() async {
    if (_pendingGodotActions.isEmpty) return;
    final running = await isGodotRunning();
    if (!running) return;
    while (_pendingGodotActions.isNotEmpty) {
      await sendAction(_pendingGodotActions.removeFirst());
    }
  }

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
    final enriched = <String, dynamic>{
      'seq': action['seq'] ?? ++_seq,
      ...action,
    };
    _outboundActionStream.add(enriched);
    if (_external3DActive) return;
    try {
      await _methodChannel.invokeMethod('send_action', {
        'action': json.encode(enriched),
      });
    } on MissingPluginException {
      // Ignored on Web / non-Godot hosts where Three.js handles actions via incomingActions.
    } on PlatformException catch (e) {
      debugPrint('[GodotBridge] sendAction failed (queued): ${e.message}');
      if (_pendingGodotActions.length >= _maxQueuedActions) _pendingGodotActions.removeFirst();
      _pendingGodotActions.addLast(enriched);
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
