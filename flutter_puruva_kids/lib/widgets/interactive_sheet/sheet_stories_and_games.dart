part of '../dynamic_interactive_bottom_sheet.dart';

extension _SheetStoriesAndGamesExt on _DynamicInteractiveBottomSheetState {
  void _ensureStoryAutoPlay(List<Map<String, dynamic>> screens) {
    if (screens.length <= 1 || !_isStoryAutoPlaying) {
      _storyAutoPlayTimer?.cancel();
      return;
    }
    if (_storyAutoPlayTimer != null && _storyAutoPlayTimer!.isActive) return;
    _storyAutoPlayTimer = Timer.periodic(const Duration(seconds: 7), (t) {
      if (!mounted || !_isStoryAutoPlaying) {
        t.cancel();
        return;
      }
      if (_activeStoryScreenIndex < screens.length - 1) {
        _applyState(() {
          _activeStoryScreenIndex++;
          final nextTxt = screens[_activeStoryScreenIndex]['text']?.toString() ?? '';
          _storyWords = nextTxt.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
          _karaokeWordIndex = 0;
        });
        final nextTxt = screens[_activeStoryScreenIndex]['text']?.toString() ?? '';
        widget.onOptionSelected?.call('story_screen_$_activeStoryScreenIndex', nextTxt);
      } else {
        t.cancel();
      }
    });
  }

