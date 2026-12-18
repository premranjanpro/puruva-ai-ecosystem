part of '../kids_interactive_dashboard_screen.dart';

extension _DashboardPanelsAndControlsExt on _KidsInteractiveDashboardScreenState {
  // ==========================================
  // LEFT PANEL (43%): Character, Star Jar, Timer
  // ==========================================
  Widget _buildLeftPanel() {
    final themeColor = _activeCharacter != null && _activeCharacter!['theme_color'] != null
        ? Color(int.parse(_activeCharacter!['theme_color'].toString().replaceAll('#', '0xff')))
        : const Color(0xffec4899);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxHeight < 340;
        // Balanced size so Puruva + speech text + centered Mic pill fit above 45% fold without clipping
        final avatarSize = isCompact ? 148.0 : 162.0;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xff0e0b24),
                Color(0xff070614),
              ],
            ),
          ),
          child: Stack(
            children: [
              SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Top Bar on AI Panel: Top-Left Menu (☰) + Star Jar + Call Timer & Status
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Normal Top-Left Hamburger Menu Button (opens standard left Drawer)
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                _scaffoldKey.currentState?.openDrawer();
                              },
                              child: Container(
                                padding: const EdgeInsets.all(7),
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.10),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.white.withOpacity(0.16)),
                                ),
                                child: const Icon(Icons.menu_rounded, color: Colors.white, size: 19),
                              ),
                            ),
                            AnimatedBuilder(
                              animation: _celebrationController,
                              builder: (context, _) => StarJarWidget(starCount: _celebrationController.totalStars),
                            ),
                          ],
                        ),
                        // Call Timer, Connection status & Always-Visible End Call Button
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                              decoration: BoxDecoration(
                                color: _isAiPaused ? const Color(0x33f59e0b) : Colors.white.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: _isAiPaused ? const Color(0xfff59e0b) : Colors.white.withOpacity(0.12)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: _isAiPaused ? Colors.amber : (_isConnected ? const Color(0xff10b981) : Colors.amber),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  ValueListenableBuilder<int>(
                                    valueListenable: _callDurationNotifier,
                                    builder: (_, secs, __) => Text(
                                      _isAiPaused ? 'PAUSED' : _formatDuration(secs),
                                      style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_isConnected) ...[
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () => _disconnectCall(showSummary: true),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xffef4444).withOpacity(0.88),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.call_end_rounded, color: Colors.white, size: 14),
                                      SizedBox(width: 3),
                                      Text(
                                        'End',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 2),

                    // Center AI Animated Character (only when connected) OR Start Talking Button (when disconnected)
                    RepaintBoundary(
                      child: _isConnected
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                // Left Sound Bar (Dynamic Audio Waveform)
                                DynamicVoiceWaveform(
                                  audioLevel: _currentAudioLevel,
                                  isSpeaking: _isAiSpeaking || _isUserSpeaking,
                                  primaryColor: _isAiSpeaking ? themeColor : const Color(0xff10b981),
                                  height: 52,
                                  barCount: 3,
                                ),
                                const SizedBox(width: 6),

                                // Center Interactive AI Animated Character:
                                // Single tap = show Pause/Mute/Disconnect/Speaker for 5s
                                // Double tap = toggle Pause / Resume immediately!
                                GestureDetector(
                                  onTap: _showControlsTemporarily,
                                  onDoubleTap: _toggleAiPause,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Opacity(
                                        opacity: _isAiPaused ? 0.65 : 1.0,
                                        child: RiveAnimatedBuddy(
                                          isAiSpeaking: _isAiPaused ? false : _isAiSpeaking,
                                          audioLevel: _isAiPaused ? 0.0 : _currentAudioLevel,
                                          character: _activeCharacter,
                                          themeColor: themeColor,
                                          size: avatarSize,
                                          emotion: _isAiPaused ? 'neutral' : _characterEmotion,
                                          riveAsset: _currentRiveCharacter,
                                        ),
                                      ),
                                      if (_isAiPaused)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: const Color(0xd9110e24),
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(color: Colors.amberAccent),
                                          ),
                                          child: const Text(
                                            '⏸️ PAUSED',
                                            style: TextStyle(color: Colors.amberAccent, fontSize: 11, fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),

                                const SizedBox(width: 6),

                                // Right Sound Bar (Dynamic Audio Waveform)
                                DynamicVoiceWaveform(
                                  audioLevel: _currentAudioLevel,
                                  isSpeaking: _isAiSpeaking || _isUserSpeaking,
                                  primaryColor: _isAiSpeaking ? themeColor : const Color(0xff10b981),
                                  height: 52,
                                  barCount: 3,
                                ),
                              ],
                            )
                          : SizedBox(
                              height: avatarSize,
                              child: Center(
                                child: GestureDetector(
                                  onTap: _connectToLiveKit,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [Color(0xff10b981), Color(0xff059669)],
                                      ),
                                      borderRadius: BorderRadius.circular(28),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xff10b981).withOpacity(0.45),
                                          blurRadius: 18,
                                          spreadRadius: 2,
                                        ),
                                      ],
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.play_arrow_rounded, color: Colors.white, size: 32),
                                        SizedBox(width: 8),
                                        Text(
                                          'Start Puruva AI',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ),

                    // Speech text on TOP, controls on tap (5s auto-hide), and speaking/listening icon CENTERED below
                    _buildCompactRelativeTranscript(themeColor),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCompactRelativeTranscript(Color themeColor) {
    final bool isUserSpeaking = !_isAiSpeaking &&
        (_isUserSpeaking || _activeSpeakerRole == 'user');
    final String displayText;
    if (_isAiPaused) {
      displayText = "⏸️ Paused • Double-tap character or say 'Continue'";
    } else if (_isAiSpeaking) {
      displayText = _liveSubtitle.isNotEmpty
          ? _formatSingleLineText(_liveSubtitle)
          : (_karaokeWords.isNotEmpty ? _karaokeWords.join(' ') : 'Puruva bol rahi hai...');
    } else if (_lastKidTranscription.isNotEmpty) {
      displayText = '“${_formatSingleLineText(_lastKidTranscription)}”';
    } else if (_liveSubtitle.isNotEmpty) {
      displayText = _formatSingleLineText(_liveSubtitle);
    } else if (_isConnecting) {
      displayText = 'Connecting...';
    } else if (isUserSpeaking) {
      displayText = 'Sun rahi hoon...';
    } else {
      displayText = 'Tap character for controls • Double-tap to pause';
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4, left: 10, right: 10, bottom: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. Speech Text ON TOP OR 5-sec Auto-Hide Control Pill Bar (Pause, Mute, Disconnect, Speaker)
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: _showCharacterControls
                ? Container(
                    key: const ValueKey('char_ctrl_bar'),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xf0181436),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildOverlayActionChip(
                          icon: _isAiPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                          label: _isAiPaused ? 'Resume' : 'Pause',
                          color: Colors.amber,
                          onTap: () {
                            _toggleAiPause();
                            _showControlsTemporarily();
                          },
                        ),
                        const SizedBox(width: 6),
                        _buildOverlayActionChip(
                          icon: _isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                          label: _isMuted ? 'Unmute' : 'Mute',
                          color: _isMuted ? Colors.amber : const Color(0xff38bdf8),
                          onTap: () {
                            _toggleMute();
                            _showControlsTemporarily();
                          },
                        ),
                        const SizedBox(width: 6),
                        _buildOverlayActionChip(
                          icon: _isSpeakerOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                          label: 'Speaker',
                          color: _isSpeakerOn ? const Color(0xff10b981) : Colors.grey,
                          onTap: () {
                            _toggleSpeaker();
                            _showControlsTemporarily();
                          },
                        ),
                        const SizedBox(width: 6),
                        _buildOverlayActionChip(
                          icon: Icons.call_end_rounded,
                          label: 'End',
                          color: const Color(0xffef4444),
                          onTap: () {
                            _applyState(() => _showCharacterControls = false);
                            if (_isConnected) {
                              _disconnectCall(showSummary: true);
                            } else {
                              _connectToLiveKit();
                            }
                          },
                        ),
                      ],
                    ),
                  )
                : Padding(
                    key: const ValueKey('speech_text_top'),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    child: Text(
                      displayText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _isAiPaused
                            ? Colors.amberAccent
                            : (_isAiSpeaking ? Colors.white : (isUserSpeaking ? const Color(0xff6ee7b7) : Colors.white70)),
                        fontSize: 12,
                        fontWeight: (_isAiSpeaking || isUserSpeaking) ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
          ),

          const SizedBox(height: 4),

          // 2. Speaking / Listening Mic Icon CENTERED BELOW
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: (_isAiPaused
                        ? Colors.amber
                        : (_isAiSpeaking ? themeColor : (isUserSpeaking ? const Color(0xff10b981) : const Color(0xff06b6d4))))
                    .withOpacity(0.18),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: (_isAiPaused
                          ? Colors.amber
                          : (_isAiSpeaking ? themeColor : (isUserSpeaking ? const Color(0xff10b981) : const Color(0xff06b6d4))))
                      .withOpacity(0.5),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_isAiPaused)
                    const Icon(Icons.pause_rounded, size: 15, color: Colors.amberAccent)
                  else if (_isAiSpeaking)
                    Icon(Icons.graphic_eq_rounded, size: 15, color: themeColor)
                  else
                    AnimatedBuilder(
                      animation: _listeningRippleController,
                      builder: (context, _) {
                        final scale = 0.92 + (_listeningRippleController.value * 0.18);
                        return Transform.scale(
                          scale: scale,
                          child: Icon(
                            isUserSpeaking ? Icons.record_voice_over_rounded : Icons.mic_rounded,
                            size: 15,
                            color: isUserSpeaking ? const Color(0xff10b981) : const Color(0xff06b6d4),
                          ),
                        );
                      },
                    ),
                  const SizedBox(width: 5),
                  Text(
                    _isAiPaused ? 'Paused' : (_isAiSpeaking ? 'Speaking' : (isUserSpeaking ? 'Listening' : 'Mic On')),
                    style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverlayActionChip({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withOpacity(0.24),
              shape: BoxShape.circle,
              border: Border.all(color: color.withOpacity(0.85), width: 1.5),
              boxShadow: [
                BoxShadow(color: color.withOpacity(0.28), blurRadius: 8),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 19),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 9.5, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // RIGHT / BOTTOM PANEL (55%): Full Question, Story, or Clean Kids Home
  // ==========================================
  Widget _buildRightPanel() {
    final bool hasOverlay = _isMenuOpen || _activeInteractiveSheetData != null || _activeQuizQuestionData != null;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xff090718),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              child: Align(
                alignment: Alignment.topCenter,
                child: _buildRightPanelContent(),
              ),
            ),
          ),
          if (hasOverlay)
            Positioned(
              top: -36,
              left: 12,
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  _applyState(() {
                    _isMenuOpen = false;
                    _activeInteractiveSheetData = null;
                    _activeQuizQuestionData = null;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xff1e1842),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 13),
                      SizedBox(width: 5),
                      Text('Back', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Color _getHeaderBadgeColor() {
    if (_isMenuOpen) return const Color(0xffa855f7);
    if (_activeQuizQuestionData != null) return const Color(0xfff97316);
    if (_activeInteractiveSheetData != null) return const Color(0xff06b6d4);
    if (_isAiSpeaking) return const Color(0xffec4899);
    if (_selectedCategory == 'AI Mode') return const Color(0xff3b82f6);
    return const Color(0xff10b981);
  }

  String _getHeaderBadgeEmoji() {
    if (_isMenuOpen) return '🧭';
    if (_activeQuizQuestionData != null) return '🎯';
    if (_activeInteractiveSheetData != null) return '✨';
    if (_isAiSpeaking) return '🎶';
    if (_selectedCategory == 'AI Mode') return '🤖';
    return '👂';
  }

  String _getHeaderBadgeTitle() {
    if (_isMenuOpen) return 'Puruva Menu';
    if (_activeQuizQuestionData != null) return 'Live Quiz Arena';
    if (_activeInteractiveSheetData != null) return 'Interactive Activity';
    if (_isAiSpeaking) return 'Puruva AI Speaking';
    if (_selectedCategory == 'AI Mode') return 'AI Mode • Ask Anything';
    return 'Listening to You';
  }

  Widget _buildRightPanelContent() {
    // 1. Menu view if user opened the menu
    if (_isMenuOpen) {
      return _buildMenuWorkspace();
    }

    // 2. Active Quiz Question if sent by AI (Full 55% height fit)
    if (_activeQuizQuestionData != null) {
      return Padding(
        key: const ValueKey('quiz_view'),
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
        child: SingleChildScrollView(
          child: KidsQuizBottomSheet(
            isEmbedded: true,
            questionData: _activeQuizQuestionData!,
            resultStream: _quizResultController.stream,
            onDismissed: () {
              _applyState(() {
                _activeQuizQuestionData = null;
                _selectedCategory = 'AI Mode';
                _currentActivityId = 'ai_mode';
              });
            },
            onOptionSelected: (optIdx, optText) {
              try {
                final payload = jsonEncode({
                  'type': 'quiz_answer',
                  'option_index': optIdx,
                  'option_text': optText,
                });
                _room?.localParticipant?.publishData(utf8.encode(payload), reliable: true);
              } catch (_) {}

              // Instant local feedback & celebration for young learners
              final curr = _activeQuizQuestionData;
              if (curr != null) {
                final correctIdx = curr['correct_index'] as int? ?? 0;
                final isRight = optIdx == correctIdx;
                final earned = isRight ? (curr['stars'] as int? ?? 2) : 1;

                // Persist locally-triggered quiz answers (when offline or local menu quiz)
                if (_room == null || curr['id'] != null) {
                  _persistDashboardTimelineEvent(
                    sender: 'kid',
                    msgType: 'quiz_answer',
                    content: 'Quiz Answer: $optText',
                    starsDelta: isRight ? earned : 0,
                    agentTask: 'dashboard_quiz_answer',
                    toolName: 'kids_quiz_bottom_sheet',
                    payload: {
                      'item_id': curr['id']?.toString() ?? '',
                      'question': curr['question']?.toString() ?? '',
                      'selected_option_text': optText,
                      'is_correct': isRight,
                      'stars_earned': isRight ? earned : 0,
                    },
                  );
                }
                
                Future.delayed(const Duration(milliseconds: 250), () {
                  if (!mounted) return;
                  _quizResultController.add({
                    'type': 'quiz_result',
                    'is_correct': isRight,
                    'correct_index': correctIdx,
                    'stars': earned,
                    'explanation': curr['explanation'] ?? (isRight ? 'Shabash! Bilkul sahi! 🌟' : 'Accha prayas! Agli baar pakka sahi hoga! 💪'),
                  });
                  if (isRight) {
                    _celebrationController.triggerReward(
                      starsEarned: earned,
                      newTotal: _celebrationController.totalStars + earned,
                    );
                    _applyState(() => _characterEmotion = 'celebrating');
                  }

                  // Non-stop learning: auto-advance to next question so app never dead-ends!
                  Future.delayed(const Duration(milliseconds: 2200), () {
                    if (!mounted) return;
                    _advanceToNextQuestion();
                  });
                });
              }
            },
          ),
        ),
      );
    }

    // 3. Active Interactive Sheet if sent by AI (Full 55% height fit)
    if (_activeInteractiveSheetData != null) {
      final sheetKeyStr = '${_activeInteractiveSheetData!['sheet_id']}_${_activeInteractiveSheetData!['image_url']}_${_activeInteractiveSheetData!['question']}_${_activeInteractiveSheetData!['title']}';
      return Padding(
        key: ValueKey('sheet_view_$sheetKeyStr'),
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
        child: SingleChildScrollView(
          child: DynamicInteractiveBottomSheet(
            key: ValueKey(sheetKeyStr),
            isEmbedded: true,
            sheetData: _activeInteractiveSheetData!,
            updateStream: _interactiveSheetUpdateController.stream,
            onDismissed: () {
              _applyState(() {
                _activeInteractiveSheetData = null;
                _selectedCategory = 'AI Mode';
                _currentActivityId = 'ai_mode';
              });
            },
            onOptionSelected: (optId, optText) {
              try {
                final payload = jsonEncode({
                  'type': 'interactive_ui_response',
                  'sheet_id': _activeInteractiveSheetData!['sheet_id'],
                  'component': _activeInteractiveSheetData!['component'],
                  'selected_option_id': optId,
                  'selected_option_text': optText,
                });
                _room?.localParticipant?.publishData(utf8.encode(payload), reliable: true);
              } catch (_) {}

              if (_room == null && optId != 'sheet_timeout') {
                _persistDashboardTimelineEvent(
                  sender: 'kid',
                  msgType: 'quiz_answer',
                  content: 'Selected: ${optText.isNotEmpty ? optText : optId}',
                  agentTask: 'dashboard_sheet_tap',
                  toolName: _activeInteractiveSheetData?['component']?.toString() ?? 'bottom_sheet',
                  payload: {
                    'sheet_id': _activeInteractiveSheetData?['sheet_id'],
                    'component': _activeInteractiveSheetData?['component'],
                    'selected_option_id': optId,
                    'selected_option_text': optText,
                  },
                );
              }

              if (optId == 'hread_listen' || optId == 'eread_listen') {
                final d = _activeInteractiveSheetData?['dialogue'] as String? ?? optText;
                _speakText(d);
                return;
              }

              if (optId == 'eread_next' || optId == 'hread_next') {
                _celebrationController.triggerReward(
                  starsEarned: 2,
                  newTotal: _celebrationController.totalStars + 2,
                );
                _applyState(() => _characterEmotion = 'celebrating');
                Future.delayed(const Duration(milliseconds: 800), () {
                  if (!mounted) return;
                  _advanceToNextQuestion();
                });
                return;
              }
            },
          ),
        ),
      );
    }

    // 4. Default: User Listening & Inline Karaoke View (Never kicks out of active activity!)
    return _buildUserListeningView();
  }

  // ==========================================
  // ==========================================
  // STATE 1 & 2: User Listening & Inline Karaoke View
  // ==========================================
  Widget _buildNormalKidsDrawer() {
    final childName = KidsProfileService.instance.name.isNotEmpty
        ? KidsProfileService.instance.name
        : (ApiClient.user?['name']?.toString() ?? 'Puruva Explorer');
    final ageLabel = KidsProfileService.instance.hasAge ? ' • Age ${KidsProfileService.instance.age}' : '';
    final subActivities = [
      {'id': 'topic_story', 'emoji': '📚', 'title': '10-Scene Moral Stories'},
      {'id': 'topic_abcd', 'emoji': '🔤', 'title': 'English Phonics (A–Z)'},
      {'id': 'topic_hindi', 'emoji': '📖', 'title': 'Hindi Varnamala (अ–ज्ञ)'},
      {'id': 'topic_maths', 'emoji': '🔢', 'title': 'Maths Magic & Counting'},
      {'id': 'topic_animals', 'emoji': '🦁', 'title': 'Animals, Birds & Water World'},
      {'id': 'topic_places', 'emoji': '🏛️', 'title': 'India Favourite Places'},
      {'id': 'topic_games', 'emoji': '🎮', 'title': 'Brain Games & Puzzles'},
      {'id': 'topic_painting', 'emoji': '🎨', 'title': 'Painting & Drawing Canvas'},
      {'id': 'topic_music', 'emoji': '🎹', 'title': 'Rainbow Magic Piano'},
      {'id': 'topic_rhymes', 'emoji': '🎶', 'title': 'Sweet Kids Rhymes'},
      {'id': 'topic_habits', 'emoji': '⭐', 'title': 'Good Habits & Manners'},
      {'id': 'topic_videos', 'emoji': '🎬', 'title': 'Animated Story Theatre'},
    ];

    return Drawer(
      backgroundColor: const Color(0xff0e0b20),
      width: 286,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xff311b69), Color(0xff181236)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border(bottom: BorderSide(color: Colors.white12)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(colors: [Color(0xff8b5cf6), Color(0xffec4899)]),
                      border: Border.all(color: Colors.white30, width: 2),
                    ),
                    child: const Center(child: Text('🌟', style: TextStyle(fontSize: 22))),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          childName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '⭐ ${_celebrationController.totalStars} Stars$ageLabel',
                          style: const TextStyle(color: Color(0xfffbbf24), fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  ListTile(
                    leading: const Text('🌴', style: TextStyle(fontSize: 20)),
                    title: const Text('Puruva Adventure World (3D)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
                    subtitle: const Text('Jungle, Zoo, Space & More', style: TextStyle(color: Color(0xff86efac), fontSize: 11)),
                    trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white38),
                    onTap: () {
                      Navigator.pop(context);
                      _openAdventureMap();
                    },
                  ),
                  ListTile(
                    leading: const Text('🎁', style: TextStyle(fontSize: 20)),
                    title: const Text("Today's Mystery Box", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
                    subtitle: const Text('Unlock bonus surprise rewards', style: TextStyle(color: Colors.white54, fontSize: 11)),
                    onTap: () {
                      Navigator.pop(context);
                      _openMysteryBox();
                    },
                  ),
                  ListTile(
                    leading: const Text('💬', style: TextStyle(fontSize: 20)),
                    title: const Text('Puruva Kids Chat', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
                    subtitle: const Text('Chat with Puruva AI & Friends', style: TextStyle(color: Colors.cyanAccent, fontSize: 11)),
                    onTap: () {
                      Navigator.pop(context);
                      _openKidsChat();
                    },
                  ),
                  ListTile(
                    leading: const Text('👥', style: TextStyle(fontSize: 20)),
                    title: const Text('Friends & Online Play', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
                    subtitle: const Text('Audio/Video call & 2-player games', style: TextStyle(color: Colors.white54, fontSize: 11)),
                    onTap: () {
                      Navigator.pop(context);
                      _openSocialLobby();
                    },
                  ),
                  const Divider(color: Colors.white12),
                  Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      initiallyExpanded: true,
                      leading: const Text('🎯', style: TextStyle(fontSize: 20)),
                      title: const Text('Learning Activities', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5)),
                      subtitle: const Text('Opens right below Puruva (55%)', style: TextStyle(color: Color(0xffc084fc), fontSize: 10.5)),
                      iconColor: Colors.white70,
                      collapsedIconColor: Colors.white54,
                      children: subActivities.map((act) {
                        return ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.only(left: 26, right: 16),
                          leading: Text(act['emoji']!, style: const TextStyle(fontSize: 16)),
                          title: Text(act['title']!, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
                          trailing: const Icon(Icons.play_arrow_rounded, color: Color(0xffa78bfa), size: 18),
                          onTap: () {
                            Navigator.pop(context);
                            _applyState(() => _isMenuOpen = false);
                            _startRandomActivity(act['id']!, act['title']!);
                          },
                        );
                      }).toList(),
                    ),
                  ),
                  const Divider(color: Colors.white12),
                  ListTile(
                    leading: const Icon(Icons.bar_chart_rounded, color: Color(0xfff59e0b)),
                    title: const Text('Learning Reports', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                    onTap: () {
                      Navigator.pop(context);
                      _applyState(() {
                        _selectedMenuTab = 3;
                        _isMenuOpen = true;
                        _activeInteractiveSheetData = null;
                        _activeQuizQuestionData = null;
                      });
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.tune_rounded, color: Color(0xff38bdf8)),
                    title: const Text('Voice & App Settings', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                    onTap: () {
                      Navigator.pop(context);
                      _applyState(() {
                        _selectedMenuTab = 1;
                        _isMenuOpen = true;
                        _activeInteractiveSheetData = null;
                        _activeQuizQuestionData = null;
                      });
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.lock_person_rounded, color: Color(0xffa78bfa)),
                    title: const Text('Child Profile & Parent Lock', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                    onTap: () {
                      Navigator.pop(context);
                      _promptParentMathUnlock(context);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserListeningView() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isVeryCompact = constraints.maxHeight < 310;

        return Container(
          key: const ValueKey('listening_view'),
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: isVeryCompact ? 8 : 10,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Inviting Kids Home Quick Cards when App Loads
              Row(
                children: [
                  Expanded(
                    child: _buildHomeQuickCard(
                      emoji: '🌴',
                      label: '3D World',
                      colors: const [Color(0xff065f46), Color(0xff0f766e)],
                      borderColor: const Color(0xff34d399),
                      onTap: _openAdventureMap,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildHomeQuickCard(
                      emoji: '🎁',
                      label: 'Mystery Box',
                      colors: const [Color(0xff78350f), Color(0xffb45309)],
                      borderColor: const Color(0xfffbbf24),
                      onTap: _openMysteryBox,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildHomeQuickCard(
                      emoji: '💬',
                      label: 'Puruva Chat',
                      colors: const [Color(0xff0c4a6e), Color(0xff0284c7)],
                      borderColor: const Color(0xff38bdf8),
                      onTap: _openKidsChat,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildHomeQuickCard(
                      emoji: '📖',
                      label: 'Stories',
                      colors: const [Color(0xff3b0764), Color(0xff6d28d9)],
                      borderColor: const Color(0xffc084fc),
                      onTap: () => _startRandomActivity('topic_story', 'Moral Stories'),
                    ),
                  ),
                ],
              ),
              SizedBox(height: isVeryCompact ? 8.0 : 12.0),

              // Clean Section Bar + Well-Proportioned "Naye Sawaal" Button
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xff14112c),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '✨ Aaj Kya Seekhein?',
                      style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800),
                    ),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          _refreshRandomPromptStarters();
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xff7c3aed), Color(0xff6366f1)]),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.refresh_rounded, size: 13, color: Colors.white),
                              SizedBox(width: 4),
                              Text(
                                'Naye Sawaal',
                                style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: isVeryCompact ? 6.0 : 8.0),

              Expanded(
                child: ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  itemCount: _randomPromptStarters.length,
                  itemBuilder: (context, index) {
                    final prompt = _randomPromptStarters[index];
                    return _buildPromptChip(prompt);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHomeQuickCard({
    required String emoji,
    required String label,
    required List<Color> colors,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor.withOpacity(0.65), width: 1.2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPromptChip(Map<String, dynamic> prompt) {
    final emoji = prompt['emoji'] as String? ?? '💡';
    final title = prompt['title'] as String? ?? '';
    final gradient = (prompt['gradient'] as List<Color>?) ?? [const Color(0xff8b5cf6), const Color(0xffec4899)];

    return GestureDetector(
      onTap: () => _onPromptStartersTapped(prompt),
      child: Container(
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xff141226),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: gradient.first.withOpacity(0.35)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: gradient),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(emoji, style: const TextStyle(fontSize: 16)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 13),
          ],
        ),
      ),
    );
  }

  Widget _buildSyncedNotificationPill(Map<String, dynamic> notif) {
    final emoji = (notif['emoji'] ?? '🔔').toString();
    final title = (notif['title'] ?? '').toString();
    final body = (notif['body'] ?? '').toString();
    final actionType = (notif['action_type'] ?? 'open_dashboard').toString();
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        if (actionType == 'open_mystery_box') {
          _openMysteryBox();
        } else if (actionType == 'open_adventure') {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => AdventureMapScreen(callId: _currentCallId)),
          );
        } else {
          _speakText('$title. $body');
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0x22fbbf24),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0x55fbbf24)),
        ),
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 14)),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                '$title — $body',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xfffde68a), fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xfffbbf24), size: 16),
          ],
        ),
      ),
    );
  }

}
