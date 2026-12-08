import 'dart:math';
import 'kids_social_service.dart';

class MysteryChallenge {
  final String id;
  final String title;
  final String question;
  final List<String> options;
  final List<String> acceptedAnswers;
  final String hint;
  final String extraHint;
  final int rewardStars;
  final String worldTag;

  const MysteryChallenge({
    required this.id,
    required this.title,
    required this.question,
    required this.options,
    required this.acceptedAnswers,
    required this.hint,
    this.extraHint = '',
    required this.rewardStars,
    required this.worldTag,
  });

  String hintForLevel(int level) {
    if (level <= 1 || extraHint.isEmpty) return hint;
    return '$hint\nExtra Clue: $extraHint';
  }
}

/// Decoupled Mystery Box service supporting both tap-to-answer (MCQ) and free-text typing.
class MysteryBoxService {
  MysteryBoxService._();
  static final MysteryBoxService instance = MysteryBoxService._();

  static const List<MysteryChallenge> _challenges = [
    MysteryChallenge(
      id: 'mb_zoo_lion',
      title: 'Jungle Mystery Box 🦁',
      question: 'Who is known as the King of the Jungle? (Type or Tap)',
      options: ['Lion', 'Elephant', 'Deer', 'Monkey'],
      acceptedAnswers: ['lion', 'sher', 'the lion'],
      hint: 'It has a big golden mane and roars loudly!',
      rewardStars: 5,
      worldTag: 'zoo',
    ),
    MysteryChallenge(
      id: 'mb_park_nature',
      title: 'Park Mystery Box 🌳',
      question: 'Which gas do green trees give us to breathe?',
      options: ['Oxygen', 'Smoke', 'Dust', 'Salt'],
      acceptedAnswers: ['oxygen', 'o2'],
      hint: 'It starts with the letter O!',
      rewardStars: 5,
      worldTag: 'park',
    ),
    MysteryChallenge(
      id: 'mb_city_traffic',
      title: 'City Mystery Box 🚦',
      question: 'On a traffic signal, which color means STOP?',
      options: ['Red', 'Green', 'Blue', 'Purple'],
      acceptedAnswers: ['red', 'laal', 'lal'],
      hint: 'It is the color of an apple!',
      rewardStars: 4,
      worldTag: 'city',
    ),
    MysteryChallenge(
      id: 'mb_math_count',
      title: 'School Mystery Box 🔢',
      question: 'What is 5 + 3?',
      options: ['8', '6', '9', '7'],
      acceptedAnswers: ['8', 'eight', 'aath'],
      hint: 'Count 3 steps after 5: 6, 7, ...',
      rewardStars: 4,
      worldTag: 'school',
    ),
    MysteryChallenge(
      id: 'mb_hill_sky',
      title: 'Hill Station Mystery Box ⛰️',
      question: 'Which star gives Earth light and warmth during the day?',
      options: ['Sun', 'Moon', 'Mars', 'Comet'],
      acceptedAnswers: ['sun', 'the sun', 'suraj', 'surya'],
      hint: 'It shines bright in the morning sky!',
      rewardStars: 5,
      worldTag: 'hill_station',
    ),
  ];

  final _rng = Random();
  final Set<String> _awardedChallengeIds = <String>{};

  MysteryChallenge nextChallenge({String? excludeId}) {
    final pool = excludeId == null
        ? _challenges
        : _challenges.where((c) => c.id != excludeId).toList();
    return pool[_rng.nextInt(pool.length)];
  }

  bool evaluateAnswer(MysteryChallenge challenge, String userAnswer) {
    final normalized = userAnswer.trim().toLowerCase();
    if (normalized.isEmpty) return false;
    return challenge.acceptedAnswers.any((ans) => ans.toLowerCase() == normalized);
  }

  Future<bool> awardStars(MysteryChallenge challenge) async {
    final today = DateTime.now().toIso8601String().split('T').first;
    final key = 'mb_${challenge.id}_$today';
    if (_awardedChallengeIds.contains(key)) {
      return false;
    }
    _awardedChallengeIds.add(key);
    return KidsSocialService.instance.recordStarsReward(
      starsDelta: challenge.rewardStars,
      world: challenge.worldTag,
      nextRecommendation: '${challenge.worldTag}_adventure',
      idempotencyKey: key,
    );
  }
}
