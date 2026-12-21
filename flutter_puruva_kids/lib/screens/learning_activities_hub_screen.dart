import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../features/chat/kids_chat_room_screen.dart';
import '../../services/api_client.dart';
import 'kids_social_lobby_screen.dart';

/// Dedicated full-screen grouped box-grid page for all Learning Activities.
/// Keeps the side drawer super simple so kids never get overwhelmed.
class LearningActivitiesHubScreen extends StatelessWidget {
  final String userId;
  final String apiBaseUrl;

  const LearningActivitiesHubScreen({
    super.key,
    required this.userId,
    required this.apiBaseUrl,
  });

  static const List<Map<String, dynamic>> _groups = [
    {
      'title': '📚 Study & Basics',
      'subtitle': 'Letters, numbers & everyday skills',
      'items': [
        {'emoji': '🔤', 'title': 'ABC Alphabets', 'cat': 'alphabet', 'c1': 0xFF1D4ED8, 'c2': 0xFF3B82F6},
        {'emoji': '🕉️', 'title': 'Hindi Varnamala', 'cat': 'varnamala', 'c1': 0xFFC2410C, 'c2': 0xFFF97316},
        {'emoji': '🔢', 'title': 'Counting 1–100', 'cat': 'counting', 'c1': 0xFF047857, 'c2': 0xFF10B981},
        {'emoji': '✖️', 'title': 'Maths Tables', 'cat': 'maths_table', 'c1': 0xFF0F766E, 'c2': 0xFF14B8A6},
        {'emoji': '🗣️', 'title': 'Phonics & Words', 'cat': 'reading_word', 'c1': 0xFF0369A1, 'c2': 0xFF0EA5E9},
        {'emoji': '🕒', 'title': 'Clock & Time', 'cat': 'clock_lesson', 'c1': 0xFF92400E, 'c2': 0xFFD97706},
      ],
    },
    {
      'title': '📖 Stories, Rhymes & Fun',
      'subtitle': 'Listen, sing & explore the world',
      'items': [
        {'emoji': '📖', 'title': 'Moral Stories', 'cat': 'story', 'c1': 0xFF5B21B6, 'c2': 0xFF8B5CF6},
        {'emoji': '🎵', 'title': 'Rhymes & Poems', 'cat': 'rhyme', 'c1': 0xFF9D174D, 'c2': 0xFFEC4899},
        {'emoji': '🌟', 'title': 'Good Habits', 'cat': 'habit', 'c1': 0xFFA16207, 'c2': 0xFFEAB308},
        {'emoji': '🏛️', 'title': 'India Places', 'cat': 'place', 'c1': 0xFFB45309, 'c2': 0xFFF59E0B},
        {'emoji': '💬', 'title': 'Daily Quotes', 'cat': 'daily_quote', 'c1': 0xFF4338CA, 'c2': 0xFF6366F1},
        {'emoji': '📅', 'title': 'Days & Months', 'cat': 'calendar', 'c1': 0xFF0E7490, 'c2': 0xFF06B6D4},
      ],
    },
    {
      'title': '🧠 Brain, Art & Play',
      'subtitle': 'Quizzes, puzzles, drawing & games',
      'items': [
        {'emoji': '🎯', 'title': 'Quick Quiz', 'cat': 'quiz', 'c1': 0xFFDC2626, 'c2': 0xFFEF4444},
        {'emoji': '🧩', 'title': 'Brain Puzzles', 'cat': 'puzzle', 'c1': 0xFF0F766E, 'c2': 0xFF2DD4BF},
        {'emoji': '💡', 'title': 'Curiosity & Why', 'cat': 'curiosity', 'c1': 0xFF7E22CE, 'c2': 0xFFA855F7},
        {'emoji': '🎨', 'title': 'Drawing Studio', 'cat': 'drawing_sketch', 'c1': 0xFFBE185D, 'c2': 0xFFF43F5E},
        {'emoji': '🎹', 'title': 'Music & Videos', 'cat': 'instrument', 'c1': 0xFF6D28D9, 'c2': 0xFF8B5CF6},
        {'emoji': '🎮', 'title': 'Play 16 Games', 'cat': '__games__', 'c1': 0xFF047857, 'c2': 0xFF22C55E},
      ],
    },
  ];

  void _openItem(BuildContext context, Map<String, dynamic> item) {
    HapticFeedback.lightImpact();
    final cat = (item['cat'] ?? '').toString();
    if (cat == '__games__') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const KidsSocialLobbyScreen()));
      return;
    }
    final uid = userId.isNotEmpty ? userId : (ApiClient.user?['id']?.toString() ?? 'kid');
    final base = apiBaseUrl.isNotEmpty ? apiBaseUrl : ApiClient.baseUrl;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => KidsChatRoomScreen(
          apiBaseUrl: base,
          userId: uid,
          title: (item['title'] ?? 'Puruva AI').toString(),
          isPuruvaAi: true,
          initialCategory: cat,
          focusItemCount: 10,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF09071A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF14112C),
        elevation: 0,
        title: const Text(
          '🎯 Learning Activities',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        physics: const BouncingScrollPhysics(),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1B4B),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF6366F1).withOpacity(0.4)),
            ),
            child: const Text(
              '✨ Koi bhi box tap karo — chat mein usi type ke 10 mazedar activities aayenge!',
              style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
          ..._groups.map((group) {
            final items = (group['items'] as List).cast<Map<String, dynamic>>();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group['title'] as String,
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 2),
                Text(
                  group['subtitle'] as String,
                  style: const TextStyle(color: Colors.white54, fontSize: 11.5),
                ),
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.65,
                  ),
                  itemBuilder: (_, idx) {
                    final it = items[idx];
                    final c1 = Color(it['c1'] as int);
                    final c2 = Color(it['c2'] as int);
                    return GestureDetector(
                      onTap: () => _openItem(context, it),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [c1, c2], begin: Alignment.topLeft, end: Alignment.bottomRight),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white24, width: 1.2),
                          boxShadow: [
                            BoxShadow(color: c2.withOpacity(0.28), offset: const Offset(0, 4), blurRadius: 0),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(it['emoji'] as String, style: const TextStyle(fontSize: 26)),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withOpacity(0.25),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    it['cat'] == '__games__' ? '16 GAMES' : '10 SET',
                                    style: const TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w800),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              it['title'] as String,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w900),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 20),
              ],
            );
          }),
        ],
      ),
    );
  }
}
