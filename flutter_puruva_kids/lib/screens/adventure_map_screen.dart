import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import 'godot_adventure_screen.dart';

/// Adventure card definition — all 7 adventures, all playable, no downloads.
class _AdventureCard {
  final String id;
  final String title;
  final String titleHindi;
  final String description;
  final String emoji;
  final Color themeColor;
  final Color bgGradientStart;
  final Color bgGradientEnd;
  final int estimatedMinutes;
  final String difficulty;
  final List<int> ageRange;

  const _AdventureCard({
    required this.id,
    required this.title,
    required this.titleHindi,
    required this.description,
    required this.emoji,
    required this.themeColor,
    required this.bgGradientStart,
    required this.bgGradientEnd,
    required this.estimatedMinutes,
    required this.difficulty,
    required this.ageRange,
  });
}

/// All 7 adventures — all playable, all bundled locally.
/// No download needed. No "Coming Soon" labels.
const _adventures = [
  _AdventureCard(
    id: 'jungle_mystery_01',
    title: 'Jungle Mystery',
    titleHindi: 'जंगल रहस्य',
    description: 'Jungle mein khoye haathi ke bachche ko dhundho! '
        'Footprint clues, mystery chest, hidden cave — can you solve it?',
    emoji: '🌳',
    themeColor: Color(0xFF4CAF50),
    bgGradientStart: Color(0xFF1a3a1a),
    bgGradientEnd: Color(0xFF0d1f0d),
    estimatedMinutes: 15,
    difficulty: 'Easy',
    ageRange: [5, 10],
  ),
  _AdventureCard(
    id: 'solar_system_01',
    title: 'Space Adventure',
    titleHindi: 'अंतरिक्ष यात्रा',
    description: 'Rocket mein udke planets dekho aur Energy Beacons activate karo! 🚀',
    emoji: '🚀',
    themeColor: Color(0xFF7C4DFF),
    bgGradientStart: Color(0xFF1a1040),
    bgGradientEnd: Color(0xFF0d0825),
    estimatedMinutes: 15,
    difficulty: 'Easy',
    ageRange: [5, 12],
  ),
  _AdventureCard(
    id: 'zoo_explorer_01',
    title: '3D Zoo',
    titleHindi: '3D चिड़ियाघर',
    description: 'Zoo mein ghomo! Sher, Hiran, Haathi se milo aur unke baare mein seekho! 🦁',
    emoji: '🦁',
    themeColor: Color(0xFFFF9800),
    bgGradientStart: Color(0xFF3a2010),
    bgGradientEnd: Color(0xFF1f1008),
    estimatedMinutes: 15,
    difficulty: 'Easy',
    ageRange: [4, 10],
  ),
  _AdventureCard(
    id: 'science_museum_01',
    title: 'Science World',
    titleHindi: 'विज्ञान जगत',
    description: 'Science lab mein aao! Chemicals mix karo, experiments karo! 🔬✨',
    emoji: '🔬',
    themeColor: Color(0xFF00BCD4),
    bgGradientStart: Color(0xFF0a2a35),
    bgGradientEnd: Color(0xFF05151a),
    estimatedMinutes: 15,
    difficulty: 'Medium',
    ageRange: [6, 12],
  ),
  _AdventureCard(
    id: 'museum_adventure',
    title: 'Museum Adventure',
    titleHindi: 'संग्रहालय यात्रा',
    description: 'Museum mein dino skeleton aur puratan rahasyon ki khoj karo! 🏛️',
    emoji: '🏛️',
    themeColor: Color(0xFF9C27B0),
    bgGradientStart: Color(0xFF2a0a35),
    bgGradientEnd: Color(0xFF150518),
    estimatedMinutes: 15,
    difficulty: 'Medium',
    ageRange: [6, 12],
  ),
  _AdventureCard(
    id: 'water_park',
    title: 'Water Park',
    titleHindi: 'जल उद्यान',
    description: 'Paani ke mazedaar park mein aao! Pool rings pakdo, slides karo! 💦',
    emoji: '💦',
    themeColor: Color(0xFF03A9F4),
    bgGradientStart: Color(0xFF0a2035),
    bgGradientEnd: Color(0xFF05101a),
    estimatedMinutes: 12,
    difficulty: 'Easy',
    ageRange: [4, 10],
  ),
  _AdventureCard(
    id: 'india_adventure',
    title: 'India Adventure',
    titleHindi: 'भारत यात्रा',
    description: 'Bharat ki sundar dharohar dekho — India Gate, Lal Qila, Taj Mahal! 🇮🇳',
    emoji: '🇮🇳',
    themeColor: Color(0xFFFF5722),
    bgGradientStart: Color(0xFF351008),
    bgGradientEnd: Color(0xFF1a0804),
    estimatedMinutes: 18,
    difficulty: 'Easy',
    ageRange: [5, 12],
  ),
  _AdventureCard(
    id: 'puruva_school',
    title: 'Puruva School',
    titleHindi: 'पुरुवा स्कूल',
    description: 'ABC, Hindi Varnamala, Maths Table, Shapes & Colors seekho 3D classroom mein! 🏫',
    emoji: '🏫',
    themeColor: Color(0xFF3B82F6),
    bgGradientStart: Color(0xFF102040),
    bgGradientEnd: Color(0xFF081022),
    estimatedMinutes: 12,
    difficulty: 'Easy',
    ageRange: [3, 10],
  ),
  _AdventureCard(
    id: 'park_adventure',
    title: '3D Park',
    titleHindi: '3D पार्क',
    description: 'Duck pond, nature Mystery Box, aur green trees ke saath khelte hue seekho! 🌳',
    emoji: '🌳',
    themeColor: Color(0xFF10B981),
    bgGradientStart: Color(0xFF0b2e22),
    bgGradientEnd: Color(0xFF061912),
    estimatedMinutes: 10,
    difficulty: 'Easy',
    ageRange: [4, 10],
  ),
  _AdventureCard(
    id: 'city_adventure',
    title: '3D City',
    titleHindi: '3D शहर',
    description: 'Traffic lights, city helpers, Mystery Box & Puzzle Box solve karke level unlock karo! 🚦',
    emoji: '🏙️',
    themeColor: Color(0xFF6366F1),
    bgGradientStart: Color(0xFF1a1a40),
    bgGradientEnd: Color(0xFF0d0d22),
    estimatedMinutes: 12,
    difficulty: 'Easy',
    ageRange: [5, 12],
  ),
  _AdventureCard(
    id: 'hill_station_adventure',
    title: '3D Hill Station',
    titleHindi: 'पहाड़ी सैर',
    description: 'Toy train, cool mountains, clouds, aur Mystery Box puzzles explore karo! ⛰️',
    emoji: '⛰️',
    themeColor: Color(0xFF06B6D4),
    bgGradientStart: Color(0xFF0a2a38),
    bgGradientEnd: Color(0xFF05151d),
    estimatedMinutes: 12,
    difficulty: 'Easy',
    ageRange: [5, 12],
  ),
];

