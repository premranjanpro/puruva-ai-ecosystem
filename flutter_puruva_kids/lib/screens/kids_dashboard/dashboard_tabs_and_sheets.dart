part of '../kids_interactive_dashboard_screen.dart';

extension _DashboardTabsAndSheetsExt on _KidsInteractiveDashboardScreenState {
  // Menu Tab 0: Activities Catalog
  // ── Adventure World Entry ──────────────────────────────────────────────────

  void _openAdventureMap() {
    HapticFeedback.heavyImpact();
    // Reset skill bridge so the new session re-discovers port
    AgentSkillBridge.instance.reset();
    _applyState(() => _isMenuOpen = false);
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, _) => AdventureMapScreen(
          callId: _currentCallId,
        ),
        transitionsBuilder: (context, animation, _, child) {
          return FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.0).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              ),
              child: child,
            ),
          );
        },
        transitionDuration: const Duration(milliseconds: 380),
      ),
    );
  }

  void _openMysteryBox() {
    HapticFeedback.mediumImpact();
    _applyState(() => _isMenuOpen = false);
    MysteryBoxSheet.show(
      context,
      onRewardEarned: (stars) {
        _celebrationController.triggerReward(starsEarned: stars);
      },
    );
  }

  void _openSocialLobby() {
    HapticFeedback.mediumImpact();
    _applyState(() => _isMenuOpen = false);
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const KidsSocialLobbyScreen()),
    );
  }

  void _persistDashboardTimelineEvent({
    required String sender,
    required String msgType,
    required String content,
    Map<String, dynamic>? payload,
    int starsDelta = 0,
    String? agentTask,
    String? toolName,
  }) {
    final uid = ApiClient.user?['id']?.toString() ?? '';
    if (uid.isEmpty || content.trim().isEmpty) return;
    ApiClient.post('/api/kids/chat/messages', {
      'userId': uid,
      'peerId': 'puruva_ai',
      'sender': sender,
      'msgType': msgType,
      'content': content.trim(),
      'payloadJson': payload != null ? jsonEncode(payload) : null,
      'starsDelta': starsDelta,
      'source': 'voice',
      'callSessionId': _currentCallId,
      'agentTask': agentTask ?? msgType,
      'toolName': toolName ?? 'dashboard_ui',
    }).catchError((_) => <String, dynamic>{});
  }

  Future<void> _openKidsChat() async {
    HapticFeedback.mediumImpact();
    _applyState(() => _isMenuOpen = false);
    final uid = ApiClient.user?['id']?.toString() ?? 'guest';
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => KidsChatListScreen(
          apiBaseUrl: ApiClient.baseUrl,
          userId: uid,
        ),
      ),
    );
    try {
      final data = await ApiClient.get('/api/kids/chat/history?userId=${Uri.encodeComponent(uid)}&peerId=puruva_ai');
      if (data is Map<String, dynamic>) {
        final chatStars = data['totalStars'] is int ? data['totalStars'] as int : 0;
        if (chatStars > _celebrationController.totalStars) {
          _applyState(() {
            _celebrationController.totalStars = chatStars;
          });
        }
      }
    } catch (_) {}
  }

  /// Glowing compact banner shown in the main listening view for instant discovery.
  Widget _buildAdventureWorldBanner({bool isCompact = false}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
      onTap: _openAdventureMap,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: isCompact ? 5 : 6.5),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xff1a2f1a), Color(0xff0f2a1a), Color(0xff0d1f2d)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xff22c55e).withOpacity(0.5), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xff22c55e).withOpacity(0.16),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // Animated jungle icon container
            Container(
              width: isCompact ? 30 : 34,
              height: isCompact ? 30 : 34,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xff16a34a), Color(0xff15803d)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xff22c55e).withOpacity(0.45),
                    blurRadius: 6,
                    offset: const Offset(0, 1.5),
                  ),
                ],
              ),
              child: Center(
                child: Text('🌴', style: TextStyle(fontSize: isCompact ? 16 : 18)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Puruva Adventure World',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: isCompact ? 11.5 : 12.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xff22c55e).withOpacity(0.25),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: const Color(0xff22c55e).withOpacity(0.5)),
                        ),
                        child: const Text(
                          '3D',
                          style: TextStyle(
                            color: Color(0xff4ade80),
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '3D Jungle • Zoo • Solar System — with Puruva!',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: const Color(0xff86efac),
                      fontSize: isCompact ? 9.5 : 10.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 9, vertical: isCompact ? 3.5 : 5),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xff16a34a), Color(0xff15803d)],
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xff22c55e).withOpacity(0.45),
                    blurRadius: 6,
                    offset: const Offset(0, 1.5),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.play_arrow_rounded, color: Colors.white, size: 14),
                  SizedBox(width: 2),
                  Text(
                    'Play',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: _openMysteryBox,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xff451a03), Color(0xff78350f)]),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0x88f59e0b)),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('🎁', style: TextStyle(fontSize: 14)),
                      SizedBox(width: 6),
                      Text(
                        'Mystery Box',
                        style: TextStyle(color: Color(0xfffde68a), fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: _openSocialLobby,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xff1e1b4b), Color(0xff312e81)]),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0x88818cf8)),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.videocam_rounded, size: 15, color: Color(0xffa5b4fc)),
                      SizedBox(width: 6),
                      Text(
                        'Friends & Play',
                        style: TextStyle(color: Color(0xffe0e7ff), fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Hero card shown at top of Activities tab.
  Widget _buildAdventureWorldActivityCard() {
    return GestureDetector(
      onTap: _openAdventureMap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xff052e16), Color(0xff0f2a1a), Color(0xff083344)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xff22c55e).withOpacity(0.6), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xff22c55e).withOpacity(0.22),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            // Big emoji badge (compact)
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xff16a34a), Color(0xff0d9488)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xff22c55e).withOpacity(0.55),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Center(
                child: Text('🌴', style: TextStyle(fontSize: 22)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Flexible(
                        child: Text(
                          'Puruva Adventure World',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xff22c55e).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: const Color(0xff22c55e).withOpacity(0.5)),
                        ),
                        child: const Text(
                          '3D',
                          style: TextStyle(color: Color(0xff4ade80), fontSize: 8.5, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Explore Jungle 🌿 • Zoo 🦁 • Space 🚀',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Color(0xff86efac), fontSize: 10.5, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 1),
                  const Text(
                    'Solve puzzles with Puruva in a 3D world!',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white54, fontSize: 9.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xff16a34a),
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size(0, 30),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: _openAdventureMap,
              icon: const Icon(Icons.explore_rounded, size: 13),
              label: const Text('Play', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }

  // ── Activities Tab ─────────────────────────────────────────────────────────
  Widget _buildActivitiesTab() {
    final activities = [
      {'title': 'AI Mode (Universal)', 'subtitle': 'Chat with Puruva AI & Ask Anything', 'emoji': '🤖', 'id': 'ai_mode', 'color': const Color(0xff3b82f6)},
      {'title': 'English Phonics', 'subtitle': 'A to Z Alphabet cards & quizzes', 'emoji': '🔤', 'id': 'topic_abcd', 'color': const Color(0xff06b6d4)},
      {'title': 'Hindi Varnamala', 'subtitle': 'क, ख, ग & Shabdh gyan', 'emoji': '📖', 'id': 'topic_hindi', 'color': const Color(0xfff97316)},
      {'title': 'Maths Magic', 'subtitle': 'Count 1 to 100 & Shapes', 'emoji': '🔢', 'id': 'topic_maths', 'color': const Color(0xff10b981)},
      {'title': 'Panchatantra Stories', 'subtitle': 'Akbar Birbal & Moral tales', 'emoji': '📚', 'id': 'topic_story', 'color': const Color(0xff8b5cf6)},
      {'title': 'Sweet Rhymes', 'subtitle': 'Chanda Mama & Balgeet', 'emoji': '🎶', 'id': 'topic_rhymes', 'color': const Color(0xffec4899)},
      {'title': 'Good Habits', 'subtitle': 'Daily manners & brushing', 'emoji': '⭐', 'id': 'topic_habits', 'color': const Color(0xffeab308)},
      {'title': 'Painting Canvas', 'subtitle': 'Draw & Color with Palette', 'emoji': '🎨', 'id': 'topic_painting', 'color': const Color(0xffec4899)},
      {'title': 'Fun Brain Games', 'subtitle': 'Memory Match & Tic-Tac-Toe', 'emoji': '🎮', 'id': 'topic_games', 'color': const Color(0xff3b82f6)},
      {'title': 'Places & Wonders', 'subtitle': 'Taj Mahal & India Monuments', 'emoji': '🏛️', 'id': 'topic_places', 'color': const Color(0xfff59e0b)},
      {'title': 'Story Videos', 'subtitle': 'Educational Cartoons & Moral Tales', 'emoji': '🎬', 'id': 'topic_videos', 'color': const Color(0xffef4444)},
      {'title': 'Magic Piano & Drums', 'subtitle': 'Rainbow Piano Keys & Beats', 'emoji': '🎹', 'id': 'topic_music', 'color': const Color(0xffa855f7)},
      {'title': 'Animal Safari & Sounds', 'subtitle': 'Real animal roars & jungle facts', 'emoji': '🦁', 'id': 'topic_animals', 'color': const Color(0xff10b981)},
    ];

    return ListView(
      physics: const BouncingScrollPhysics(),
      children: [
        // ── Quick Hub Cards inside Top-Left Menu (Clean Home stays uncluttered!) ──────────
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildMenuQuickAction('🌴', 'Adventure 3D', const Color(0xff16a34a), _openAdventureMap),
            _buildMenuQuickAction('🎁', 'Mystery Box', const Color(0xfff59e0b), _openMysteryBox),
            _buildMenuQuickAction('💬', 'Puruva Chat', const Color(0xff0ea5e9), _openKidsChat),
            _buildMenuQuickAction('👥', 'Friends & Play', const Color(0xff6366f1), _openSocialLobby),
            _buildMenuQuickAction('⚙️', 'Settings', const Color(0xff3b82f6), () => _applyState(() => _selectedMenuTab = 1)),
            _buildMenuQuickAction('🔒', 'Child Profile', const Color(0xff8b5cf6), () => _promptParentMathUnlock(context)),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          '🎯 Select an activity for Puruva AI:',
          style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        ...activities.map((a) {
          final color = a['color'] as Color;
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: const Color(0xff14112c),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withOpacity(0.3)),
            ),
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(a['emoji'] as String, style: const TextStyle(fontSize: 20)),
              ),
              title: Text(a['title'] as String, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
              subtitle: Text(a['subtitle'] as String, style: const TextStyle(color: Colors.white54, fontSize: 11)),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  minimumSize: const Size(0, 26),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => _startRandomActivity(a['id'] as String, a['title'] as String),
                child: const Text('Start', style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildMenuQuickAction(String emoji, String label, Color col, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: col.withOpacity(0.16),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: col.withOpacity(0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 15)),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  // Menu Tab 1: Buddy Call Settings
  Widget _buildCallTab() {
    return ListView(
      physics: const BouncingScrollPhysics(),
      children: [
        const Text('📞 Voice & Companion Settings', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xff14112c),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Audio Status: Live WebRTC Active', style: TextStyle(color: Color(0xff10b981), fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(height: 6),
              Text('Connection Duration: ${_formatDuration(_callDurationSeconds)}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 6),
              Text('AI Persona: ${_activeCharacter?['name'] ?? 'Puruva Kids Tutor'}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff3b82f6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Audio calibration complete!')),
                  );
                },
                icon: const Icon(Icons.tune, color: Colors.white, size: 16),
                label: const Text('Calibrate Microphone', style: TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Menu Tab 2: Friends
  Widget _buildFriendsTab() {
    final friends = [
      {'name': 'Aarav (Grade 2)', 'stars': 42, 'avatar': '👦', 'online': true},
      {'name': 'Pari (UKG)', 'stars': 38, 'avatar': '👧', 'online': true},
      {'name': 'Kabir (Grade 1)', 'stars': 29, 'avatar': '🚀', 'online': false},
      {'name': 'Ananya (LKG)', 'stars': 35, 'avatar': '🌸', 'online': true},
    ];

    return ListView(
      physics: const BouncingScrollPhysics(),
      children: [
        const Text('👥 Learning Buddies & Classmates', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        ...friends.map((f) {
          final isOnline = f['online'] as bool;
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: const Color(0xff14112c),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
            ),
            child: ListTile(
              leading: Text(f['avatar'] as String, style: const TextStyle(fontSize: 24)),
              title: Text(f['name'] as String, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
              subtitle: Text(
                isOnline ? '🟢 Online now' : '⚪ Offline',
                style: TextStyle(color: isOnline ? const Color(0xff10b981) : Colors.white38, fontSize: 11),
              ),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff8b5cf6),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  _celebrationController.triggerReward(starsEarned: 1, newTotal: _celebrationController.totalStars + 1);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Sent High-Five to ${f['name']}! ⭐')),
                  );
                },
                child: const Text('High-Five ✋', style: TextStyle(color: Colors.white, fontSize: 11)),
              ),
            ),
          );
        }),
      ],
    );
  }

  // Menu Tab 3: Reports & Progress
  Widget _buildReportsTab() {
    return ListView(
      physics: const BouncingScrollPhysics(),
      children: [
        const Text('📊 Daily Learning Progress', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xff1e183a), Color(0xff15102c)]),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0x44f59e0b), width: 1.2),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildStatCard('⭐ Stars', '${_celebrationController.totalStars}', Colors.amber),
                  _buildStatCard('⏱️ Minutes', '${_callDurationSeconds ~/ 60}m', Colors.cyanAccent),
                  _buildStatCard('🎯 Quiz Score', '92%', Colors.greenAccent),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Super job! You are in the top 5% of young learners today. Keep it up! 🏆',
                style: TextStyle(color: Colors.white70, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 3),
        Text(label, style: const TextStyle(color: Colors.white60, fontSize: 11)),
      ],
    );
  }

  // Menu Tab 4: Profile (Parental Gate Protected)
  Widget _buildProfileTab() {
    final userName = ApiClient.user?['name'] ?? 'Little Champ';
    return ListView(
      physics: const BouncingScrollPhysics(),
      children: [
        const Text(
          '🔒 Parental Lock & Profile',
          style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xff181335), Color(0xff100c24)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xff8b5cf6).withOpacity(0.35)),
          ),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xff8b5cf6), Color(0xffec4899)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xff8b5cf6).withOpacity(0.4),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(Icons.lock_rounded, color: Colors.white, size: 30),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Parent Zone • $userName',
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'Profile settings, buddy character selection, learning reports, and session logout are protected by a parental math challenge.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.4),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xff8b5cf6),
                    foregroundColor: Colors.white,
                    elevation: 4,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () => _promptParentMathUnlock(context),
                  icon: const Icon(Icons.calculate_rounded, size: 20),
                  label: const Text(
                    'Solve Math Puzzle & Open Profile 🚀',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }


  void _showTopicPickerBottomSheet() {
    HapticFeedback.mediumImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final topics = [
          {'id': 'ai_mode', 'title': 'AI Mode (Universal Buddy)', 'emoji': '🤖', 'tag': 'BUDDY', 'color': const Color(0xff3b82f6)},
          {'id': 'topic_story', 'title': 'Panchatantra Stories', 'emoji': '📚', 'tag': 'FULL STORY', 'color': const Color(0xff8b5cf6)},
          {'id': 'topic_abcd', 'title': 'English Phonics', 'emoji': '🔤', 'tag': 'A-Z', 'color': const Color(0xff06b6d4)},
          {'id': 'topic_hindi', 'title': 'Hindi Varnamala', 'emoji': '📖', 'tag': 'अ-ज्ञ', 'color': const Color(0xfff97316)},
          {'id': 'topic_maths', 'title': 'Maths Magic', 'emoji': '🔢', 'tag': '1-100', 'color': const Color(0xff10b981)},
          {'id': 'topic_rhymes', 'title': 'Sweet Rhymes', 'emoji': '🎶', 'tag': 'SONGS', 'color': const Color(0xffec4899)},
          {'id': 'topic_habits', 'title': 'Good Habits', 'emoji': '⭐', 'tag': 'MANNER', 'color': const Color(0xffeab308)},
          {'id': 'topic_painting', 'title': 'Painting Canvas', 'emoji': '🎨', 'tag': 'DRAW', 'color': const Color(0xffa855f7)},
          {'id': 'topic_games', 'title': 'Fun Brain Games', 'emoji': '🎮', 'tag': 'GAMES', 'color': const Color(0xff3b82f6)},
          {'id': 'topic_places', 'title': 'Places & Wonders', 'emoji': '🏛️', 'tag': 'MONUMENTS', 'color': const Color(0xfff59e0b)},
          {'id': 'topic_videos', 'title': 'Story Videos', 'emoji': '🎬', 'tag': 'THEATRE', 'color': const Color(0xffef4444)},
          {'id': 'topic_music', 'title': 'Rainbow Piano', 'emoji': '🎹', 'tag': 'TUNES', 'color': const Color(0xff06b6d4)},
          {'id': 'topic_animals', 'title': 'Animal Safari', 'emoji': '🦁', 'tag': 'ROARS', 'color': const Color(0xff10b981)},
        ];

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.72,
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          decoration: const BoxDecoration(
            color: Color(0xff120f26),
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            boxShadow: [
              BoxShadow(color: Colors.black54, blurRadius: 20, offset: Offset(0, -4)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '🎯 Choose Learning Topic',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xff8b5cf6).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text('Interactive', style: TextStyle(color: Color(0xffc084fc), fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  itemCount: topics.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) {
                    final t = topics[idx];
                    final isSelected = (t['id'] == _currentActivityId) || 
                                       (t['id'] == 'ai_mode' && _selectedCategory == 'AI Mode');
                    final color = t['color'] as Color;

                    return GestureDetector(
                      onTap: () {
                        Navigator.pop(ctx);
                        if (t['id'] == 'ai_mode') {
                          _applyState(() {
                            _selectedCategory = 'AI Mode';
                            _currentActivityId = 'ai_mode';
                            _activeQuizQuestionData = null;
                            _activeInteractiveSheetData = null;
                            _isMenuOpen = false;
                            _liveSubtitle = 'AI Mode active hai! Kuch bhi pooch sakte ho!';
                            _updateKaraokeWords(_liveSubtitle);
                          });
                          _speakText('Main AI Mode mein hoon! Chalo baatein karte hain!');
                        } else {
                          _sendTopicPrompt(t['id'] as String, t['title'] as String);
                        }
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: isSelected ? color.withOpacity(0.2) : const Color(0xff1a1535),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected ? color : Colors.white.withOpacity(0.08),
                            width: isSelected ? 1.6 : 1,
                          ),
                          boxShadow: isSelected
                              ? [BoxShadow(color: color.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 2))]
                              : null,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: color.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(t['emoji'] as String, style: const TextStyle(fontSize: 20)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t['title'] as String,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Puruva AI Interactive • ${t['tag']}',
                                    style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 10.5),
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected)
                              Icon(Icons.check_circle_rounded, color: color, size: 20)
                            else
                              const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white30, size: 14),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