  Widget _buildAnimatedStoryFrame(String imgUrl, String motion, int sceneIdx) {
    final bool isZoomIn = motion == 'zoom_in';
    final bool isZoomOut = motion == 'zoom_out';
    final bool isSlideLeft = motion == 'slide_left';
    final bool isSlideRight = motion == 'slide_right';

    final double frameH = widget.isEmbedded ? 128.0 : 190.0;
    final resolvedUrl = _resolveSheetImgUrl(imgUrl);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 550),
      transitionBuilder: (child, anim) {
        if (isSlideLeft || isSlideRight) {
          final beginOffset = isSlideLeft ? const Offset(1.0, 0.0) : const Offset(-1.0, 0.0);
          return SlideTransition(
            position: Tween<Offset>(begin: beginOffset, end: Offset.zero).animate(
              CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
            ),
            child: child,
          );
        }
        return FadeTransition(opacity: anim, child: child);
      },
      child: SizedBox(
        key: ValueKey('story_frame_${sceneIdx}_$resolvedUrl'),
        height: frameH,
        width: double.infinity,
        child: TweenAnimationBuilder<double>(
          key: ValueKey('story_tween_${sceneIdx}_$motion'),
          tween: Tween<double>(
            begin: isZoomOut ? 1.14 : 1.0,
            end: isZoomIn ? 1.14 : 1.0,
          ),
          duration: const Duration(milliseconds: 4800),
          curve: Curves.easeInOut,
          builder: (ctx, scale, child) => Transform.scale(scale: scale, child: child),
          child: Image.network(
            resolvedUrl,
            height: frameH,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (ctx, err, stack) => Container(
              height: 170,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xff2e1065), Color(0xff4c1d95)]),
                borderRadius: BorderRadius.circular(20),
              ),
              alignment: Alignment.center,
              child: const Icon(Icons.auto_stories_rounded, color: Colors.amber, size: 48),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStoryView() {
    final media = widget.sheetData['media'] as Map<String, dynamic>?;
    final storyScene = widget.sheetData['story_scene'] as Map<String, dynamic>?;
    final story = (widget.sheetData['story'] as Map<String, dynamic>?) ?? storyScene;
    final rawScreens = (story?['screens'] as List?) ?? (storyScene?['screens'] as List?) ?? [];
    final screens = rawScreens.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    if (_activeStoryScreenIndex >= screens.length && screens.isNotEmpty) {
      _activeStoryScreenIndex = screens.length - 1;
    }
    _ensureStoryAutoPlay(screens);
    final activeScreen = screens.isNotEmpty ? screens[_activeStoryScreenIndex] : null;
    final activeMotion = activeScreen?['motion']?.toString() ?? storyScene?['motion']?.toString() ?? 'zoom_in';
    final isMoralScreen = activeScreen?['is_moral'] == true ||
        (screens.isNotEmpty && _activeStoryScreenIndex == screens.length - 1);

    final imgUrl = _resolveSheetImgUrl(activeScreen?['image_url']?.toString() ??
        media?['image_url']?.toString() ??
        storyScene?['image_url']?.toString() ??
        story?['image_url']?.toString() ??
        '');
    final caption = media?['caption']?.toString() ?? '';
    final moral = story?['moral']?.toString() ??
        (caption.startsWith('Seekh:') ? caption.replaceFirst('Seekh:', '').trim() : caption);

    final rawWords = (story?['highlighted_words'] as List?)?.cast<dynamic>() ?? [];
    final highlightedWords = rawWords.map((w) => w.toString().toLowerCase()).toSet();

    final storyTitle = activeScreen?['title']?.toString() ??
        story?['title']?.toString() ??
        storyScene?['scene_title']?.toString() ??
        widget.sheetData['title']?.toString() ??
        '📖 Moral Story';
    final storyText = activeScreen?['text']?.toString() ??
        storyScene?['text']?.toString() ??
        story?['text']?.toString() ??
        story?['speech']?.toString() ??
        widget.sheetData['speech_hint']?.toString() ??
        '';
    if (_storyWords.isEmpty && storyText.isNotEmpty) {
      _storyWords = storyText.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (screens.length > 1) ...[
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isMoralScreen ? const Color(0x33f59e0b) : const Color(0x336366f1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: isMoralScreen ? const Color(0xfff59e0b) : const Color(0xff818cf8)),
                ),
                child: Text(
                  isMoralScreen
                      ? '🌟 Moral of the Story (${_activeStoryScreenIndex + 1}/${screens.length})'
                      : '🎬 Scene ${_activeStoryScreenIndex + 1} / ${screens.length} • $activeMotion',
                  style: TextStyle(
                    color: isMoralScreen ? const Color(0xfffbbf24) : const Color(0xffc7d2fe),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: _isStoryAutoPlaying ? 'Pause Auto-Play' : 'Play Story',
                onPressed: () {
                  _applyState(() {
                    _isStoryAutoPlaying = !_isStoryAutoPlaying;
                    if (!_isStoryAutoPlaying) {
                      _storyAutoPlayTimer?.cancel();
                    } else {
                      _ensureStoryAutoPlay(screens);
                    }
                  });
                },
                icon: Icon(
                  _isStoryAutoPlaying ? Icons.pause_circle_outline_rounded : Icons.play_circle_outline_rounded,
                  color: Colors.amberAccent,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: _activeStoryScreenIndex > 0
                    ? () {
                        _applyState(() => _activeStoryScreenIndex--);
                        final nextTxt = screens[_activeStoryScreenIndex]['text']?.toString() ?? '';
                        widget.onOptionSelected?.call('story_screen_$_activeStoryScreenIndex', nextTxt);
                      }
                    : null,
                icon: const Icon(Icons.chevron_left_rounded, color: Colors.white),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: _activeStoryScreenIndex < screens.length - 1
                    ? () {
                        _applyState(() => _activeStoryScreenIndex++);
                        final nextTxt = screens[_activeStoryScreenIndex]['text']?.toString() ?? '';
                        widget.onOptionSelected?.call('story_screen_$_activeStoryScreenIndex', nextTxt);
                      }
                    : null,
                icon: const Icon(Icons.chevron_right_rounded, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        // Story Illustration Card with smooth Zoom / Slide / Fixed / GIF motion
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              if (imgUrl.isNotEmpty)
                _buildAnimatedStoryFrame(imgUrl, activeMotion, _activeStoryScreenIndex)
              else
                Container(
                  height: 150,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xff1e1b4b), Color(0xff4338ca)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.auto_stories_rounded, color: Color(0xfffbbf24), size: 44),
                      const SizedBox(height: 6),
                      Text(
                        storyTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              if (isMoralScreen && moral.isNotEmpty)
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xee09071a)],
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.star_rounded, color: Color(0xfff59e0b), size: 18),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Seekh: $moral',
                            style: const TextStyle(
                              color: Color(0xfffef08a),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Moral Banner (only after story ends / on moral screen)
        if (isMoralScreen && moral.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0x33f59e0b), Color(0x2210b981)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0x55f59e0b), width: 1.2),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('🌟', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'SEEKH / MORAL OF THE STORY',
                        style: TextStyle(
                          color: Color(0xfffbbf24),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        moral,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Live Karaoke Word-by-Word Narration Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xff181238), Color(0xff23154d)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0x448b5cf6), width: 1.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0x447c3aed),
                blurRadius: 16,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Karaoke Controls Bar
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Text('🎙️', style: TextStyle(fontSize: 16)),
                      const SizedBox(width: 8),
                      const Text(
                        'LIVE STORY READER',
                        style: TextStyle(
                          color: Color(0xff38bdf8),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xff10b981).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xff10b981), width: 0.8),
                        ),
                        child: const Text(
                          'KARAOKE',
                          style: TextStyle(
                            color: Color(0xff34d399),
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _toggleKaraoke,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            _isKaraokePlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: _restartKaraoke,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.replay_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Interactive Word Flow
              if (_storyWords.isNotEmpty)
                Wrap(
                  spacing: 6,
                  runSpacing: 8,
                  children: List.generate(_storyWords.length, (idx) {
                    final word = _storyWords[idx];
                    final cleanWord = word.replaceAll(RegExp(r'[^a-zA-Z\u0900-\u097F]'), '').toLowerCase();
                    final isCurrentWord = idx == _karaokeWordIndex;
                    final isPastWord = idx < _karaokeWordIndex;
                    final isSpecialVocab = highlightedWords.contains(cleanWord);

                    if (isCurrentWord) {
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xfff59e0b), Color(0xffd97706)],
                          ),
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0xfff59e0b),
                              blurRadius: 12,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          word,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.2,
                          ),
                        ),
                      );
                    } else if (isPastWord) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
                        child: Text(
                          word,
                          style: TextStyle(
                            color: isSpecialVocab ? const Color(0xff38bdf8) : Colors.white,
                            fontSize: 14,
                            fontWeight: isSpecialVocab ? FontWeight.w800 : FontWeight.w500,
                            decoration: isSpecialVocab ? TextDecoration.underline : TextDecoration.none,
                          ),
                        ),
                      );
                    } else {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
                        child: Text(
                          word,
                          style: TextStyle(
                            color: isSpecialVocab ? const Color(0xffa5b4fc) : Colors.white38,
                            fontSize: 14,
                            fontWeight: isSpecialVocab ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                      );
                    }
                  }),
                )
              else
                const Text(
                  'Kahani shuru ho rahi hai...',
                  style: TextStyle(color: Colors.white54, fontSize: 13),
                ),
            ],
          ),
        ),

        // Full Readable Story Scene Text Card
        if (storyText.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0x331e1b4b), Color(0x44312e81)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0x44818cf8)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.menu_book_rounded, color: Color(0xff38bdf8), size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        storyTitle.toUpperCase(),
                        style: const TextStyle(
                          color: Color(0xff38bdf8),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  storyText,
                  style: const TextStyle(
                    color: Color(0xfff8fafc),
                    fontSize: 14.5,
                    height: 1.55,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // 6b. Interactive Tic-Tac-Toe (Zero-Kaata / X & O)
  Widget _buildTicTacToeView() {
    final gameData = widget.sheetData['game_data'] as Map<String, dynamic>?;
    final board = (gameData?['board'] as List?)?.cast<dynamic>() ?? List.filled(9, '');
    final status = gameData?['status']?.toString() ?? 'playing';
    final commentary = gameData?['commentary']?.toString() ?? 'Apni chaal chalo!';
    final playerScore = gameData?['player_score']?.toString() ?? '0';
    final aiScore = gameData?['ai_score']?.toString() ?? '0';

    Color statusColor = const Color(0xff38bdf8);
    String statusTitle = 'Tumhari Baari • Tap any box!';
    if (status == 'player_won') {
      statusColor = const Color(0xff10b981);
      statusTitle = '🎉 Balle Balle! Tum Jeet Gaye!';
    } else if (status == 'ai_won') {
      statusColor = const Color(0xfff97316);
      statusTitle = '🤖 AI Jeet Gaya! Ek aur round khelo!';
    } else if (status == 'draw') {
      statusColor = const Color(0xffa855f7);
      statusTitle = '🤝 Zabardast! Match Draw!';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Scoreboard & Status Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xff1f1b42),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: statusColor.withOpacity(0.4)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    statusTitle,
                    style: TextStyle(color: statusColor, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              Row(
                children: [
                  Text(
                    '🧒 $playerScore : 🤖 $aiScore',
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3x3 Interactive Grid
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xff120e2e),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0x337c3aed), width: 1.5),
          ),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
            ),
            itemCount: 9,
            itemBuilder: (ctx, index) {
              final cell = board.length > index ? board[index]?.toString() ?? '' : '';
              final isX = cell == 'X';
              final isO = cell == 'O';

              return GestureDetector(
                onTap: () {
                  if (cell.isEmpty && status == 'playing') {
                    _handleOptionTap(index.toString(), 'cell_$index');
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: cell.isEmpty
                        ? const Color(0xff1e1842)
                        : (isX ? const Color(0x280284c7) : const Color(0x28f97316)),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isX
                          ? const Color(0xff38bdf8)
                          : (isO ? const Color(0xfffb923c) : const Color(0x268b5cf6)),
                      width: cell.isNotEmpty ? 2.2 : 1.0,
                    ),
                    boxShadow: cell.isNotEmpty
                        ? [
                            BoxShadow(
                              color: isX ? const Color(0x4438bdf8) : const Color(0x44fb923c),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            )
                          ]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    isX ? '❌' : (isO ? '⭕' : ''),
                    style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        // Live Voice Commentary Bubble
        if (commentary.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0x336366f1), Color(0x228b5cf6)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0x448b5cf6)),
            ),
            child: Row(
              children: [
                const Text('💬', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    commentary,
                    style: const TextStyle(
                      color: Color(0xffe0e7ff),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),

        // Reset / Play Again Button
        if (status != 'playing')
          Center(
            child: TextButton.icon(
              onPressed: () => _handleOptionTap('reset', 'Restart Game'),
              icon: const Icon(Icons.refresh_rounded, color: Color(0xff38bdf8)),
              label: const Text(
                'Play Another Round 🔄',
                style: TextStyle(color: Color(0xff38bdf8), fontWeight: FontWeight.bold),
              ),
            ),
          ),
      ],
    );
  }

  // 6c. Interactive Memory Match Game (Card Pair Flip)
  Widget _buildMemoryMatchView() {
    final gameData = widget.sheetData['game_data'] as Map<String, dynamic>?;
    final cards = (gameData?['cards'] as List?)?.cast<dynamic>() ?? [];
    final matchedPairs = gameData?['matched_pairs']?.toString() ?? '0';
    final totalPairs = gameData?['total_pairs']?.toString() ?? '3';
    final commentary = gameData?['commentary']?.toString() ?? '';
    final status = gameData?['status']?.toString() ?? 'playing';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Match progress bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xff1e173e),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Matched: $matchedPairs / $totalPairs Pairs',
                style: const TextStyle(color: Color(0xff34d399), fontSize: 13, fontWeight: FontWeight.bold),
              ),
              Text(
                status == 'won' ? '🏆 Champion!' : '🔍 Find the pairs',
                style: const TextStyle(color: Color(0xfffbbf24), fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Cards Grid (2x3)
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.9,
          ),
          itemCount: cards.length,
          itemBuilder: (ctx, index) {
            final card = cards[index] as Map<String, dynamic>;
            final symbol = card['symbol']?.toString() ?? '❓';
            final isFlipped = card['is_flipped'] == true;
            final isMatched = card['is_matched'] == true;

            return GestureDetector(
              onTap: () {
                if (!isMatched && !isFlipped && status == 'playing') {
                  _handleOptionTap(index.toString(), 'card_$index');
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                decoration: BoxDecoration(
                  gradient: isMatched
                      ? const LinearGradient(colors: [Color(0xff065f46), Color(0xff047857)])
                      : (isFlipped
                          ? const LinearGradient(colors: [Color(0xff1e3a8a), Color(0xff1d4ed8)])
                          : const LinearGradient(colors: [Color(0xff312e81), Color(0xff4338ca)])),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isMatched
                        ? const Color(0xff10b981)
                        : (isFlipped ? const Color(0xff60a5fa) : const Color(0xff6366f1)),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isMatched ? const Color(0x5510b981) : const Color(0x336366f1),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  isFlipped || isMatched ? symbol : '⭐',
                  style: TextStyle(fontSize: isFlipped || isMatched ? 36 : 28),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),

        // Commentary bubble
        if (commentary.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0x228b5cf6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0x448b5cf6)),
            ),
            child: Row(
              children: [
                const Text('🦁', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    commentary,
                    style: const TextStyle(color: Color(0xffe2e8f0), fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // 6c-1. Interactive Topic Preference Choice View (Continue vs Switch Topic)
  Widget _buildTopicPreferenceView() {
    final currTopic = (widget.sheetData['current_topic'] as Map<String, dynamic>?) ?? {};
    final nextTopic = (widget.sheetData['suggested_topic'] as Map<String, dynamic>?) ?? {};
    final currTitle = currTopic['title']?.toString() ?? 'Current Activity';
    final currIcon = currTopic['icon']?.toString() ?? '🌟';
    final nextTitle = nextTopic['title']?.toString() ?? 'New Adventure';
    final nextIcon = nextTopic['icon']?.toString() ?? '🚀';
    final topics = (widget.sheetData['topics'] as List?)?.cast<dynamic>() ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Question Banner
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xff3b0764), Color(0xff1e1b4b)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xffa855f7), width: 1.5),
            boxShadow: const [
              BoxShadow(color: Color(0x55a855f7), blurRadius: 16, offset: Offset(0, 4)),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: const BoxDecoration(
                  color: Color(0x33ec4899),
                  shape: BoxShape.circle,
                ),
                child: const Text('✨', style: TextStyle(fontSize: 26)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Aage kya seekhna hai?',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Bolkar batao ya button dabao! 10s me auto-switch hoga.',
                      style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2 Primary Choice Action Cards
        Row(
          children: [
            // Option 1: Continue Current
            Expanded(
              child: GestureDetector(
                onTap: () {
                  _triggerSfx('game_pop');
                  _handleOptionTap('continue_topic', 'Continue $currTitle');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xff065f46), Color(0xff059669)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xff34d399), width: 2),
                    boxShadow: const [
                      BoxShadow(color: Color(0x44059669), blurRadius: 10, offset: Offset(0, 3)),
                    ],
                  ),
                  child: Column(
                    children: [
                      Text(currIcon, style: const TextStyle(fontSize: 32)),
                      const SizedBox(height: 8),
                      const Text(
                        'Isi Ko Continue',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        currTitle,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xffa7f3d0), fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Option 2: Switch to Next Topic
            Expanded(
              child: GestureDetector(
                onTap: () {
                  _triggerSfx('celebration_fanfare');
                  _handleOptionTap('change_topic', 'Change to $nextTitle');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xff7c3aed), Color(0xffdb2777)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xfff472b6), width: 2),
                    boxShadow: const [
                      BoxShadow(color: Color(0x55db2777), blurRadius: 10, offset: Offset(0, 3)),
                    ],
                  ),
                  child: Column(
                    children: [
                      Text(nextIcon, style: const TextStyle(fontSize: 32)),
                      const SizedBox(height: 8),
                      const Text(
                        'Naya Topic',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        nextTitle,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xfffbcfe8), fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Quick Topic Jump Section
        if (topics.isNotEmpty) ...[
          const Text(
            'Ya direct koi bhi topic chuno:',
            style: TextStyle(color: Color(0xffa78bfa), fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: topics.map((t) {
                final tMap = t as Map<String, dynamic>;
                final tid = tMap['id']?.toString() ?? '';
                final tTitle = tMap['title']?.toString() ?? '';
                final tIcon = tMap['icon']?.toString() ?? '🌟';

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    avatar: Text(tIcon, style: const TextStyle(fontSize: 14)),
                    label: Text(
                      tTitle,
                      style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                    backgroundColor: const Color(0xff1e173e),
                    side: const BorderSide(color: Color(0x448b5cf6)),
                    onPressed: () {
                      _triggerSfx('game_pop');
                      _handleOptionTap('topic_$tid', tTitle);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ],
    );
  }

  // 6c-2. Interactive Jigsaw Photo Puzzle View (2x2 / 3x2 Drag & Tap-to-Swap)
}