/// AdventureMapScreen — All 7 adventures, all playable, zero "Coming Soon",
/// zero downloads. Tap PLAY to instantly launch the bundled Godot adventure.
class AdventureMapScreen extends StatefulWidget {
  final String? callId;

  const AdventureMapScreen({super.key, this.callId});

  @override
  State<AdventureMapScreen> createState() => _AdventureMapScreenState();
}

class _AdventureMapScreenState extends State<AdventureMapScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _entryController;
  late Animation<double> _entryAnimation;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _entryAnimation = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
    );
    _entryController.forward();
  }

  @override
  void dispose() {
    _entryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080c10),
      body: SafeArea(
        child: FadeTransition(
          opacity: _entryAnimation,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              _buildHeroTagline(),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: _adventures.length,
                  itemBuilder: (ctx, i) =>
                      _buildAdventureCard(_adventures[i], i),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Header ─────────────────────────────────────────────────────────────────

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: Colors.white10,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70, size: 16),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Adventure World',
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
                Text(
                  'एडवेंचर चुनो और खेलो! 🌟',
                  style: GoogleFonts.outfit(
                    color: Colors.white54,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const Text('🗺️', style: TextStyle(fontSize: 26)),
        ],
      ),
    );
  }

  Widget _buildHeroTagline() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1a3040), Color(0xFF0d1820)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          const Text('🎮', style: TextStyle(fontSize: 18)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '7 adventures — sabhi bundled & playable! Koi download nahi.',
              style: GoogleFonts.outfit(
                color: Colors.white60,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Adventure Card ─────────────────────────────────────────────────────────

  Widget _buildAdventureCard(_AdventureCard adventure, int index) {
    return AnimatedSlide(
      offset: Offset(0, _entryController.value < 0.95 ? 0.08 * (index % 3) : 0),
      duration: Duration(milliseconds: 450 + index * 60),
      curve: Curves.easeOutCubic,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [adventure.bgGradientStart, adventure.bgGradientEnd],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: adventure.themeColor.withOpacity(0.35),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: adventure.themeColor.withOpacity(0.12),
              blurRadius: 8,
              spreadRadius: -2,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              splashColor: adventure.themeColor.withOpacity(0.2),
              highlightColor: adventure.themeColor.withOpacity(0.08),
              borderRadius: BorderRadius.circular(16),
              onTap: () => _launchAdventure(adventure),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Emoji icon (compact)
                    _buildEmojiIcon(adventure),
                    const SizedBox(width: 10),
                    // Content
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            adventure.titleHindi,
                            style: GoogleFonts.outfit(
                              color: adventure.themeColor,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.3,
                            ),
                          ),
                          Text(
                            adventure.title,
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            adventure.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.55),
                              fontSize: 10,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          // Pills — scrollable to prevent horizontal overflow
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const NeverScrollableScrollPhysics(),
                            child: Row(
                              children: [
                                _pill('⏱ ${adventure.estimatedMinutes}m',
                                    adventure.themeColor),
                                const SizedBox(width: 4),
                                _pill(adventure.difficulty, adventure.themeColor),
                                const SizedBox(width: 4),
                                _pill(
                                    'Age ${adventure.ageRange[0]}-${adventure.ageRange[1]}',
                                    adventure.themeColor),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // PLAY button (compact)
                    _buildPlayButton(adventure),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmojiIcon(_AdventureCard adventure) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: adventure.themeColor.withOpacity(0.12),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: adventure.themeColor.withOpacity(0.3),
          width: 1.2,
        ),
        gradient: RadialGradient(
          colors: [
            adventure.themeColor.withOpacity(0.18),
            adventure.themeColor.withOpacity(0.04),
          ],
        ),
      ),
      child: Center(
        child: Text(adventure.emoji, style: const TextStyle(fontSize: 20)),
      ),
    );
  }

  Widget _buildPlayButton(_AdventureCard adventure) {
    return GestureDetector(
      onTap: () => _launchAdventure(adventure),
      child: Container(
        width: 46,
        height: 40,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              adventure.themeColor,
              adventure.themeColor.withOpacity(0.75),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(11),
          boxShadow: [
            BoxShadow(
              color: adventure.themeColor.withOpacity(0.45),
              blurRadius: 8,
              spreadRadius: -2,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 17),
            Text(
              'PLAY',
              style: GoogleFonts.outfit(
                color: Colors.white,
                fontSize: 8.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.25), width: 0.8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 8.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // ── Launch ─────────────────────────────────────────────────────────────────

  void _launchAdventure(_AdventureCard adventure) {
    HapticFeedback.mediumImpact();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GodotAdventureScreen(
          adventureId: adventure.id,
          adventureTitle: adventure.title,
          callId: widget.callId,
          onGodotEvent: (event) {
            debugPrint('[AdventureMap] Godot event: ${event['event']}');
          },
        ),
      ),
    );
  }
}
