import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart';

/// Decoupled real-time 2-player game sync bus over LiveKit DataChannel.
/// Games and UI subscribe to `incomingEvents` without coupling to Room internals.
class LiveKitGameSyncService {
  LiveKitGameSyncService._();
  static final LiveKitGameSyncService instance = LiveKitGameSyncService._();

  Room? _room;
  final _controller = StreamController<Map<String, dynamic>>.broadcast();
  final ValueNotifier<int> remoteScore = ValueNotifier<int>(0);
  final ValueNotifier<String> remotePlayerName = ValueNotifier<String>('Buddy');
  final ValueNotifier<bool> remoteReady = ValueNotifier<bool>(false);
  final ValueNotifier<bool> remoteFinished = ValueNotifier<bool>(false);

  Stream<Map<String, dynamic>> get incomingEvents => _controller.stream;
  bool get isConnected => _room != null;

  void attachRoom(Room room, {String buddyName = 'Buddy'}) {
    _room = room;
    remoteScore.value = 0;
    remoteReady.value = false;
    remoteFinished.value = false;
    remotePlayerName.value = buddyName;
  }

  void detach() {
    _room = null;
    remoteScore.value = 0;
    remoteReady.value = false;
    remoteFinished.value = false;
  }

  /// Called by the active Room's DataReceivedEvent listener.
  void handleRawPacket(List<int> bytes) {
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is Map) {
        final map = Map<String, dynamic>.from(decoded);
        final type = map['type']?.toString() ?? '';
        if (type == 'game_score') {
          final s = map['score'];
          if (s is num) remoteScore.value = s.toInt();
        } else if (type == 'game_ready') {
          remoteReady.value = true;
        } else if (type == 'game_finish') {
          final s = map['score'];
          if (s is num) remoteScore.value = s.toInt();
          remoteFinished.value = true;
        }
        if (type.startsWith('game_')) {
          _controller.add(map);
        }
      }
    } catch (_) {}
  }

  Future<void> sendEvent(Map<String, dynamic> payload) async {
    final room = _room;
    if (room == null) return;
    try {
      await room.localParticipant?.publishData(
        utf8.encode(jsonEncode(payload)),
        reliable: true,
      );
    } catch (e) {
      debugPrint('[GameSync] publishData failed: $e');
    }
  }

  Future<void> sendGameInvite(String gameId, String gameTitle) => sendEvent({
        'type': 'game_invite',
        'game_id': gameId,
        'title': gameTitle,
      });

  Future<void> sendScoreUpdate(String gameId, int score) => sendEvent({
        'type': 'game_score',
        'game_id': gameId,
        'score': score,
      });

  Future<void> sendMove(String gameId, Map<String, dynamic> move) => sendEvent({
        'type': 'game_move',
        'game_id': gameId,
        'move': move,
      });

  Future<void> sendReady(String gameId) => sendEvent({
        'type': 'game_ready',
        'game_id': gameId,
      });

  Future<void> sendFinish(String gameId, int finalScore) => sendEvent({
        'type': 'game_finish',
        'game_id': gameId,
        'score': finalScore,
      });
}
