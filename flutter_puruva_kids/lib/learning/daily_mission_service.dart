class ChildProfile {
  final String id;
  final String name;
  final int age;
  final String classLevel;
  final String preferredLanguage;

  const ChildProfile({
    required this.id,
    required this.name,
    required this.age,
    required this.classLevel,
    this.preferredLanguage = 'hinglish',
  });
}

class DailyMission {
  final String title;
  final List<String> tasks;
  final int completedCount;

  const DailyMission({
    required this.title,
    required this.tasks,
    this.completedCount = 0,
  });

  double get progress => tasks.isEmpty ? 0 : completedCount / tasks.length;
}

class DailyMissionService {
  static DailyMission generateForAge(int age) {
    if (age <= 5) {
      return const DailyMission(
        title: "Today's Explorer Mission",
        tasks: ['Learn 5 Flowers', 'Count 1 to 10', 'Complete 1 Puzzle'],
      );
    }
    return const DailyMission(
      title: "Today's Smart Learner Mission",
      tasks: ['5-Question Subject Quiz', 'Hindi Varnamala Practice', '1 Story Scene'],
    );
  }
}
