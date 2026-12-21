import 'package:flutter/material.dart';
import 'memory_match/memory_match_game.dart';
import 'trivia_rush/trivia_rush_game.dart';
import 'speak_shine/speak_shine_game.dart';
import 'math_balloon/math_balloon_game.dart';
import 'animal_sound/animal_sound_game.dart';
import 'word_builder/word_builder_game.dart';
import 'mini_games_pack.dart';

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
    MemoryMatchGame(),
    TriviaRushGame(),
    SpeakShineGame(),
    MathBalloonGame(),
    AnimalSoundGame(),
    WordBuilderGame(),
    ColorDashGame(),
    ShapeFinderGame(),
    CountCrittersGame(),
    FruitBasketGame(),
    EmojiRiddleGame(),
    OddOneOutGame(),
    PatternPopGame(),
    TableSprintGame(),
    SpellingBeeGame(),
    BuddyTicTacToeGame(),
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
