import 'package:flutter/material.dart';
import 'neon_duel/neon_duel_game.dart';
import 'speed_tap/speed_tap_game.dart';
import 'memory_match/memory_match_game.dart';
import 'trivia_rush/trivia_rush_game.dart';
import 'couple_chemistry/love_chemistry_game.dart';
import 'romantic_quiz/romantic_quiz_game.dart';
import 'heartbeat_sync/heartbeat_sync_game.dart';
import 'secret_crush/secret_crush_game.dart';

abstract class BaseGame {
  String get id;
  String get title;
  String get subtitle;
  String get category;
  IconData get icon;
  List<Color> get gradient;
  Widget buildGameScreen(BuildContext context);
}

class GameRegistry {
  static final List<BaseGame> _registeredGames = [
    NeonDuelGame(),
    SpeedTapGame(),
    MemoryMatchGame(),
    TriviaRushGame(),
    LoveChemistryGame(),
    RomanticQuizGame(),
    HeartbeatSyncGame(),
    SecretCrushGame(),
  ];

  /// Register a new game dynamically at runtime
  static void registerGame(BaseGame game) {
    if (!_registeredGames.any((g) => g.id == game.id)) {
      _registeredGames.add(game);
    }
  }

  /// Remove a game dynamically
  static void unregisterGame(String gameId) {
    _registeredGames.removeWhere((g) => g.id == gameId);
  }

  /// Get all available games
  static List<BaseGame> get allGames => List.unmodifiable(_registeredGames);
}
