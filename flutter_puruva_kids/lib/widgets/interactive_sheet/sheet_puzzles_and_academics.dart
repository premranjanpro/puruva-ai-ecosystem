part of '../dynamic_interactive_bottom_sheet.dart';

extension _SheetPuzzlesAndAcademicsExt on _DynamicInteractiveBottomSheetState {
  Widget _buildJigsawPuzzleView() {
    final pData = widget.sheetData['puzzle'] as Map<String, dynamic>?;
    final nameHindi = pData?['name_hindi']?.toString() ?? 'Janwar';
    final nameEnglish = pData?['name_english']?.toString() ?? 'Animal';
    final spelling = pData?['spelling']?.toString() ?? '';
    final imageUrl = pData?['image_url']?.toString() ?? '';
    final fact = pData?['fact']?.toString() ?? '';
    final rows = pData?['rows'] as int? ?? 2;
    final cols = pData?['cols'] as int? ?? 2;
    final tiles = (pData?['tiles'] as List?)?.cast<dynamic>() ?? [];
    final isSolved = _isPuzzleSolved || (pData?['is_solved'] == true);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header & Full Image Hint Thumbnail
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xff1e173e),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0x448b5cf6)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$nameHindi ($nameEnglish)',
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    if (spelling.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        spelling,
                        style: const TextStyle(color: Color(0xfffbbf24), fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      isSolved
                          ? '🎉 Wah! Puzzle jod diya! +2 Stars ⭐⭐'
                          : 'Do tukdon par tap karke unhe swap karo!',
                      style: TextStyle(
                        color: isSolved ? const Color(0xff34d399) : const Color(0xff94a3b8),
                        fontSize: 11.5,
                        fontWeight: isSolved ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // Hint thumbnail
              if (imageUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Stack(
                    children: [
                      Image.network(imageUrl, width: 56, height: 56, fit: BoxFit.cover),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          color: Colors.black54,
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: const Text(
                            'Hint 👁️',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Solved Full Picture OR Interactive Shuffled Grid
        if (isSolved && imageUrl.isNotEmpty)
          Container(
            height: 220,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xff10b981), width: 3),
              boxShadow: const [
                BoxShadow(color: Color(0x6610b981), blurRadius: 20, offset: Offset(0, 4)),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(imageUrl, fit: BoxFit.cover),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.transparent, Colors.black87],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                    child: Text(
                      fact.isNotEmpty ? fact : 'Aapne poori tasveer bana li! ⭐⭐',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: cols == 2 ? 1.2 : 1.0,
            ),
            itemCount: tiles.length,
            itemBuilder: (ctx, index) {
              final tile = tiles[index] as Map<String, dynamic>;
              final tileId = tile['id'] as int? ?? index;
              final isSelected = _selectedPuzzleTileIndex == index;

              // Row/Col coordinates for 2x2 or 3x2 photo slices
              final tRow = tile['row'] as int? ?? (tileId ~/ cols);
              final tCol = tile['col'] as int? ?? (tileId % cols);

              return GestureDetector(
                onTap: () {
                  if (isSolved) return;
                  _triggerSfx('game_pop');
                  if (_selectedPuzzleTileIndex == null) {
                    _applyState(() => _selectedPuzzleTileIndex = index);
                  } else if (_selectedPuzzleTileIndex == index) {
                    _applyState(() => _selectedPuzzleTileIndex = null);
                  } else {
                    final firstIdx = _selectedPuzzleTileIndex!;
                    _applyState(() {
                      _selectedPuzzleTileIndex = null;
                      // Optimistic local swap for zero-latency instant feedback
                      final temp = tiles[firstIdx];
                      tiles[firstIdx] = tiles[index];
                      tiles[index] = temp;
                    });
                    _handleOptionTap('puzzle_swap_${firstIdx}_$index', 'swap');
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected ? const Color(0xfff59e0b) : const Color(0xff7c3aed),
                      width: isSelected ? 3.5 : 2.0,
                    ),
                    boxShadow: isSelected
                        ? const [BoxShadow(color: Color(0x88f59e0b), blurRadius: 12, offset: Offset(0, 2))]
                        : null,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (imageUrl.isNotEmpty)
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final tileW = constraints.maxWidth;
                            final tileH = constraints.maxHeight;
                            return Stack(
                              clipBehavior: Clip.hardEdge,
                              children: [
                                Positioned(
                                  left: -tCol * tileW,
                                  top: -tRow * tileH,
                                  width: cols * tileW,
                                  height: rows * tileH,
                                  child: Image.network(imageUrl, fit: BoxFit.cover),
                                ),
                              ],
                            );
                          },
                        )
                      else
                        Container(
                          color: const Color(0xff312e81),
                          child: Center(
                            child: Text(
                              '🧩 ${tileId + 1}',
                              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      if (isSelected)
                        Container(
                          color: const Color(0x33f59e0b),
                          child: const Center(
                            child: Icon(Icons.touch_app, color: Colors.amber, size: 28),
                          ),
                        ),
                      Positioned(
                        top: 4,
                        left: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Piece ${index + 1}',
                            style: const TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        const SizedBox(height: 12),
      ],
    );
  }

  // 4-Slide Sequence Order Puzzle (4 distinct Admin-configured images arranged in order 1 → 2 → 3 → 4)
  Widget _buildSlideOrderPuzzleView() {
    final pData = (widget.sheetData['slide_puzzle'] as Map<String, dynamic>?) ?? {};
    final slides = (pData['slides'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final isSolved = pData['is_solved'] == true || _isPuzzleSolved;
    final hint = pData['hint']?.toString() ?? '';
    final explanation = pData['explanation']?.toString() ?? 'Wah Champ! Chaaro slides bilkul sahi order mein hain!';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hint.isNotEmpty && !isSolved) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0x2238bdf8),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0x5538bdf8)),
            ),
            child: Text('💡 $hint', style: const TextStyle(color: Color(0xff7dd3fc), fontSize: 12, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 10),
        ],
        if (isSolved)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xff065f46), Color(0xff047857)]),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xff10b981), width: 2),
            ),
            child: Row(
              children: [
                const Text('🏆', style: TextStyle(fontSize: 28)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(explanation, style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.0,
            ),
            itemCount: slides.length,
            itemBuilder: (ctx, index) {
              final sl = slides[index];
              final imgUrl = sl['image_url']?.toString() ?? '';
              final label = sl['label']?.toString() ?? 'Slide ${index + 1}';
              final targetOrder = (sl['order'] as num?)?.toInt() ?? (index + 1);
              final isSelected = _selectedPuzzleTileIndex == index;
              final isCorrectSpot = targetOrder == index + 1;

              return GestureDetector(
                onTap: () {
                  if (isSolved) return;
                  _triggerSfx('game_pop');
                  if (_selectedPuzzleTileIndex == null) {
                    _applyState(() => _selectedPuzzleTileIndex = index);
                  } else if (_selectedPuzzleTileIndex == index) {
                    _applyState(() => _selectedPuzzleTileIndex = null);
                  } else {
                    final firstIdx = _selectedPuzzleTileIndex!;
                    _applyState(() {
                      _selectedPuzzleTileIndex = null;
                      final tmp = slides[firstIdx];
                      slides[firstIdx] = slides[index];
                      slides[index] = tmp;
                      bool solvedNow = true;
                      for (int i = 0; i < slides.length; i++) {
                        if ((slides[i]['order'] as num?)?.toInt() != i + 1) {
                          solvedNow = false;
                          break;
                        }
                      }
                      if (solvedNow) {
                        pData['is_solved'] = true;
                        _isPuzzleSolved = true;
                        _triggerSfx('celebration_fanfare');
                        widget.onOptionSelected?.call('slide_puzzle_solved', pData['title']?.toString() ?? 'Puzzle Solved');
                      }
                    });
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xfff59e0b)
                          : (isCorrectSpot ? const Color(0xff10b981) : const Color(0xff7c3aed)),
                      width: isSelected ? 3 : 2,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (imgUrl.isNotEmpty)
                              Image.network(
                                imgUrl,
                                key: ValueKey('slide_${index}_$imgUrl'),
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Center(child: Text('🖼️', style: TextStyle(fontSize: 28))),
                              )
                            else
                              const Center(child: Text('🧩', style: TextStyle(fontSize: 28))),
                            Positioned(
                              top: 6,
                              left: 6,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isCorrectSpot ? const Color(0xff059669) : Colors.black87,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Slot ${index + 1}${isCorrectSpot ? " ✓" : ""}',
                                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                        color: const Color(0xff181433),
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  // 6c-3. Interactive Real Photo Memory Match Game (Real Animal HD Cards)
  Widget _buildPhotoMemoryView() {
    final gameData = widget.sheetData['game_data'] as Map<String, dynamic>?;
    final cards = (gameData?['cards'] as List?)?.cast<dynamic>() ?? [];
    final matchedPairs = gameData?['matched_pairs']?.toString() ?? '0';
    final totalPairs = gameData?['total_pairs']?.toString() ?? '3';
    final commentary = gameData?['commentary']?.toString() ?? '';
    final status = gameData?['status']?.toString() ?? 'playing';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Progress Banner
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xff1e173e),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0x448b5cf6)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Matched: $matchedPairs / $totalPairs Pairs',
                style: const TextStyle(color: Color(0xff34d399), fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  status == 'preview'
                      ? '👁️ Yaad rakho photo kahan hai!'
                      : (status == 'won' ? '🏆 Saare Match Kar Liye!' : '🔍 Do ek jaise photo dhoondho!'),
                  style: const TextStyle(color: Color(0xfffbbf24), fontSize: 12, fontWeight: FontWeight.w700),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 3x2 Real Photo Cards Grid
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.85,
          ),
          itemCount: cards.length,
          itemBuilder: (ctx, index) {
            final card = cards[index] as Map<String, dynamic>;
            final cardIdx = card['card_index'] as int? ?? index;
            final isFlipped = card['is_flipped'] == true;
            final isMatched = card['is_matched'] == true;
            final imageUrl = card['image_url']?.toString() ?? '';
            final nameHindi = card['name_hindi']?.toString() ?? '';
            final nameEnglish = card['name_english']?.toString() ?? '';
            final emoji = card['emoji']?.toString() ?? '🦁';

            final showContent = isFlipped || isMatched || status == 'preview';

            return GestureDetector(
              onTap: () {
                if (!isMatched && !isFlipped && status == 'playing') {
                  _triggerSfx('game_pop');
                  _applyState(() => card['is_flipped'] = true);
                  _handleOptionTap('photo_card_$cardIdx', 'card_$nameEnglish');
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                decoration: BoxDecoration(
                  gradient: isMatched
                      ? const LinearGradient(colors: [Color(0xff065f46), Color(0xff047857)])
                      : (showContent
                          ? const LinearGradient(colors: [Color(0xff1e3a8a), Color(0xff1d4ed8)])
                          : const LinearGradient(colors: [Color(0xff312e81), Color(0xff4338ca)])),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isMatched
                        ? const Color(0xff10b981)
                        : (showContent ? const Color(0xff60a5fa) : const Color(0xff6366f1)),
                    width: isMatched ? 2.5 : 1.8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isMatched
                          ? const Color(0x6610b981)
                          : (showContent ? const Color(0x6660a5fa) : const Color(0x336366f1)),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: showContent
                    ? Column(
                        children: [
                          Expanded(
                            child: imageUrl.isNotEmpty
                                ? Image.network(imageUrl, width: double.infinity, fit: BoxFit.cover)
                                : Center(child: Text(emoji, style: const TextStyle(fontSize: 32))),
                          ),
                          Container(
                            width: double.infinity,
                            color: Colors.black87,
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Text(
                              nameHindi.isNotEmpty ? nameHindi : nameEnglish,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isMatched ? const Color(0xff34d399) : Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      )
                    : const Center(
                        child: Text(
                          '❓',
                          style: TextStyle(fontSize: 28),
                        ),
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
                const Text('✨', style: TextStyle(fontSize: 16)),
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

  // 6d. Visual Maths Table Card (Pahade)
  Widget _buildMathsTableView() {
    final tableData = widget.sheetData['table_data'] as Map<String, dynamic>?;
    final num = tableData?['number'] ?? 2;
    final steps = (tableData?['steps'] as List?)?.cast<dynamic>() ?? [];
    final tip = tableData?['tip']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xff065f46), Color(0xff047857)],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Text('🧮', style: TextStyle(fontSize: 26)),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Multiplication Table of $num',
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  if (tip.isNotEmpty)
                    Text(
                      tip,
                      style: const TextStyle(color: Color(0xffa7f3d0), fontSize: 11.5),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 3.2,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: steps.length,
          itemBuilder: (ctx, i) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: const Color(0xff1e293b),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0x3310b981)),
              ),
              alignment: Alignment.centerLeft,
              child: Text(
                steps[i]?.toString() ?? '',
                style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
              ),
            );
          },
        ),
      ],
    );
  }

  // 6e. Hindi Varnamala Card
  Widget _buildHindiVarnamalaView() {
    final varnamala = widget.sheetData['varnamala_data'] as Map<String, dynamic>?;
    final letter = varnamala?['letter']?.toString() ?? 'क';
    final word = varnamala?['word']?.toString() ?? '';
    final english = varnamala?['english']?.toString() ?? '';
    final funFact = varnamala?['fun_fact']?.toString() ?? '';
    final media = widget.sheetData['media'] as Map<String, dynamic>?;
    final imgUrl = media?['image_url']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (imgUrl.isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.network(
              imgUrl,
              height: 180,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xff7c2d12), Color(0xff9a3412)]),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text(
                  letter,
                  style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      word,
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      english,
                      style: const TextStyle(color: Color(0xfffed7aa), fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      funFact,
                      style: const TextStyle(color: Colors.white70, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 7. Multimodal Video & Song Player View
  Widget _buildVideoOrSongPlayerView() {
    final isVideo = widget.sheetData['media_type'] == 'video';
    final title = widget.sheetData['title']?.toString() ?? (isVideo ? 'Educational Video' : 'Song');
    final singer = widget.sheetData['singer']?.toString() ?? '';
    final movie = widget.sheetData['movie']?.toString() ?? '';
    final duration = widget.sheetData['duration']?.toString() ?? '3:00';
    final thumbUrl = widget.sheetData['thumbnail_url']?.toString() ?? '';
    final lyrics = widget.sheetData['lyrics_hook']?.toString() ?? '';
    final desc = widget.sheetData['description']?.toString() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isVideo
              ? [const Color(0xff1e1b4b), const Color(0xff312e81)]
              : [const Color(0xff3b0764), const Color(0xff581c87)],
        ),
        boxShadow: [
          BoxShadow(
            color: (isVideo ? Colors.indigo : Colors.purple).withOpacity(0.35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar with Badge and Close X button
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isVideo ? Colors.redAccent.withOpacity(0.2) : Colors.pinkAccent.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isVideo ? Colors.redAccent : Colors.pinkAccent,
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isVideo ? Icons.videocam_rounded : Icons.music_note_rounded,
                      size: 14,
                      color: isVideo ? Colors.redAccent : Colors.pinkAccent,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isVideo ? 'KIDS VIDEO • $duration' : 'HINDI MUSIC • $duration',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: isVideo ? Colors.redAccent : Colors.pinkAccent,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 22),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () {
                  if (Navigator.canPop(context)) {
                    Navigator.pop(context);
                  }
                  widget.onDismissed?.call();
                },
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Main Media Preview Card
          if (thumbUrl.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Image.network(
                    thumbUrl,
                    height: 165,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      height: 165,
                      color: Colors.black26,
                      child: Icon(isVideo ? Icons.play_circle_fill : Icons.album, size: 48, color: Colors.white54),
                    ),
                  ),
                  Container(
                    height: 165,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black.withOpacity(0.7)],
                      ),
                    ),
                  ),
                  // Animated Center Play Visualizer
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white38, width: 1.5),
                    ),
                    child: Icon(
                      isVideo ? Icons.play_arrow_rounded : Icons.graphic_eq_rounded,
                      color: Colors.white,
                      size: 36,
                    ),
                  ),
                  // Bottom overlay info
                  Positioned(
                    bottom: 8,
                    left: 12,
                    right: 12,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            duration,
                            style: const TextStyle(color: Colors.white, fontSize: 10),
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

          // Title and Subtitle Info
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
          ),
          if (singer.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              movie.isNotEmpty ? '$singer • Movie: $movie' : singer,
              style: const TextStyle(color: Color(0xffcbd5e1), fontSize: 12),
            ),
          ],
          if (lyrics.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  const Text('🎶 ', style: TextStyle(fontSize: 14)),
                  Expanded(
                    child: Text(
                      lyrics,
                      style: const TextStyle(
                        color: Color(0xfffef08a),
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (desc.isNotEmpty && isVideo) ...[
            const SizedBox(height: 6),
            Text(
              desc,
              style: const TextStyle(color: Color(0xff94a3b8), fontSize: 11.5),
            ),
          ],
        ],
      ),
    );
  }

  // 8. Interactive Action Bar (Next Story, Sing Again, Close, etc.)
  Widget _buildActionBar() {
    final interactive = widget.sheetData['interactive_input'] as Map<String, dynamic>?;
    final actions = (interactive?['actions'] as List?)?.cast<dynamic>() ??
        (widget.sheetData['actions'] as List?)?.cast<dynamic>() ??
        [];
    if (actions.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        children: actions.map((act) {
          final actMap = act as Map<String, dynamic>;
          final id = actMap['id']?.toString() ?? '';
          final label = actMap['label']?.toString() ?? 'Action';

          return ElevatedButton(
            onPressed: () {
              if (id == 'show_topics') {
                _showAllTopicsPicker(context);
                return;
              }
              widget.onOptionSelected?.call(id, label);
              final isNavOrStayAction = id.contains('next') ||
                  id.contains('prev') ||
                  id.contains('karaoke') ||
                  id.contains('sing') ||
                  id.startsWith('topic_') ||
                  id.startsWith('tier_') ||
                  id.startsWith('inst_') ||
                  id.startsWith('hread_') ||
                  id.startsWith('eread_') ||
                  id.contains('seen_') ||
                  id.contains('eaten_') ||
                  id.startsWith('photo_') ||
                  id.startsWith('puzzle_') ||
                  id.contains('continue') ||
                  id.contains('change') ||
                  id.contains('dusra') ||
                  id.contains('piano_') ||
                  id.contains('card') ||
                  id.contains('repeat') ||
                  id.contains('sentence') ||
                  id.contains('love_');
              if (!isNavOrStayAction && Navigator.canPop(context)) {
                Navigator.pop(context);
                widget.onDismissed?.call();
              }

            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff7c3aed),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 4,
              shadowColor: const Color(0x887c3aed),
            ),
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          );
        }).toList(),
      ),
    );
  }

  // 9. Kids Gamification Star Meter & Curriculum Ribbon
  Widget _buildGamificationRibbon(Map<String, dynamic> gam) {
    final stars = gam['stars'] as int? ?? 0;
    final level = gam['level'] as int? ?? 1;
    final levelTitle = gam['level_title']?.toString() ?? 'Junior Explorer 🥈';
    final currentTier = gam['curriculum_tier']?.toString() ?? 'primary';
    final starsInLevel = stars % 5;
    final progress = starsInLevel / 5.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0x33f59e0b), Color(0x337c3aed)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x55f59e0b), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Rank Badge & Star Counter
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0x44f59e0b),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      levelTitle,
                      style: const TextStyle(
                        color: Color(0xfffef08a),
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Lvl $level',
                    style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              Row(
                children: [
                  const Icon(Icons.star_rounded, color: Color(0xfff59e0b), size: 18),
                  const SizedBox(width: 3),
                  Text(
                    '$stars Stars',
                    style: const TextStyle(
                      color: Color(0xfff59e0b),
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Progress bar towards next star / badge
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress == 0.0 && stars > 0 ? 1.0 : progress,
              backgroundColor: Colors.white12,
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xfff59e0b)),
              minHeight: 4,
            ),
          ),
          const SizedBox(height: 8),
          // Curriculum selector chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                const Text(
                  'Class:',
                  style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                _buildTierChip('🧸 Nursery', 'tier_nursery', currentTier == 'nursery'),
                const SizedBox(width: 6),
                _buildTierChip('🎒 Class 1-2', 'tier_primary', currentTier == 'primary'),
                const SizedBox(width: 6),
                _buildTierChip('🚀 Class 3-5', 'tier_advanced', currentTier == 'advanced'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTierChip(String label, String tierId, bool isActive) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onOptionSelected?.call(tierId, label);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xff8b5cf6) : Colors.white10,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isActive ? const Color(0xffc4b5fd) : Colors.white12,
            width: isActive ? 1.2 : 0.8,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : Colors.white60,
            fontSize: 10.5,
            fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  // 10. Dedicated Multimodal Good Habit vs Bad Habit View (Comparison + Marquee + Karaoke)
}
