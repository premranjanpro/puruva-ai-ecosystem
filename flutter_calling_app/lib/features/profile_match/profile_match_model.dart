import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class ProfileQuestion {
  final int id;
  final String emoji;
  final String category;
  final String question;
  final List<String> options;

  const ProfileQuestion({
    required this.id,
    required this.emoji,
    required this.category,
    required this.question,
    required this.options,
  });
}

class ProfileMatchData {
  static const List<ProfileQuestion> questions = [
    ProfileQuestion(
      id: 1,
      emoji: '☕',
      category: 'Daily Vibe',
      question: 'What is my ultimate go-to beverage?',
      options: [
        'Kadak Masala Chai ☕',
        'Strong Black Coffee ☕',
        'Cold Coffee / Shake 🥤',
        'Herbal Green Tea 🍵',
      ],
    ),
    ProfileQuestion(
      id: 2,
      emoji: '🏖️',
      category: 'Travel & Fun',
      question: 'Where would I run off for a dream weekend getaway?',
      options: [
        'Misty serene hill station 🏔️',
        'Sunny beach & sound of waves 🌊',
        'Buzzing high-tech city life 🏙️',
        'Quiet ancestral village stay 🏡',
      ],
    ),
    ProfileQuestion(
      id: 3,
      emoji: '🎧',
      category: 'Stress Buster',
      question: 'When feeling stressed or overwhelmed, what do I do first?',
      options: [
        'Plug in headphones and listen to music 🎶',
        'Call my best friend and vent it out 📞',
        'Go for a silent night drive or walk 🚗',
        'Order my favorite comfort food 🍕',
      ],
    ),
    ProfileQuestion(
      id: 4,
      emoji: '🍿',
      category: 'Weekend Style',
      question: 'What does my ideal Sunday afternoon look like?',
      options: [
        'Binge-watching movies under a blanket 🎬',
        'Out with friends partying & eating 💃',
        'Sleeping 12 hours without alarms 😴',
        'Exploring new cafes or hidden spots ☕',
      ],
    ),
    ProfileQuestion(
      id: 5,
      emoji: '🧠',
      category: 'Decision Making',
      question: 'How do I typically make big decisions?',
      options: [
        'Always trust my gut intuition ❤️',
        'Analyze pros & cons with pure logic 📊',
        'Ask 3-4 close friends for opinions 🗣️',
        'Procrastinate until the last second ⏳',
      ],
    ),
    ProfileQuestion(
      id: 6,
      emoji: '🌙',
      category: 'Night Owl Habit',
      question: 'At 1:00 AM, what am I most likely doing?',
      options: [
        'Mindlessly scrolling reels / TikTok 📱',
        'Deep philosophical life thinking 🌌',
        'Midnight snacking in the kitchen 🍫',
        'Fast asleep dreaming peacefully 💤',
      ],
    ),
    ProfileQuestion(
      id: 7,
      emoji: '🧳',
      category: 'Trip Preparation',
      question: 'When packing bags for a 3-day trip, I am...',
      options: [
        'Fully packed 3 days in advance 📋',
        'Ultra minimalist: just one backpack 🎒',
        'Packing 10 extra outfits "just in case" 👗',
        'Stuffing clothes 15 mins before leaving 🏃',
      ],
    ),
    ProfileQuestion(
      id: 8,
      emoji: '✨',
      category: 'Instant Joy',
      question: 'What brings a genuine smile to my face immediately?',
      options: [
        'Cute puppies / kittens playing 🐕',
        'Hot delicious food arriving at the table 🍔',
        'An unexpected thoughtful compliment 💬',
        'Notification of money credited in bank 💸',
      ],
    ),
    ProfileQuestion(
      id: 9,
      emoji: '🦸',
      category: 'Fantasy Power',
      question: 'If I could wake up with one superpower tomorrow:',
      options: [
        'Instant teleportation anywhere on earth 🌍',
        'Reading minds and knowing thoughts 🧠',
        'Rewinding time by 1 hour ⏪',
        'Invisibility at will 👻',
      ],
    ),
    ProfileQuestion(
      id: 10,
      emoji: '🌧️',
      category: 'Favorite Season',
      question: 'Which weather or season makes me happiest?',
      options: [
        'Cozy pouring monsoon rain 🌧️',
        'Crisp chilly winter mornings ❄️',
        'Warm breezy spring flowers 🌸',
        'Bright sunny energetic summer ☀️',
      ],
    ),
  ];

  static const String _prefsKeyMyAnswers = 'profile_match_my_answers';

  /// Load user's saved answers: Map<questionId, selectedOptionIndex>
  static Future<Map<int, int>> loadMyAnswers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKeyMyAnswers);
      if (raw == null || raw.isEmpty) return {};
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map.map((k, v) => MapEntry(int.parse(k), v as int));
    } catch (e) {
      return {};
    }
  }

  /// Save user's answers
  static Future<bool> saveMyAnswers(Map<int, int> answers) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stringKeyMap = answers.map((k, v) => MapEntry(k.toString(), v));
      return await prefs.setString(_prefsKeyMyAnswers, jsonEncode(stringKeyMap));
    } catch (e) {
      return false;
    }
  }

  /// Compatibility evaluation
  static ProfileMatchScore calculateScore({
    required Map<int, int> actualAnswers,
    required Map<int, int> guessedAnswers,
  }) {
    int matches = 0;
    final total = questions.length;
    final List<bool> results = [];

    for (final q in questions) {
      final actual = actualAnswers[q.id];
      final guessed = guessedAnswers[q.id];
      final isMatch = (actual != null && guessed != null && actual == guessed);
      if (isMatch) matches++;
      results.add(isMatch);
    }

    final percentage = total > 0 ? ((matches / total) * 100).round() : 0;
    return ProfileMatchScore(
      correctMatches: matches,
      totalQuestions: total,
      matchPercentage: percentage,
      questionMatches: results,
    );
  }
}

class ProfileMatchScore {
  final int correctMatches;
  final int totalQuestions;
  final int matchPercentage;
  final List<bool> questionMatches;

  ProfileMatchScore({
    required this.correctMatches,
    required this.totalQuestions,
    required this.matchPercentage,
    required this.questionMatches,
  });

  String get tierTitle {
    if (matchPercentage >= 90) return 'Soulmate Connection 💫';
    if (matchPercentage >= 70) return 'Best Friends Level 🔥';
    if (matchPercentage >= 50) return 'Great Vibe & Chemistry ✨';
    return 'Getting Started 🌱';
  }

  String get tierDescription {
    if (matchPercentage >= 90) {
      return 'Incredible! You understand each other\'s personality and habits on an extraordinary level!';
    }
    if (matchPercentage >= 70) {
      return 'Amazing chemistry! You know their likes, quirks, and habits really well!';
    }
    if (matchPercentage >= 50) {
      return 'A solid connection! You have a lot in common, with fun surprises still to discover!';
    }
    return 'You have lots of exciting new things to talk about and explore on your next call!';
  }
}
