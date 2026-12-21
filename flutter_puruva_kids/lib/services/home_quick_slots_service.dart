import 'package:flutter/material.dart';

class HomeDynamicSlot {
  final String id;
  final String emoji;
  final String title;
  final String subtitle;
  final String badge;
  final List<Color> colors;
  final Color borderColor;
  final bool isGame;
  final String targetKey;

  const HomeDynamicSlot({
    required this.id,
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.colors,
    required this.borderColor,
    required this.isGame,
    required this.targetKey,
  });
}

/// Computes the 2 adaptive Home Screen hero boxes based on kid's age & stars.
class HomeQuickSlotsService {
  static (HomeDynamicSlot learnSlot, HomeDynamicSlot playSlot) pickForKid({
    required int age,
    required int stars,
    required int rotationSeed,
  }) {
    if (age <= 5 || stars < 50) {
      const learnPool = [
        HomeDynamicSlot(
          id: 'abc', emoji: '🔤', title: 'ABC Fun', subtitle: 'Phonics & letters',
          badge: 'FOR YOU', colors: [Color(0xFF1D4ED8), Color(0xFF2563EB)],
          borderColor: Color(0xFF60A5FA), isGame: false, targetKey: 'topic_abcd',
        ),
        HomeDynamicSlot(
          id: 'rhymes', emoji: '🎵', title: 'Sweet Rhymes', subtitle: 'Sing & clap!',
          badge: 'FOR YOU', colors: [Color(0xFF9D174D), Color(0xFFDB2777)],
          borderColor: Color(0xFFF472B6), isGame: false, targetKey: 'topic_rhymes',
        ),
        HomeDynamicSlot(
          id: 'drawing', emoji: '🎨', title: 'Draw & Color', subtitle: 'Magic canvas!',
          badge: 'FUN ART', colors: [Color(0xFF6D28D9), Color(0xFF7C3AED)],
          borderColor: Color(0xFFC084FC), isGame: false, targetKey: 'topic_painting',
        ),
      ];
      const playPool = [
        HomeDynamicSlot(
          id: 'color_dash', emoji: '🌈', title: 'Color Dash', subtitle: 'Solo or Buddy ›',
          badge: '2P ONLINE', colors: [Color(0xFF047857), Color(0xFF10B981)],
          borderColor: Color(0xFF6EE7B7), isGame: true, targetKey: 'color_dash',
        ),
        HomeDynamicSlot(
          id: 'shape_finder', emoji: '⭐', title: 'Shape Finder', subtitle: 'Solo or Buddy ›',
          badge: '2P ONLINE', colors: [Color(0xFF0E7490), Color(0xFF06B6D4)],
          borderColor: Color(0xFF67E8F9), isGame: true, targetKey: 'shape_finder',
        ),
        HomeDynamicSlot(
          id: 'count_critters', emoji: '🐼', title: 'Count Critters', subtitle: 'Tap & count ›',
          badge: '2P ONLINE', colors: [Color(0xFFB45309), Color(0xFFD97706)],
          borderColor: Color(0xFFFCD34D), isGame: true, targetKey: 'count_critters',
        ),
      ];
      return (learnPool[rotationSeed % learnPool.length], playPool[rotationSeed % playPool.length]);
    }

    if (age <= 8 || stars < 200) {
      const learnPool = [
        HomeDynamicSlot(
          id: 'stories', emoji: '📖', title: 'Fun Stories', subtitle: 'Moral tales!',
          badge: 'FOR YOU', colors: [Color(0xFF5B21B6), Color(0xFF7C3AED)],
          borderColor: Color(0xFFC084FC), isGame: false, targetKey: 'topic_story',
        ),
        HomeDynamicSlot(
          id: 'puzzles', emoji: '🧩', title: 'Brain Puzzle', subtitle: 'Order & solve!',
          badge: 'FOR YOU', colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
          borderColor: Color(0xFF5EEAD4), isGame: false, targetKey: 'topic_games',
        ),
        HomeDynamicSlot(
          id: 'habits', emoji: '🌟', title: 'Good Habits', subtitle: 'Learn manners',
          badge: 'DAILY', colors: [Color(0xFFA16207), Color(0xFFCA8A04)],
          borderColor: Color(0xFFFDE047), isGame: false, targetKey: 'topic_habits',
        ),
      ];
      const playPool = [
        HomeDynamicSlot(
          id: 'memory_match', emoji: '🧠', title: 'Memory Match', subtitle: 'Solo or Buddy ›',
          badge: '2P ONLINE', colors: [Color(0xFF0E7490), Color(0xFF0284C7)],
          borderColor: Color(0xFF38BDF8), isGame: true, targetKey: 'memory_match',
        ),
        HomeDynamicSlot(
          id: 'odd_one_out', emoji: '👀', title: 'Odd One Out', subtitle: 'Spot it fast ›',
          badge: '2P ONLINE', colors: [Color(0xFFBE185D), Color(0xFFEC4899)],
          borderColor: Color(0xFFF9A8D4), isGame: true, targetKey: 'odd_one_out',
        ),
        HomeDynamicSlot(
          id: 'emoji_riddle', emoji: '🕵️', title: 'Emoji Riddle', subtitle: 'Guess the clue ›',
          badge: '2P ONLINE', colors: [Color(0xFF4338CA), Color(0xFF6366F1)],
          borderColor: Color(0xFFA5B4FC), isGame: true, targetKey: 'emoji_riddle',
        ),
      ];
      return (learnPool[rotationSeed % learnPool.length], playPool[rotationSeed % playPool.length]);
    }

    const learnPool = [
      HomeDynamicSlot(
        id: 'places', emoji: '🏛️', title: 'India Wonders', subtitle: 'Explore places!',
        badge: 'EXPLORE', colors: [Color(0xFFB45309), Color(0xFFD97706)],
        borderColor: Color(0xFFFBBF24), isGame: false, targetKey: 'topic_places',
      ),
      HomeDynamicSlot(
        id: 'maths', emoji: '✖️', title: 'Maths Magic', subtitle: 'Tables & tricks',
        badge: 'CHALLENGE', colors: [Color(0xFF047857), Color(0xFF059669)],
        borderColor: Color(0xFF34D399), isGame: false, targetKey: 'topic_maths',
      ),
    ];
    const playPool = [
      HomeDynamicSlot(
        id: 'table_sprint', emoji: '⚡', title: 'Table Sprint', subtitle: 'Fast duel ›',
        badge: '2P ONLINE', colors: [Color(0xFFDC2626), Color(0xFFEA580C)],
        borderColor: Color(0xFFFDBA74), isGame: true, targetKey: 'table_sprint',
      ),
      HomeDynamicSlot(
        id: 'tic_tac_toe', emoji: '🦁', title: 'Tic-Tac-Toe', subtitle: 'Play Buddy ›',
        badge: '2P ONLINE', colors: [Color(0xFF4338CA), Color(0xFF7C3AED)],
        borderColor: Color(0xFFA78BFA), isGame: true, targetKey: 'tic_tac_toe',
      ),
      HomeDynamicSlot(
        id: 'spelling_bee', emoji: '🐝', title: 'Spelling Bee', subtitle: 'Spell it fast ›',
        badge: '2P ONLINE', colors: [Color(0xFF0369A1), Color(0xFF0284C7)],
        borderColor: Color(0xFF7DD3FC), isGame: true, targetKey: 'spelling_bee',
      ),
    ];
    return (learnPool[rotationSeed % learnPool.length], playPool[rotationSeed % playPool.length]);
  }
}
