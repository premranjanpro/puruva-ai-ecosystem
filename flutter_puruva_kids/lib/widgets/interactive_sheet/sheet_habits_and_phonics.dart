part of '../dynamic_interactive_bottom_sheet.dart';

extension _SheetHabitsAndPhonicsExt on _DynamicInteractiveBottomSheetState {
  Widget _buildGoodBadHabitView() {
    final goodHabit = widget.sheetData['good_habit'] as Map<String, dynamic>?;
    final badHabit = widget.sheetData['bad_habit'] as Map<String, dynamic>?;
    final marqueeItems = (widget.sheetData['marquee_ticker'] as List?)?.cast<String>() ?? [];
    final karaoke = widget.sheetData['karaoke'] as Map<String, dynamic>?;
    final superheroReward = widget.sheetData['superhero_reward']?.toString() ?? '';
    final kidRule = widget.sheetData['kid_rule']?.toString() ?? '';

    final goodText = goodHabit?['text']?.toString() ?? '';
    final goodImg = goodHabit?['image_url']?.toString() ?? '';

    final badText = badHabit?['text']?.toString() ?? '';
    final badImg = badHabit?['image_url']?.toString() ?? '';
    final whyBad = badHabit?['why_bad']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Continuous Flowing Marquee Ticker
        if (marqueeItems.isNotEmpty) ...[
          Container(
            height: 38,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0x3310b981), Color(0x338b5cf6), Color(0x33f59e0b)],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0x448b5cf6)),
            ),
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: marqueeItems.length * 6,
              itemBuilder: (ctx, idx) {
                final item = marqueeItems[idx % marqueeItems.length];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    children: [
                      Text(
                        item,
                        style: const TextStyle(
                          color: Color(0xfffef08a),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Text('•', style: TextStyle(color: Colors.white38, fontSize: 12)),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
        ],

        // 2. Side-by-Side DOs vs DONTs comparison cards
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left: DO (Green Card)
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0x1a10b981),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xff10b981), width: 1.5),
                  boxShadow: const [
                    BoxShadow(color: Color(0x2210b981), blurRadius: 10, offset: Offset(0, 3)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xff10b981),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle_rounded, color: Colors.white, size: 13),
                          SizedBox(width: 4),
                          Text(
                            'DO THIS',
                            style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (goodImg.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          goodImg,
                          height: 95,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (ctx, err, stack) => Container(
                            height: 95,
                            color: Colors.white10,
                            alignment: Alignment.center,
                            child: const Icon(Icons.thumb_up_rounded, color: Color(0xff10b981), size: 36),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      goodText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),

            // Right: DON'T (Red Card)
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0x1aef4444),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xffef4444), width: 1.5),
                  boxShadow: const [
                    BoxShadow(color: Color(0x22ef4444), blurRadius: 10, offset: Offset(0, 3)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xffef4444),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.cancel_rounded, color: Colors.white, size: 13),
                          SizedBox(width: 4),
                          Text(
                            'DON\'T DO',
                            style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (badImg.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          badImg,
                          height: 95,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (ctx, err, stack) => Container(
                            height: 95,
                            color: Colors.white10,
                            alignment: Alignment.center,
                            child: const Icon(Icons.warning_amber_rounded, color: Color(0xffef4444), size: 36),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      badText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                    if (whyBad.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        '⚠️ $whyBad',
                        style: const TextStyle(
                          color: Color(0xfffca5a5),
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // 3. Real-Time Word-by-Word Karaoke Reader
        if (_storyWords.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff2e1065), Color(0xff4c1d95)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xffc4b5fd), width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Text('🎤', style: TextStyle(fontSize: 16)),
                        const SizedBox(width: 6),
                        Text(
                          karaoke?['rhyme_title']?.toString() ?? 'Habit Karaoke Rhyme',
                          style: const TextStyle(
                            color: Color(0xfffef08a),
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    GestureDetector(
                      onTap: _toggleKaraoke,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white12,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _isKaraokePlaying ? '⏸️ Pause' : '▶️ Sing',
                          style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: List.generate(_storyWords.length, (idx) {
                    final word = _storyWords[idx];
                    final isHighlighted = idx == _karaokeWordIndex;
                    final isPast = idx < _karaokeWordIndex;

                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                      decoration: BoxDecoration(
                        color: isHighlighted
                            ? const Color(0xfff59e0b)
                            : isPast
                                ? const Color(0x33a855f7)
                                : Colors.transparent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        word,
                        style: TextStyle(
                          color: isHighlighted
                              ? Colors.black
                              : isPast
                                  ? const Color(0xffe9d5ff)
                                  : Colors.white70,
                          fontSize: isHighlighted ? 15 : 13,
                          fontWeight: isHighlighted ? FontWeight.w900 : FontWeight.w500,
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // 4. Superhero Reward & Golden Rule Footer
        if (superheroReward.isNotEmpty || kidRule.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0x26f59e0b),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0x55f59e0b)),
            ),
            child: Row(
              children: [
                const Text('🦸', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (kidRule.isNotEmpty)
                        Text(
                          'Golden Rule: $kidRule',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      if (superheroReward.isNotEmpty)
                        Text(
                          'Reward: $superheroReward',
                          style: const TextStyle(color: Color(0xfffef08a), fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // 11. Quick Topics Picker Modal (13 Kids Curriculum Topics)
  void _showAllTopicsPicker(BuildContext context) {
    HapticFeedback.selectionClick();
    final topics = [
      {'id': 'topic_music', 'icon': '🎹', 'title': 'Music / Piano', 'color': 0xfff43f5e},
      {'id': 'topic_hread', 'icon': '📖', 'title': 'Hindi Padhna', 'color': 0xffec4899},
      {'id': 'topic_eread', 'icon': '🔤', 'title': 'English Phonics', 'color': 0xff3b82f6},
      {'id': 'topic_cards', 'icon': '🦁', 'title': '15 Learning Cards', 'color': 0xff10b981},
      {'id': 'topic_habits', 'icon': '🌟', 'title': 'Good/Bad Habits', 'color': 0xff10b981},
      {'id': 'topic_varnamala', 'icon': '🕉️', 'title': 'Hindi 52 Akshar', 'color': 0xff8b5cf6},
      {'id': 'topic_alphabet', 'icon': '🔤', 'title': 'ABC Phonics', 'color': 0xff3b82f6},
      {'id': 'topic_counting', 'icon': '🔢', 'title': '1-100 Counting', 'color': 0xfff59e0b},
      {'id': 'topic_videos', 'icon': '📺', 'title': 'Cartoons & Rhymes', 'color': 0xffec4899},
      {'id': 'topic_quotes', 'icon': '☀️', 'title': '365 Kid Quotes', 'color': 0xffeab308},
      {'id': 'topic_ttt', 'icon': '🎮', 'title': 'Tic-Tac-Toe', 'color': 0xff06b6d4},
      {'id': 'topic_memory', 'icon': '🃏', 'title': 'Memory Cards', 'color': 0xffa855f7},
      {'id': 'topic_tables', 'icon': '🧮', 'title': 'Maths Tables', 'color': 0xff14b8a6},
      {'id': 'topic_story', 'icon': '📖', 'title': 'Moral Stories', 'color': 0xfff97316},
      {'id': 'topic_curiosity', 'icon': '❓', 'title': 'Kyun? Bank', 'color': 0xff6366f1},
      {'id': 'topic_riddles', 'icon': '🧩', 'title': 'Paheliyan', 'color': 0xff84cc16},
      {'id': 'topic_call_friend', 'icon': '📞', 'title': 'Delhi Friend Call', 'color': 0xffef4444},
    ];


    KidsSheetCoordinator.instance.show(
      context: context,
      sheetId: 'topic_menu_picker',
      backgroundColor: const Color(0xff161233),
      isScrollControlled: false,
      builder: (ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xff161233),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Text('🎒', style: TextStyle(fontSize: 20)),
                      SizedBox(width: 8),
                      Text(
                        'Kids Learning Topics',
                        style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(ctx),
                    child: const Icon(Icons.close, color: Colors.white54, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Select any topic to switch AI conversation immediately:',
                style: TextStyle(color: Colors.white60, fontSize: 12),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 1.15,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: topics.length,
                  itemBuilder: (ctx, i) {
                    final t = topics[i];
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        Navigator.pop(ctx);
                        widget.onOptionSelected?.call(t['id'] as String, t['title'] as String);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Color((t['color'] as int)).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Color((t['color'] as int)).withOpacity(0.5),
                            width: 1.2,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(t['icon'] as String, style: const TextStyle(fontSize: 26)),
                            const SizedBox(height: 4),
                            Text(
                              t['title'] as String,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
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

  // =========================================================================
  // 7 NEW INTERACTIVE CURRICULUM UI BUILDERS
  // =========================================================================

  // 1. Musical Instrument & Rainbow Piano View
  Widget _buildMusicalInstrumentView() {
    final instData = (widget.sheetData['instrument'] as Map<String, dynamic>?) ??
        (widget.sheetData['musical_instrument'] as Map<String, dynamic>?);
    final instName = instData?['name']?.toString() ?? widget.sheetData['title']?.toString() ?? 'Musical Instrument';
    final instIcon = instData?['icon']?.toString() ?? '🎵';
    final soundDesc = instData?['sound_desc']?.toString() ?? widget.sheetData['subtitle']?.toString() ?? '';
    final funFact = instData?['fun_fact']?.toString() ?? '';
    final rainbowKeys = ((instData?['rainbow_keys'] ?? instData?['keys']) as List?)?.cast<Map<String, dynamic>>() ?? [];
    final availableInstruments = ((instData?['available_instruments'] ?? widget.sheetData['actions']) as List?)?.cast<Map<String, dynamic>>() ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Instrument Header Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xff2d124d), Color(0xff1a103c)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xffa855f7).withOpacity(0.35)),
          ),
          child: Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xff8b5cf6), Color(0xffec4899)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: Text(instIcon, style: const TextStyle(fontSize: 30)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      instName,
                      style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      soundDesc,
                      style: const TextStyle(color: Color(0xffc084fc), fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (funFact.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xfff59e0b).withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xfff59e0b).withOpacity(0.3)),
            ),
            child: Row(
              children: [
                const Text('💡', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    funFact,
                    style: const TextStyle(color: Color(0xfffef08a), fontSize: 11.5, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),

        // Available Instruments Selector Pills
        if (availableInstruments.isNotEmpty) ...[
          const Text(
            'CHOOSE INSTRUMENT 🎸',
            style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.7),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: availableInstruments.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, idx) {
                final inst = availableInstruments[idx];
                final id = inst['id']?.toString() ?? '';
                final name = inst['name']?.toString() ?? '';
                final icon = inst['icon']?.toString() ?? '🎵';
                final isCurrent = instName.toLowerCase().contains(name.toLowerCase());
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    _triggerSfx('note_chime');
                    widget.onOptionSelected?.call('inst_$id', 'Play $name');
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isCurrent ? const Color(0xff8b5cf6) : const Color(0xff221b44),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isCurrent ? const Color(0xffc084fc) : Colors.white12,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(icon, style: const TextStyle(fontSize: 14)),
                        const SizedBox(width: 5),
                        Text(
                          name,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Rainbow Keys Piano / Keypad
        const Text(
          'RAINBOW PIANO KEYS 🎹 (Tap to Play)',
          style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.7),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xff0d091f),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white12),
          ),
          child: Row(
            children: rainbowKeys.map((k) {
              final note = k['eng']?.toString() ?? k['note']?.toString() ?? '';
              final swar = k['swar']?.toString() ?? k['note']?.toString() ?? '';
              final colorHex = k['color']?.toString() ?? '#ec4899';
              final color = Color(int.tryParse(colorHex.replaceFirst('#', '0xff')) ?? 0xff8b5cf6);

              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    _triggerSfx('note_chime');
                    widget.onOptionSelected?.call('note_$note', '$swar ($note)');
                  },
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    height: 105,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          color.withOpacity(0.95),
                          color.withOpacity(0.65),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: [
                        BoxShadow(
                          color: color.withOpacity(0.4),
                          blurRadius: 6,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          swar,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                            shadows: [Shadow(color: Colors.black45, blurRadius: 4)],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          note,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // 2. Hindi Reading Engine View (Letter Blocks Breakdown)
  Widget _buildHindiReadingView() {
    final hData = widget.sheetData['hindi_reading'] as Map<String, dynamic>?;
    final word = hData?['word']?.toString() ?? '';
    final meaning = hData?['meaning']?.toString() ?? '';
    final level = hData?['level']?.toString() ?? '';
    final letters = (hData?['letters'] as List?)?.cast<String>() ?? [];
    final sentence = hData?['sentence']?.toString() ?? '';
    final imgUrl = hData?['image_url']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (imgUrl.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.network(
              imgUrl,
              height: 160,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Letters breakdown: [ क ] + [ म ] + [ ल ] = [ कमल ]
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff1e123a), Color(0xff2d174d)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xffec4899).withOpacity(0.4)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                ...letters.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final char = entry.value;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xffec4899), Color(0xfff59e0b)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: const [
                            BoxShadow(color: Color(0x66ec4899), blurRadius: 8, offset: Offset(0, 3)),
                          ],
                        ),
                        child: Text(
                          char,
                          style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900),
                        ),
                      ),
                      if (idx < letters.length - 1)
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: Text('+', style: TextStyle(color: Color(0xffc084fc), fontSize: 22, fontWeight: FontWeight.bold)),
                        ),
                    ],
                  );
                }),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text('=', style: TextStyle(color: Color(0xffc084fc), fontSize: 22, fontWeight: FontWeight.bold)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xff10b981), Color(0xff3b82f6)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: const [
                      BoxShadow(color: Color(0x6610b981), blurRadius: 8, offset: Offset(0, 3)),
                    ],
                  ),
                  child: Text(
                    word,
                    style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 14),

        // Meaning & Level Badge
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (meaning.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white10,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('💡 $meaning', style: const TextStyle(color: Color(0xffe2e8f0), fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            if (level.isNotEmpty) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xff8b5cf6).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('🎯 $level', style: const TextStyle(color: Color(0xffc084fc), fontSize: 11, fontWeight: FontWeight.w700)),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),

        // Example Sentence
        if (sentence.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xff1a1538),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white10),
            ),
            child: Text(
              '📖 "$sentence"',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500, height: 1.4),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Action Buttons
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  widget.onOptionSelected?.call('hread_listen', 'सुनो: $word');
                },
                icon: const Text('🔊', style: TextStyle(fontSize: 16)),
                label: const Text('सुनो और बोलो', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff3b82f6),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  _triggerSfx('match_chime');
                  widget.onOptionSelected?.call('hread_next', 'अगला शब्द');
                },
                icon: const Text('⭐', style: TextStyle(fontSize: 16)),
                label: const Text('अगला शब्द', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff10b981),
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

  // 3. English Phonics Reading Engine View (CVC Blocks)
  Widget _buildEnglishPhonicsView() {
    final eData = widget.sheetData['english_phonics'] as Map<String, dynamic>?;
    final word = eData?['word']?.toString() ?? '';
    final phonetic = eData?['phonetic']?.toString() ?? '';
    final letters = (eData?['letters'] as List?)?.cast<String>() ?? [];
    final vowelGroup = eData?['vowel_group']?.toString() ?? '';
    final sentence = eData?['sentence']?.toString() ?? '';
    final meaning = eData?['meaning']?.toString() ?? '';
    final imgUrl = eData?['image_url']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (imgUrl.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.network(
              imgUrl,
              height: 160,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Phonics Chunky Blocks: [ C ] [ A ] [ T ]
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff181033), Color(0xff29184d)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xff3b82f6).withOpacity(0.4)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: letters.map((char) {
                  final isLongWord = letters.length > 5;
                  return Container(
                    margin: EdgeInsets.symmetric(horizontal: isLongWord ? 3 : 5),
                    padding: EdgeInsets.symmetric(horizontal: isLongWord ? 11 : 16, vertical: isLongWord ? 7 : 10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xff3b82f6), Color(0xff8b5cf6)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [
                        BoxShadow(color: Color(0x663b82f6), blurRadius: 6, offset: Offset(0, 2)),
                      ],
                    ),
                    child: Text(
                      char,
                      style: TextStyle(color: Colors.white, fontSize: isLongWord ? 21 : 27, fontWeight: FontWeight.w900),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Phonetic Pronunciation & Vowel Group
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (phonetic.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xff10b981).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xff10b981).withOpacity(0.4)),
                  ),
                  child: Text('🗣️ /$phonetic/', style: const TextStyle(color: Color(0xff34d399), fontSize: 13, fontWeight: FontWeight.bold)),
                ),
              if (vowelGroup.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('🔤 $vowelGroup', style: const TextStyle(color: Color(0xffcbd5e1), fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ],
              if (meaning.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white10,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('💡 $meaning', style: const TextStyle(color: Color(0xfffef08a), fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Sentence Example
        if (sentence.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xff1a1538),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white10),
            ),
            child: Text(
              '📘 "$sentence"',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500, height: 1.4),
            ),
          ),
          const SizedBox(height: 14),
        ],

        // Action Buttons: Listen & Repeat + Next Word
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  widget.onOptionSelected?.call('eread_listen', 'Repeat: $word');
                },
                icon: const Text('🔊', style: TextStyle(fontSize: 16)),
                label: const Text('Listen & Repeat', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff3b82f6),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  _triggerSfx('match_chime');
                  widget.onOptionSelected?.call('eread_next', 'Next Phonics Word');
                },
                icon: const Text('⭐', style: TextStyle(fontSize: 16)),
                label: const Text('Next Word ⭐', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff10b981),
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

  // 4. Multi-Scene Visual Story View
  Widget _buildMultiSceneStoryView() {
    final sData = widget.sheetData['story_scene'] as Map<String, dynamic>?;
    final sceneNum = (sData?['scene_num'] as num?)?.toInt() ?? (sData?['current_scene_num'] as num?)?.toInt() ?? 1;
    final totalScenes = (sData?['total_scenes'] as num?)?.toInt() ?? 1;
    final sceneTitle = sData?['scene_title']?.toString() ?? '';
    final text = sData?['text']?.toString() ?? '';
    final imgUrl = _resolveSheetImgUrl(sData?['image_url']?.toString() ?? '');
    final moral = sData?['moral']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Scene Stepper & Badge (Expanded + Wrap prevents overflow)
        Row(
          children: [
            Expanded(
              child: Text(
                'SCENE $sceneNum OF $totalScenes${sceneTitle.isNotEmpty ? ': $sceneTitle' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xffc084fc), fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 0.4),
              ),
            ),
            const SizedBox(width: 6),
            Wrap(
              spacing: 3,
              runSpacing: 3,
              children: List.generate(totalScenes.clamp(1, 10), (idx) {
                final isCurrent = idx + 1 == sceneNum;
                final isPassed = idx + 1 < sceneNum;
                return Container(
                  width: isCurrent ? 14 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: isCurrent
                        ? const Color(0xffec4899)
                        : (isPassed ? const Color(0xff10b981) : Colors.white24),
                    borderRadius: BorderRadius.circular(4),
                  ),
                );
              }),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Scene Dynamic Illustration
        if (imgUrl.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              children: [
                Image.network(
                  imgUrl,
                  height: 185,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 160,
                    color: const Color(0xff1f1738),
                    alignment: Alignment.center,
                    child: const Icon(Icons.auto_stories_rounded, color: Colors.white24, size: 48),
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('Scene $sceneNum', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Story Narration Text / Karaoke
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xff191333),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white12),
          ),
          child: _storyWords.isNotEmpty
              ? Wrap(
                  spacing: 4,
                  runSpacing: 5,
                  children: _storyWords.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final word = entry.value;
                    final isHighlighted = idx <= _karaokeWordIndex;
                    final isCurrentWord = idx == _karaokeWordIndex;

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: isCurrentWord
                            ? const Color(0xffec4899)
                            : (isHighlighted ? const Color(0x33a855f7) : Colors.transparent),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        word,
                        style: TextStyle(
                          color: isCurrentWord
                              ? Colors.white
                              : (isHighlighted ? const Color(0xfffef08a) : Colors.white70),
                          fontSize: 14,
                          fontWeight: isCurrentWord ? FontWeight.w900 : FontWeight.w500,
                          height: 1.3,
                        ),
                      ),
                    );
                  }).toList(),
                )
              : Text(
                  text,
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500, height: 1.4),
                ),
        ),
        const SizedBox(height: 10),

        // Moral Box (if available in final scene)
        if (moral.isNotEmpty && sceneNum == totalScenes) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff451a03), Color(0xff78350f)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xfff59e0b).withOpacity(0.5)),
            ),
            child: Row(
              children: [
                const Text('🌟', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'सीख (Moral): $moral',
                    style: const TextStyle(color: Color(0xfffef08a), fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Scene Navigation Buttons
        Row(
          children: [
            if (sceneNum > 1) ...[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    widget.onOptionSelected?.call('story_prev_scene', 'Previous Scene');
                  },
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: const Text('पिछला दृश्य', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: const BorderSide(color: Colors.white24),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  if (sceneNum < totalScenes) {
                    widget.onOptionSelected?.call('story_next_scene', 'Next Scene');
                  } else {
                    _triggerSfx('celebration_fanfare');
                    widget.onOptionSelected?.call('topic_stories', 'Ek Aur Kahani');
                  }
                },
                icon: Icon(sceneNum < totalScenes ? Icons.arrow_forward_rounded : Icons.star_rounded, size: 18),
                label: Text(
                  sceneNum < totalScenes ? 'अगला दृश्य ➡️' : 'एक और कहानी ⭐',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: sceneNum < totalScenes ? const Color(0xff8b5cf6) : const Color(0xfff59e0b),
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

  // 5. 15-Category Interactive Learning Card View (Seen vs Eaten questions)
  Widget _buildInteractiveLearningCardView() {
    final cData = widget.sheetData['learning_card'] as Map<String, dynamic>?;
    final english = cData?['english']?.toString() ?? '';
    final category = cData?['category']?.toString() ?? 'General';
    final qType = cData?['question_type']?.toString() ?? 'seen';
    final qText = cData?['interactive_question']?.toString() ?? 'क्या आपने इसे देखा है?';
    final imgUrl = cData?['image_url']?.toString() ?? '';
    final whereFound = cData?['where_found']?.toString() ?? '';
    final tasteHealth = cData?['taste_or_health']?.toString() ?? '';
    final funFact = cData?['fun_fact']?.toString() ?? '';
    final caution = cData?['caution']?.toString() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Category Chip
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xffec4899).withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xffec4899).withOpacity(0.4)),
              ),
              child: Text(
                category.replaceAll('_', ' ').toUpperCase(),
                style: const TextStyle(color: Color(0xfff472b6), fontSize: 11, fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              english,
              style: const TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Main Image Card
        if (imgUrl.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.network(
              imgUrl,
              height: 180,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                height: 160,
                color: const Color(0xff1b1433),
                alignment: Alignment.center,
                child: const Icon(Icons.image_rounded, color: Colors.white24, size: 48),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Interactive Question Prompt Bubble
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xff2d174d), Color(0xff1c1236)],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xffa855f7).withOpacity(0.4)),
          ),
          child: Column(
            children: [
              Text(
                qText,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        _triggerSfx('match_chime');
                        widget.onOptionSelected?.call(
                          qType == 'eaten' ? 'eaten_yes' : 'seen_yes',
                          qType == 'eaten' ? 'हाँ, खाया है!' : 'हाँ, देखा है!',
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xff10b981),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      child: Text(
                        qType == 'eaten' ? '😋 हाँ, खाया है!' : '👀 हाँ, देखा है!',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        widget.onOptionSelected?.call(
                          qType == 'eaten' ? 'eaten_no' : 'seen_no',
                          qType == 'eaten' ? 'नहीं खाया' : 'नहीं देखा',
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xff334155),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      child: Text(
                        qType == 'eaten' ? '🍽️ नहीं खाया' : '❌ नहीं देखा',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Caution Alert (for snakes / sharp / unhealthy items)
        if (caution.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xffef4444).withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xffef4444).withOpacity(0.4)),
            ),
            child: Row(
              children: [
                const Text('⚠️', style: TextStyle(fontSize: 16)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    caution,
                    style: const TextStyle(color: Color(0xfffca5a5), fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],

        // Details Pills (Where found / Taste / Fun fact)
        if (whereFound.isNotEmpty || tasteHealth.isNotEmpty || funFact.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.04),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (whereFound.isNotEmpty)
                  Text('📍 Kahan milta hai: $whereFound', style: const TextStyle(color: Color(0xffcbd5e1), fontSize: 12, fontWeight: FontWeight.w500)),
                if (tasteHealth.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('🥗 Swad aur Sehat: $tasteHealth', style: const TextStyle(color: Color(0xff86efac), fontSize: 12, fontWeight: FontWeight.w500)),
                ],
                if (funFact.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('💡 Mazedaar Baat: $funFact', style: const TextStyle(color: Color(0xfffef08a), fontSize: 12, fontWeight: FontWeight.w500)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Next Card Action Button
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () {
              HapticFeedback.lightImpact();
              widget.onOptionSelected?.call('card_next', 'अगला कार्ड');
            },
            icon: const Text('🃏', style: TextStyle(fontSize: 16)),
            label: const Text('अगला कार्ड (Next Card)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff8b5cf6),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
      ],
    );
  }

  // 6. Camera Viewfinder Capture Photo View
}
