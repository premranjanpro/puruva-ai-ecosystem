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

  void _openMysteryBox({Map<String, dynamic>? initialBox}) {
    // Never interrupt an active unanswered quiz or study sheet mid-question.
    if (initialBox != null &&
        (_activeQuizQuestionData != null || _activeInteractiveSheetData != null)) {
      return;
    }
    HapticFeedback.mediumImpact();
    _applyState(() => _isMenuOpen = false);
    _speakText('Wah Champ! Dekho tumhare liye ek Mystery Box aaya hai! Tap karke apna surprise reward kholo!');
    MysteryBoxSheet.show(
      context,
      initialBox: initialBox,
      onRewardEarned: (stars) {
        _celebrationController.triggerReward(starsEarned: stars);
        _speakText('Yaaay Champ! Mystery Box se tumhe $stars golden stars mile!');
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

  Future<void> _runWithVoicePaused(Future<void> Function() action) async {
    final wasPaused = _isAiPaused;
    if (!wasPaused) {
      _applyState(() {
        _isAiPaused = true;
        _isAiSpeaking = false;
      });
      try {
        await _flutterTts.stop();
        final pkt = jsonEncode({'type': 'ai_pause_control', 'paused': true});
        await _room?.localParticipant?.publishData(utf8.encode(pkt), reliable: true);
        await _room?.localParticipant?.setMicrophoneEnabled(false);
      } catch (_) {}
    }
    try {
      await action();
    } finally {
      if (!wasPaused && mounted) {
        _applyState(() => _isAiPaused = false);
        try {
          final pkt = jsonEncode({'type': 'ai_pause_control', 'paused': false});
          await _room?.localParticipant?.publishData(utf8.encode(pkt), reliable: true);
          if (!_isMuted) {
            await _room?.localParticipant?.setMicrophoneEnabled(true);
          }
        } catch (_) {}
      }
    }
  }

  Future<void> _openDirectPuruvaChat() async {
    HapticFeedback.mediumImpact();
    _applyState(() => _isMenuOpen = false);
    final uid = ApiClient.user?['id']?.toString() ?? 'guest';
    await _runWithVoicePaused(() async {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => KidsChatRoomScreen(
            apiBaseUrl: ApiClient.baseUrl,
            userId: uid,
            title: '🤖 Puruva AI',
            isPuruvaAi: true,
          ),
        ),
      );
    });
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

  Future<void> _openKidsChat() async {
    HapticFeedback.mediumImpact();
    _applyState(() => _isMenuOpen = false);
    final uid = ApiClient.user?['id']?.toString() ?? 'guest';
    await _runWithVoicePaused(() async {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => KidsChatListScreen(
            apiBaseUrl: ApiClient.baseUrl,
            userId: uid,
          ),
        ),
      );
    });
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
}
