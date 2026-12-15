part of '../dynamic_interactive_bottom_sheet.dart';

extension _SheetMediaAndCardsExt on _DynamicInteractiveBottomSheetState {
  // 0. Interactive Video Player View (Cartoons, Rhymes, Animated Stories, Science)
  Widget _buildVideoPlayerView() {
    final videoData = (widget.sheetData['video'] as Map<String, dynamic>?) ??
        (widget.sheetData['media'] as Map<String, dynamic>?);
    final posterUrl = videoData?['poster_url']?.toString() ?? widget.sheetData['poster_url']?.toString() ?? '';
    final duration = videoData?['duration']?.toString() ?? '';
    final moral = videoData?['moral']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Video Container with Neon Glow & Rounded Aspect Ratio
        Container(
          height: 220,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xff8b5cf6), width: 1.5),
            boxShadow: const [
              BoxShadow(color: Color(0x558b5cf6), blurRadius: 18, offset: Offset(0, 4)),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (_isVideoInitialized && _videoController != null && !_isVideoError)
                SizedBox.expand(
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: _videoController!.value.size.width > 0 ? _videoController!.value.size.width : 16,
                      height: _videoController!.value.size.height > 0 ? _videoController!.value.size.height : 9,
                      child: VideoPlayer(_videoController!),
                    ),
                  ),
                )
              else if (posterUrl.isNotEmpty)
                Image.network(
                  posterUrl,
                  height: 220,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: const Color(0xff1f1b3d),
                    alignment: Alignment.center,
                    child: const Icon(Icons.movie_creation_rounded, color: Colors.white38, size: 52),
                  ),
                )
              else
                Container(
                  color: const Color(0xff1f1b3d),
                  alignment: Alignment.center,
                  child: const Icon(Icons.play_circle_fill_rounded, color: Color(0xff8b5cf6), size: 64),
                ),

              // Buffering indicator
              if (!_isVideoInitialized && !_isVideoError)
                Container(
                  color: Colors.black45,
                  padding: const EdgeInsets.all(12),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: Color(0xff8b5cf6), strokeWidth: 3),
                      SizedBox(height: 10),
                      Text("Video Load Ho Raha Hai...", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),

              // Play / Pause Overlay Button
              if (_isVideoInitialized && !_isVideoError)
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    if (_videoController!.value.isPlaying) {
                      _videoController!.pause();
                    } else {
                      _videoController!.play();
                    }
                  },
                  child: AnimatedOpacity(
                    opacity: _isVideoPlaying ? 0.0 : 0.9,
                    duration: const Duration(milliseconds: 250),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.65),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white70, width: 2),
                      ),
                      child: Icon(
                        _isVideoPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                  ),
                ),

              // Error banner
              if (_isVideoError)
                Container(
                  color: Colors.black87,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.wifi_off_rounded, color: Colors.orangeAccent, size: 36),
                      SizedBox(height: 6),
                      Text("Video stream unavailable offline", style: TextStyle(color: Colors.white70, fontSize: 12)),
                    ],
                  ),
                ),

              // Video duration pill & live badge at top
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black87.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle)),
                      const SizedBox(width: 5),
                      const Text("HD VIDEO", style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),

              if (duration.isNotEmpty)
                Positioned(
                  bottom: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black87.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(duration, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
                  ),
                ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Video Progress & Volume bar
        if (_isVideoInitialized && _videoController != null)
          Row(
            children: [
              IconButton(
                icon: Icon(
                  _videoController!.value.volume > 0 ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                  color: const Color(0xffa78bfa),
                  size: 22,
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  final currentVol = _videoController!.value.volume;
                  _videoController!.setVolume(currentVol > 0 ? 0.0 : 1.0);
                  _applyState(() {});
                },
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: VideoProgressIndicator(
                    _videoController!,
                    allowScrubbing: true,
                    colors: const VideoProgressColors(
                      playedColor: Color(0xffec4899),
                      bufferedColor: Color(0x448b5cf6),
                      backgroundColor: Colors.white12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: Icon(
                  _isVideoPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                  color: const Color(0xff8b5cf6),
                  size: 26,
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  if (_videoController!.value.isPlaying) {
                    _videoController!.pause();
                  } else {
                    _videoController!.play();
                  }
                },
              ),
            ],
          ),

        if (moral.isNotEmpty) ...[
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0x2210b981),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0x5510b981)),
            ),
            child: Row(
              children: [
                const Text("🌟", style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    moral,
                    style: const TextStyle(color: Color(0xffa7f3d0), fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 10),
      ],
    );
  }

  // 1. High-Resolution Media Card View (Monuments: Taj Mahal, India Gate, etc.)
  Widget _buildMediaCardView() {
    final media = widget.sheetData['media'] as Map<String, dynamic>?;
    final imgUrl = media?['image_url']?.toString() ?? '';
    final caption = media?['caption']?.toString() ?? '';
    final quickFacts = (widget.sheetData['quick_facts'] as List?)?.cast<String>() ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (imgUrl.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              children: [
                Image.network(
                  imgUrl,
                  height: 190,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (ctx, err, stack) => Container(
                    height: 170,
                    color: const Color(0xff1f1b3d),
                    alignment: Alignment.center,
                    child: const Icon(Icons.photo_library_rounded, color: Colors.white38, size: 48),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xdd000000)],
                      ),
                    ),
                    child: Text(
                      caption,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Quick Facts Pills
        if (quickFacts.isNotEmpty) ...[
          const Text(
            'KEY HIGHLIGHTS',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 8),
          ...quickFacts.map((fact) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, color: Color(0xff34d399), size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        fact,
                        style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.3),
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ],
    );
  }

  // 2. Interactive Age-Adaptive Quiz & Mini-Games View
  Widget _buildQuizOrGameView() {
    final input = widget.sheetData['interactive_input'] as Map<String, dynamic>?;
    final question = input?['question']?.toString() ?? '';
    final options = (input?['options'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final correctOpt = input?['correct_option']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (question.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xff1c183b),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0x338b5cf6)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('❓', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    question,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // 4 Options Cards (A, B, C, D)
        ...options.map((opt) {
          final optId = opt['id']?.toString() ?? '';
          final optLabel = opt['label']?.toString() ?? '';
          final isSelected = _selectedOptionId == optId;
          final isCorrect = _hasAnswered && optId.toLowerCase() == correctOpt.toLowerCase();
          final isWrongSelected = _hasAnswered && isSelected && !isCorrect;

          Color cardBg = const Color(0xff181533);
          Color borderCol = const Color(0x1a8b5cf6);
          Widget? statusIcon;

          if (isCorrect) {
            cardBg = const Color(0x3310b981);
            borderCol = const Color(0xff10b981);
            statusIcon = const Icon(Icons.check_circle_rounded, color: Color(0xff34d399), size: 20);
          } else if (isWrongSelected) {
            cardBg = const Color(0x33ef4444);
            borderCol = const Color(0xffef4444);
            statusIcon = const Icon(Icons.cancel_rounded, color: Color(0xfff87171), size: 20);
          } else if (isSelected) {
            cardBg = const Color(0x338b5cf6);
            borderCol = const Color(0xff8b5cf6);
          }

          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => _handleOptionTap(optId, optLabel),
              borderRadius: BorderRadius.circular(14),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderCol, width: 1.4),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xff2a2456),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        optId,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        optLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (statusIcon != null) statusIcon,
                  ],
                ),
              ),
            ),
          );
        }),

        if (_resultUpdate != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _resultUpdate!['is_correct'] == true
                  ? const Color(0x2610b981)
                  : const Color(0x26ef4444),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _resultUpdate!['is_correct'] == true
                    ? const Color(0xff10b981)
                    : const Color(0xffef4444),
              ),
            ),
            child: Row(
              children: [
                Text(
                  _resultUpdate!['is_correct'] == true
                      ? '🎉 Sahi Jawab! (+10 pts)'
                      : '💡 Sahi Jawab: ${_resultUpdate!['correct_option'] ?? ''}',
                  style: TextStyle(
                    color: _resultUpdate!['is_correct'] == true
                        ? const Color(0xff34d399)
                        : const Color(0xfff87171),
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                if (_resultUpdate!['score'] != null)
                  Text(
                    'Score: ${_resultUpdate!['score']}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // 3. Today's News View
  Widget _buildNewsView() {
    final headlines = (widget.sheetData['quick_facts'] as List?)?.cast<String>() ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...headlines.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xff1c183b),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0x268b5cf6)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.newspaper_rounded, color: Color(0xff60a5fa), size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item,
                        style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            )),
      ],
    );
  }

  // 4. Alphabet Learning & Kids Phonics Flashcard View
  Widget _buildFlashcardView() {
    final alphaData = (widget.sheetData['alphabet_card'] as Map<String, dynamic>?) ??
        (widget.sheetData['card'] as Map<String, dynamic>?);
    if (alphaData != null && alphaData.containsKey('letter')) {
      return _buildAlphabetCardView(alphaData);
    }

    final media = widget.sheetData['media'] as Map<String, dynamic>?;
    final imgUrl = media?['image_url']?.toString() ?? '';
    final caption = media?['caption']?.toString() ?? '';
    final quickFacts = (widget.sheetData['quick_facts'] as List?)?.cast<String>() ?? [];

    return Column(
      children: [
        if (imgUrl.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.network(
              imgUrl,
              height: 160,
              width: 160,
              fit: BoxFit.cover,
              errorBuilder: (ctx, err, stack) => const Icon(Icons.image, size: 80, color: Colors.white24),
            ),
          ),
          const SizedBox(height: 12),
        ],

        if (caption.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xff2d255f),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              caption,
              style: const TextStyle(color: Color(0xff38bdf8), fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),

        const SizedBox(height: 10),

        ...quickFacts.map((fact) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                fact,
                style: const TextStyle(color: Colors.white70, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            )),
      ],
    );
  }

  // 4.1 Rich Phonics Alphabet Flashcard View (A to Z)
  Widget _buildAlphabetCardView(Map<String, dynamic> alphaData) {
    final letter = alphaData['char']?.toString() ?? alphaData['letter']?.toString() ?? 'A';
    final word = alphaData['word']?.toString() ?? 'Apple';
    final hindiWord = alphaData['hindi_word']?.toString() ?? alphaData['hindi_meaning']?.toString() ?? '';
    final phonics = alphaData['phonics']?.toString() ?? '';
    final funFact = alphaData['fun_fact']?.toString() ?? '';
    final rawImgUrl = alphaData['image_url']?.toString() ?? '';
    final imgUrl = _resolveSheetImgUrl(rawImgUrl);
    final rawSpelling = (alphaData['spelling'] as List?)?.map((e) => e.toString()).toList() ??
        (alphaData['spelling_letters'] as List?)?.map((e) => e.toString()).toList() ??
        [];
    final cleanTokens = rawSpelling
        .where((c) => c.trim().isNotEmpty && c.trim() != '/' && !c.toLowerCase().contains('http') && c.length <= 2)
        .toList();
    final List<String> spelling = (cleanTokens.isNotEmpty && !rawSpelling.any((c) => c.toLowerCase().contains('http')))
        ? (cleanTokens.length > 9 ? word.split('/').first.trim().replaceAll(' ', '').toUpperCase().split('') : cleanTokens)
        : word.split('/').first.trim().replaceAll(' ', '').toUpperCase().split('');
    final emoji = alphaData['emoji']?.toString() ?? '✨';
    final hexStr = alphaData['color_hex']?.toString() ?? alphaData['theme_color']?.toString() ?? '#8B5CF6';
    final nextLetter = alphaData['next_letter']?.toString() ?? '';
    final prevLetter = alphaData['prev_letter']?.toString() ?? '';

    Color themeColor = const Color(0xff8b5cf6);
    try {
      if (hexStr.startsWith('#')) {
        themeColor = Color(int.parse('0xff${hexStr.replaceFirst('#', '')}'));
      }
    } catch (_) {}

    return Column(
      children: [
        // Top Letter & Phonics Header Row
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [themeColor.withOpacity(0.35), const Color(0xff1f1738)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: themeColor.withOpacity(0.5)),
          ),
          child: Row(
            children: [
              // Glowing Letter Badge
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: themeColor,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(color: themeColor.withOpacity(0.6), blurRadius: 10, offset: const Offset(0, 3)),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  letter,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              // Word & Hindi Meaning
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '$emoji for $word',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                                if (hindiWord.isNotEmpty)
                                  TextSpan(
                                    text: '  ($hindiWord)',
                                    style: const TextStyle(
                                      color: Color(0xfffef08a),
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                              ],
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (phonics.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        '🔊 $phonics',
                        style: const TextStyle(
                          color: Color(0xff38bdf8),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // High-res Image Card
        if (imgUrl.isNotEmpty) ...[
          Container(
            height: 190,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: themeColor.withOpacity(0.4), width: 1.5),
              boxShadow: [
                BoxShadow(color: themeColor.withOpacity(0.2), blurRadius: 12, offset: const Offset(0, 4)),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Image.network(
                imgUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: const Color(0xff231742),
                  alignment: Alignment.center,
                  child: Text(emoji, style: const TextStyle(fontSize: 54)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Spelling Letter Bubbles: [A] [P] [P] [L] [E] (Wrap prevents right overflow!)
        if (spelling.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 5,
              runSpacing: 5,
              children: [
                const Text('📝', style: TextStyle(fontSize: 14)),
                ...spelling.map((char) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [themeColor, themeColor.withOpacity(0.8)],
                        ),
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [
                          BoxShadow(color: themeColor.withOpacity(0.3), blurRadius: 4),
                        ],
                      ),
                      child: Text(
                        char,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    )),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        // Fun Fact Card
        if (funFact.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff451a03), Color(0xff78350f)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xfff59e0b).withOpacity(0.4)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('💡', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    funFact,
                    style: const TextStyle(color: Color(0xfffef08a), fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Previous and Next Letter Buttons
        Row(
          children: [
            if (prevLetter.isNotEmpty)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    widget.onOptionSelected?.call('alphabet_$prevLetter', 'Letter $prevLetter');
                  },
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: Text('⬅️ Letter $prevLetter', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: const BorderSide(color: Colors.white24),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            if (prevLetter.isNotEmpty && nextLetter.isNotEmpty)
              const SizedBox(width: 10),
            if (nextLetter.isNotEmpty)
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    _triggerSfx('match_chime');
                    widget.onOptionSelected?.call('alphabet_$nextLetter', 'Letter $nextLetter');
                  },
                  icon: const Text('✨', style: TextStyle(fontSize: 14)),
                  label: Text('Letter $nextLetter ➡️', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: themeColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  // 4.2 Interactive India Kids Travel Multi-Image Landmark Explorer
  Widget _buildPlacesGalleryView() {
    final pData = (widget.sheetData['place'] as Map<String, dynamic>?) ?? {};
    final name = pData['name']?.toString() ?? widget.sheetData['title']?.toString() ?? 'India Explorer';
    final city = pData['city']?.toString() ?? '';
    final state = pData['state']?.toString() ?? '';
    final category = pData['category']?.toString() ?? 'Landmark';
    final rating = pData['rating']?.toString() ?? '4.9';
    final bestForKids = pData['best_for_kids']?.toString() ?? pData['kids_hook']?.toString() ?? '';
    final rawFacts = (pData['kids_facts'] as List?) ?? (widget.sheetData['quick_facts'] as List?) ?? [];
    final funFact = pData['fun_fact']?.toString() ?? (rawFacts.isNotEmpty ? rawFacts.first.toString() : '');
    final curiosityQ = pData['curiosity_question']?.toString() ?? '';
    final rawImages = (pData['images'] as List?) ??
        (pData['gallery_images'] as List?) ??
        (widget.sheetData['media']?['gallery_images'] as List?) ??
        [];
    final List<Map<String, dynamic>> images = [];
    for (final item in rawImages) {
      if (item is Map<String, dynamic>) {
        images.add(item);
      } else if (item != null) {
        images.add({'url': item.toString(), 'caption': name});
      }
    }
    if (images.isEmpty && widget.sheetData['media']?['image_url'] != null) {
      images.add({'url': widget.sheetData['media']['image_url'].toString(), 'caption': name});
    }

    final rawChips = (pData['action_chips'] as List?) ??
        (widget.sheetData['options'] as List?) ??
        [];
    final List<Map<String, dynamic>> actionChips = [];
    for (final chip in rawChips) {
      if (chip is Map<String, dynamic>) {
        actionChips.add(chip);
      } else if (chip != null) {
        actionChips.add({'id': chip.toString(), 'label': chip.toString()});
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Category + City / State Badge & Rating
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xfff59e0b), Color(0xffec4899)],
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [
                  BoxShadow(color: Color(0x44f59e0b), blurRadius: 6, offset: Offset(0, 2)),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('📍', style: TextStyle(fontSize: 12)),
                  const SizedBox(width: 4),
                  Text(
                    '$city, $state'.toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.star_rounded, color: Color(0xfffbbf24), size: 16),
                  const SizedBox(width: 3),
                  Text(
                    rating,
                    style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '($category)',
                    style: const TextStyle(color: Colors.white54, fontSize: 10.5),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Multi-image Carousel with PageView
        if (images.isNotEmpty) ...[
          Container(
            height: 210,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 5)),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                children: [
                  PageView.builder(
                    controller: _placePageController,
                    itemCount: images.length,
                    onPageChanged: (idx) {
                      HapticFeedback.selectionClick();
                      _applyState(() => _activePlacePhotoIndex = idx);
                    },
                    itemBuilder: (ctx, index) {
                      final imgItem = images[index];
                      final url = imgItem['url']?.toString() ?? '';
                      final caption = imgItem['caption']?.toString() ?? '';
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            url,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              color: const Color(0xff1f1738),
                              alignment: Alignment.center,
                              child: const Icon(Icons.photo_size_select_actual_rounded, color: Colors.white24, size: 52),
                            ),
                          ),
                          // Bottom gradient overlay with caption
                          Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Colors.transparent, Color(0x33000000), Color(0xd909071a)],
                              ),
                            ),
                          ),
                          if (caption.isNotEmpty)
                            Positioned(
                              bottom: 12,
                              left: 14,
                              right: 70,
                              child: Text(
                                caption,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      );
                    },
                  ),

                  // Photo index counter pill (e.g. 📸 1 / 4)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.65),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('📸', style: TextStyle(fontSize: 11)),
                          const SizedBox(width: 4),
                          Text(
                            '${_activePlacePhotoIndex + 1} / ${images.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Prev / Next arrow buttons if multiple photos
                  if (images.length > 1) ...[
                    if (_activePlacePhotoIndex > 0)
                      Positioned(
                        left: 8,
                        top: 85,
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _placePageController.previousPage(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeInOut,
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 22),
                          ),
                        ),
                      ),
                    if (_activePlacePhotoIndex < images.length - 1)
                      Positioned(
                        right: 8,
                        top: 85,
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _placePageController.nextPage(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeInOut,
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 22),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),

          // Dot indicator row
          if (images.length > 1) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(images.length, (idx) {
                final isSelected = idx == _activePlacePhotoIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: isSelected ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xfff59e0b) : Colors.white24,
                    borderRadius: BorderRadius.circular(3),
                  ),
                );
              }),
            ),
          ],
          const SizedBox(height: 12),
        ],

        // Best for Kids Spotlight Card
        if (bestForKids.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff2d174d), Color(0xff1c1236)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xffec4899).withOpacity(0.4)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('🎡', style: TextStyle(fontSize: 22)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'BEST FOR KIDS / बच्चों के लिए खास',
                        style: TextStyle(
                          color: Color(0xfff472b6),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        bestForKids,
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
          const SizedBox(height: 10),
        ],

        // Fun Fact Card
        if (funFact.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff451a03), Color(0xff78350f)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xfff59e0b).withOpacity(0.5)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('💡', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'KIDS FUN FACT / मजेदार बात',
                        style: TextStyle(
                          color: Color(0xfffbbf24),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        funFact,
                        style: const TextStyle(
                          color: Color(0xfffef08a),
                          fontSize: 12.5,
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
          const SizedBox(height: 10),
        ],

        // Curiosity Interactive Question Bubble
        if (curiosityQ.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xff1e1b4b),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xff6366f1).withOpacity(0.4)),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('🤔', style: TextStyle(fontSize: 16)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        curiosityQ,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          HapticFeedback.mediumImpact();
                          _triggerSfx('match_chime');
                          widget.onOptionSelected?.call('place_visited_yes', 'हाँ, मैं गया हूँ!');
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xff10b981),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: const Text('🙋‍♂️ हाँ, देखा है!', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          widget.onOptionSelected?.call('place_visited_no', 'नहीं, जाना चाहता हूँ!');
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xff334155),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: const Text('🌟 जाना चाहता हूँ', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        // Quick Action Chips (e.g. 🚂 Chhook Chhook, 🐅 Tiger Safari, etc.)
        if (actionChips.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: actionChips.map((chip) {
              final chipId = chip['id']?.toString() ?? chip['label']?.toString() ?? 'action';
              final chipLabel = chip['label']?.toString() ?? chipId;
              return ActionChip(
                backgroundColor: const Color(0xff231842),
                side: BorderSide(color: const Color(0xffa855f7).withOpacity(0.5)),
                label: Text(
                  chipLabel,
                  style: const TextStyle(color: Color(0xffe9d5ff), fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  widget.onOptionSelected?.call(chipId, chipLabel);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
        ],

        // Next Landmark Button
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () {
              HapticFeedback.mediumImpact();
              _triggerSfx('match_chime');
              widget.onOptionSelected?.call('next_place', 'अगला दर्शनीय स्थल ➡️');
            },
            icon: const Text('🗺️', style: TextStyle(fontSize: 16)),
            label: const Text(
              'अगला Place घूमें (Next Landmark ➡️)',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff8b5cf6),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              padding: const EdgeInsets.symmetric(vertical: 12),
              elevation: 4,
            ),
          ),
        ),
      ],
    );
  }

  // 5. Default Banner View
  Widget _buildDefaultBannerView() {
    final facts = (widget.sheetData['quick_facts'] as List?)?.cast<String>() ?? [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: facts
          .map((f) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• $f', style: const TextStyle(color: Colors.white70, fontSize: 13)),
              ))
          .toList(),
    );
  }

}
