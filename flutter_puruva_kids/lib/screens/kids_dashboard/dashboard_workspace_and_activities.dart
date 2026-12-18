part of '../kids_interactive_dashboard_screen.dart';

extension _DashboardWorkspaceAndActivitiesExt on _KidsInteractiveDashboardScreenState {
  void _onPromptStartersTapped(Map<String, dynamic> prompt) {
    HapticFeedback.mediumImpact();
    final apiRes = prompt['api_resource'] as Map<String, dynamic>?;
    if (apiRes != null) {
      final type = (apiRes['resource_type'] ?? 'question').toString();
      final cat = (apiRes['category'] ?? 'GK').toString();
      final cls = (apiRes['class_level'] ?? 'Class 1').toString();
      final ageMin = apiRes['age_min'] ?? 4;
      final ageMax = apiRes['age_max'] ?? 10;
      final badge = '$cat • $cls • Age $ageMin-$ageMax';

      if (type == 'story') {
        final storyText = (apiRes['story_content'] ?? apiRes['prompt_text'] ?? '').toString();
        final moral = (apiRes['moral_text'] ?? '').toString();
        List<Map<String, dynamic>> storyScreens = [];
        try {
          final rawScreens = apiRes['screens_json'];
          if (rawScreens is List) {
            storyScreens = rawScreens.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          } else if (rawScreens is String && rawScreens.trim().startsWith('[')) {
            final parsed = jsonDecode(rawScreens) as List;
            storyScreens = parsed.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          }
        } catch (_) {}
        final firstLine = storyScreens.isNotEmpty
            ? (storyScreens[0]['text']?.toString() ?? storyText)
            : storyText;
        _applyState(() {
          _activeQuizQuestionData = null;
          _activeInteractiveSheetData = {
            'sheet_id': 'story_${apiRes['id']}',
            'component': 'story',
            'title': (apiRes['title'] ?? 'Story').toString(),
            'badge': badge.toUpperCase(),
            'story': {
              'title': (apiRes['title'] ?? '').toString(),
              'body': storyText,
              'text': firstLine,
              'moral': moral,
              'image_url': (apiRes['image_url'] ?? '').toString(),
              'screens': storyScreens,
            },
            'dialogue': firstLine,
          };
          _liveSubtitle = firstLine;
          _updateKaraokeWords(firstLine);
        });
        _speakText(firstLine);
        return;
      }

      // Handle Admin-managed Image Puzzles (4-Slide Order Puzzle & Photo Slice Jigsaw)
      if (type == 'puzzle') {
        Map<String, dynamic> puzCfg = {};
        try {
          final rawCfg = apiRes['puzzle_config_json'];
          if (rawCfg is Map) {
            puzCfg = Map<String, dynamic>.from(rawCfg);
          } else if (rawCfg is String && rawCfg.trim().startsWith('{')) {
            puzCfg = Map<String, dynamic>.from(jsonDecode(rawCfg) as Map);
          }
        } catch (_) {}
        final mode = puzCfg['mode']?.toString() ?? '';
        final rawSlides = (puzCfg['slides'] as List?) ?? [];
        if (mode == 'slide_order' && rawSlides.length >= 2) {
          final slides = rawSlides.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          final shuffled = List<Map<String, dynamic>>.from(slides);
          if (shuffled.length > 1) {
            shuffled.shuffle();
            bool alreadySorted = true;
            for (int i = 0; i < shuffled.length; i++) {
              if ((shuffled[i]['order'] as num?)?.toInt() != i + 1) {
                alreadySorted = false;
                break;
              }
            }
            if (alreadySorted) {
              final tmp = shuffled[0];
              shuffled[0] = shuffled[1];
              shuffled[1] = tmp;
            }
          }
          final promptText = (apiRes['prompt_text'] ?? apiRes['title'] ?? '').toString();
          _applyState(() {
            _activeQuizQuestionData = null;
            _activeInteractiveSheetData = {
              'sheet_id': 'slide_puzzle_${apiRes['id']}',
              'component': 'slide_order_puzzle',
              'title': (apiRes['title'] ?? '4-Slide Order Puzzle').toString(),
              'subtitle': promptText,
              'badge': 'SLIDE PUZZLE 🧩',
              'slide_puzzle': {
                'id': apiRes['id'],
                'title': (apiRes['title'] ?? '').toString(),
                'hint': (apiRes['hint_text'] ?? '').toString(),
                'explanation': (apiRes['explanation'] ?? 'Shabash! Bilkul sahi order!').toString(),
                'reward_stars': (apiRes['reward_stars'] as num?)?.toInt() ?? 5,
                'slides': shuffled,
                'is_solved': false,
              },
            };
            _liveSubtitle = promptText;
            _updateKaraokeWords(promptText);
          });
          _speakText(promptText);
          return;
        }
        if (mode == 'jigsaw_grid' && (apiRes['image_url']?.toString().isNotEmpty ?? false)) {
          final rows = (puzCfg['rows'] as num?)?.toInt() ?? 2;
          final cols = (puzCfg['cols'] as num?)?.toInt() ?? 2;
          final tiles = <Map<String, dynamic>>[];
          for (int r = 0; r < rows; r++) {
            for (int c = 0; c < cols; c++) {
              final id = r * cols + c;
              tiles.add({'id': id, 'correct_pos': id, 'current_pos': id, 'row': r, 'col': c, 'total_rows': rows, 'total_cols': cols});
            }
          }
          tiles.shuffle();
          if (tiles.length > 1 && tiles[0]['id'] == 0) {
            final t = tiles[0];
            tiles[0] = tiles[1];
            tiles[1] = t;
          }
          final promptText = (apiRes['prompt_text'] ?? apiRes['title'] ?? '').toString();
          _applyState(() {
            _activeQuizQuestionData = null;
            _activeInteractiveSheetData = {
              'sheet_id': 'jigsaw_${apiRes['id']}',
              'component': 'jigsaw_puzzle',
              'title': (apiRes['title'] ?? 'Photo Jigsaw').toString(),
              'subtitle': promptText,
              'badge': 'JIGSAW PUZZLE 🧩',
              'puzzle': {
                'id': apiRes['id'],
                'name_hindi': (apiRes['title'] ?? 'Puzzle').toString(),
                'name_english': (apiRes['category'] ?? 'Puzzle').toString(),
                'spelling': '',
                'image_url': apiRes['image_url'].toString(),
                'fact': (apiRes['explanation'] ?? 'Shabash!').toString(),
                'rows': rows,
                'cols': cols,
                'tiles': tiles,
                'is_solved': false,
              },
            };
            _liveSubtitle = promptText;
            _updateKaraokeWords(promptText);
          });
          _speakText(promptText);
          return;
        }
      }

      final opts = KidsContentSyncService.parseJsonStringList(apiRes['options_json']);
      final optImgs = KidsContentSyncService.parseJsonStringList(apiRes['option_images_json']);
      final questionText = (apiRes['prompt_text'] ?? apiRes['title'] ?? '').toString();
      final exp = (apiRes['explanation'] ?? apiRes['hint_text'] ?? 'Shabash!').toString();
      _applyState(() {
        _activeInteractiveSheetData = null;
        _activeQuizQuestionData = {
          'id': apiRes['id'],
          'title': (apiRes['title'] ?? '').toString(),
          'question': questionText,
          'options': opts.isNotEmpty ? opts : ['Yes', 'No'],
          'option_images': optImgs.map((u) => u.startsWith('/') ? '${ApiClient.baseUrl}$u' : u).toList(),
          'correct_index': (apiRes['correct_index'] as num?)?.toInt() ?? 0,
          'explanation': exp,
          'stars': (apiRes['reward_stars'] as num?)?.toInt() ?? 3,
          'badge': badge,
          'image_url': (() {
            final u = (apiRes['image_url'] ?? '').toString();
            return u.startsWith('/') ? '${ApiClient.baseUrl}$u' : u;
          })(),
        };
        _liveSubtitle = questionText;
        _updateKaraokeWords(questionText);
      });
      _speakText(questionText);
      return;
    }

    final topicKey = prompt['topicKey'] as String? ?? 'topic_curiosity';
    final title = prompt['title'] as String? ?? '';
    final explanation = prompt['explanation'] as String? ?? '';

    // If it's a specific game/story activity that has an interactive engine, launch it!
    if (topicKey == 'tic_tac_toe' || topicKey == 'memory_match' || topicKey == 'topic_story') {
      _sendTopicPrompt(topicKey, title);
      return;
    }

    // Rich Curiosity Explanation Card (Detailed, visual & child-friendly)
    final sheetId = 'curiosity_${prompt['id'] ?? DateTime.now().millisecondsSinceEpoch}';
    _applyState(() {
      _selectedCategory = 'AI Mode';
      _currentActivityId = 'ai_mode';
      _activeInteractiveSheetData = {
        'sheet_id': sheetId,
        'component': 'media_card',
        'title': title,
        'subtitle': '💡 ${prompt['short_answer'] ?? ''}',
        'badge': 'PURUVA GYAN 🌟',
        'auto_dismiss_seconds': 0, // Stays open so child can explore comfortably
        'media': {
          'image_url': prompt['image_url'] ?? '',
          'caption': prompt['fun_fact'] ?? '',
          'aspect_ratio': 1.4,
        },
        'quick_facts': [
          prompt['point1'] ?? '',
          prompt['point2'] ?? '',
        ],
      };
      _activeQuizQuestionData = null;
      _liveSubtitle = explanation;
      _updateKaraokeWords(explanation);
    });

    _persistDashboardTimelineEvent(
      sender: 'ai',
      msgType: 'bottom_sheet',
      content: title.isNotEmpty ? title : 'Curiosity Card',
      payload: _activeInteractiveSheetData,
      agentTask: 'dashboard_curiosity_sheet',
      toolName: 'media_card',
    );

    // Speak aloud (via LiveKit remote agent or fallback TTS)
    _speakText(explanation);

    // Send data channel event to LiveKit AI agent so it speaks the detailed explanation over WebRTC
    try {
      final payload = jsonEncode({
        'type': 'topic_request',
        'topic': 'topic_curiosity',
        'title': title,
        'question': title,
        'explanation': explanation,
        'speech': explanation,
      });
      _room?.localParticipant?.publishData(utf8.encode(payload), reliable: true);
    } catch (_) {}
  }

  // ==========================================
  // STATE 3: Full Kid-Friendly Menu Workspace
  // ==========================================
  Widget _buildMenuWorkspace() {
    return Container(
      key: const ValueKey('menu_view'),
      color: const Color(0xff0e0b20),
      child: Column(
        children: [
          // Menu Top Tab Switcher (leaves room on right for Back pill)
          Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 62, 8),
            decoration: BoxDecoration(
              color: const Color(0xff15112f),
              border: Border(bottom: BorderSide(color: Colors.white.withOpacity(0.08))),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildMenuTabButton(0, '🎮 Activities', const Color(0xffec4899)),
                  _buildMenuTabButton(1, '📞 Buddy Call', const Color(0xff3b82f6)),
                  _buildMenuTabButton(2, '👥 Friends', const Color(0xff10b981)),
                  _buildMenuTabButton(3, '📊 Reports', const Color(0xfff59e0b)),
                  _buildMenuTabButton(4, '👤 Profile', const Color(0xff8b5cf6)),
                ],
              ),
            ),
          ),

          // Menu Body Content based on selected tab
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: _buildMenuTabContent(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuTabButton(int index, String label, Color accentColor) {
    final isSelected = _selectedMenuTab == index;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        if (index == 4) {
          _promptParentMathUnlock(context);
        } else {
          _applyState(() => _selectedMenuTab = index);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        margin: const EdgeInsets.only(right: 8),
        decoration: BoxDecoration(
          color: isSelected ? accentColor.withOpacity(0.22) : Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? accentColor : Colors.white.withOpacity(0.1),
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.white60,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildMenuTabContent() {
    switch (_selectedMenuTab) {
      case 0:
        return _buildActivitiesTab();
      case 1:
        return _buildCallTab();
      case 2:
        return _buildFriendsTab();
      case 3:
        return _buildReportsTab();
      case 4:
        return _buildProfileTab();
      default:
        return _buildActivitiesTab();
    }
  }

  void _startRandomActivity(String activityId, String activityTitle) {
    HapticFeedback.mediumImpact();

    // Rich question & learning pools for all 6 categories
    final Map<String, List<Map<String, dynamic>>> activityPools = {
      'topic_abcd': [
        {
          'component': 'english_phonics',
          'title': '🔤 Phonics: A for APPLE',
          'subtitle': 'A for Apple! Listen and repeat after me!',
          'dialogue': 'Repeat after me! A for Apple! A - P - P - L - E, Apple! Can you say Apple?',
          'badge': 'PHONICS & PRONUNCIATION',
          'english_phonics': {
            'word': 'APPLE',
            'phonetic': 'æp.əl',
            'letters': ['A', 'P', 'P', 'L', 'E'],
            'vowel_group': 'Letter A • /æ/',
            'meaning': 'Apple (सेब)',
            'sentence': 'An apple a day keeps the doctor away!',
            'image_url': 'https://images.unsplash.com/photo-1560806887-1e4cd0b6cbd6?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🔤 Phonics: B for BALL',
          'subtitle': 'B for Ball! Ba-ba-ball! Repeat after me!',
          'dialogue': 'Repeat after me! B for Ball! B - A - L - L, Ball! Ba, ba, Ball!',
          'badge': 'PHONICS & PRONUNCIATION',
          'english_phonics': {
            'word': 'BALL',
            'phonetic': 'bɔːl',
            'letters': ['B', 'A', 'L', 'L'],
            'vowel_group': 'Letter B • /b/',
            'meaning': 'Ball (गेंद)',
            'sentence': 'Bounce the colorful red ball high in the air!',
            'image_url': 'https://images.unsplash.com/photo-1575361204480-aadea25e6e68?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🔤 Phonics: C for CAT',
          'subtitle': 'C for Cat! Ka-ka-cat! Say Meow!',
          'dialogue': 'Repeat after me! C for Cat! C - A - T, Cat! Meow, meow, Cat!',
          'badge': 'PHONICS & PRONUNCIATION',
          'english_phonics': {
            'word': 'CAT',
            'phonetic': 'kæt',
            'letters': ['C', 'A', 'T'],
            'vowel_group': 'Letter C • /k/',
            'meaning': 'Cat (बिल्ली)',
            'sentence': 'The cute cat drinks warm milk and purrs softly.',
            'image_url': 'https://images.unsplash.com/photo-1514888286974-6c03e2ca1dba?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🔤 Phonics: D for DOG',
          'subtitle': 'D for Dog! Da-da-dog! Say Woof!',
          'dialogue': 'Repeat after me! D for Dog! D - O - G, Dog! Woof woof, Dog!',
          'badge': 'PHONICS & PRONUNCIATION',
          'english_phonics': {
            'word': 'DOG',
            'phonetic': 'dɒɡ',
            'letters': ['D', 'O', 'G'],
            'vowel_group': 'Letter D • /d/',
            'meaning': 'Dog (कुत्ता)',
            'sentence': 'The playful puppy wags its tail happily!',
            'image_url': 'https://images.unsplash.com/photo-1543466835-00a7907e9de1?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🔤 Phonics: E for ELEPHANT',
          'subtitle': 'E for Elephant! Say Elephant!',
          'dialogue': 'Repeat after me! E for Elephant! E - L - E - P - H - A - N - T, Elephant!',
          'badge': 'PHONICS & PRONUNCIATION',
          'english_phonics': {
            'word': 'ELEPHANT',
            'phonetic': 'ɛl.ɪ.fənt',
            'letters': ['E', 'L', 'E', 'P', 'H', 'A', 'N', 'T'],
            'vowel_group': 'Letter E • /ɛ/',
            'meaning': 'Elephant (हाथी)',
            'sentence': 'The big elephant sprays cool water with its long trunk.',
            'image_url': 'https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🔤 Phonics: M for MANGO',
          'subtitle': 'M for Mango! Ma-ma-mango! King of fruits!',
          'dialogue': 'Repeat after me! M for Mango! M - A - N - G - O, Mango! Yummy sweet mango!',
          'badge': 'PHONICS & PRONUNCIATION',
          'english_phonics': {
            'word': 'MANGO',
            'phonetic': 'mæŋ.ɡoʊ',
            'letters': ['M', 'A', 'N', 'G', 'O'],
            'vowel_group': 'Letter M • /m/',
            'meaning': 'Mango (आम)',
            'sentence': 'Sweet and juicy mango is the delicious king of fruits!',
            'image_url': 'https://images.unsplash.com/photo-1553279768-865429fa0078?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🔤 Phonics: S for SUN',
          'subtitle': 'S for Sun! Sa-sa-sun! Shining bright!',
          'dialogue': 'Repeat after me! S for Sun! S - U - N, Sun! Bright shining Sun!',
          'badge': 'PHONICS & PRONUNCIATION',
          'english_phonics': {
            'word': 'SUN',
            'phonetic': 'sʌn',
            'letters': ['S', 'U', 'N'],
            'vowel_group': 'Letter S • /s/',
            'meaning': 'Sun (सूरज)',
            'sentence': 'The bright morning sun gives warmth and energy to Earth.',
            'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/83/The_Sun_in_white_light.jpg/960px-The_Sun_in_white_light.jpg',
          },
        },
      ],
      'topic_hindi': [
        {
          'component': 'hindi_reading',
          'title': '📖 हिंदी उच्चारण: कमल (Ka-Ma-La)',
          'subtitle': 'क से कमल! मेरे साथ बोलो: क + म + ल = कमल',
          'dialogue': 'मेरे साथ बोलो: क... म... ल... कमल! क से कमल हमारा राष्ट्रीय फूल है!',
          'badge': 'HINDI VARNAMALA & PRONUNCIATION',
          'hindi_reading': {
            'word': 'कमल',
            'letters': ['क', 'म', 'ल'],
            'meaning': 'Lotus (कमल का फूल)',
            'level': 'वर्णमाला उच्चारण • Level 1',
            'sentence': 'कमल कीचड़ में खिलकर भी सबसे सुंदर और पवित्र दिखता है।',
            'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/e/ed/Sacred_lotus_Nelumbo_nucifera.jpg/960px-Sacred_lotus_Nelumbo_nucifera.jpg',
          },
        },
        {
          'component': 'hindi_reading',
          'title': '📖 हिंदी उच्चारण: कबूतर (Ka-Boo-Ta-Ra)',
          'subtitle': 'क से कबूतर! मेरे साथ बोलो: क + बू + त + र = कबूतर',
          'dialogue': 'मेरे साथ बोलो: क... बू... त... र... कबूतर! गुटर-गूँ करता कबूतर!',
          'badge': 'HINDI VARNAMALA & PRONUNCIATION',
          'hindi_reading': {
            'word': 'कबूतर',
            'letters': ['क', 'बू', 'त', 'र'],
            'meaning': 'Pigeon (कबूतर पक्षी)',
            'level': 'वर्णमाला उच्चारण • Level 1',
            'sentence': 'नीले आसमान में कबूतर गुटर-गूँ करके दाना चुगता है।',
            'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/1/10/Columba_livia_%28Rock_Dove%2C_wild%29%2C_Duncansby_Head%2C_Caithness%2C_Scotland_1.jpg/960px-Columba_livia_%28Rock_Dove%2C_wild%29%2C_Duncansby_Head%2C_Caithness%2C_Scotland_1.jpg',
          },
        },
        {
          'component': 'hindi_reading',
          'title': '📖 हिंदी उच्चारण: खरगोश (Khar-Gosh)',
          'subtitle': 'ख से खरगोश! मेरे साथ बोलो: ख + र + गो + श = खरगोश',
          'dialogue': 'मेरे साथ बोलो: ख... र... गो... श... खरगोश! प्यारा नन्हा खरगोश!',
          'badge': 'HINDI VARNAMALA & PRONUNCIATION',
          'hindi_reading': {
            'word': 'खरगोश',
            'letters': ['ख', 'र', 'गो', 'श'],
            'meaning': 'Rabbit (प्यारा खरगोश)',
            'level': 'वर्णमाला उच्चारण • Level 1',
            'sentence': 'सफेद खरगोश हरी घास और लाल मीठी गाजर कुतर-कुतर कर खाता है।',
            'image_url': 'https://images.unsplash.com/photo-1585110396000-c9ffd4e4b308?w=600',
          },
        },
        {
          'component': 'hindi_reading',
          'title': '📖 हिंदी उच्चारण: गमला (Gam-La)',
          'subtitle': 'ग से गमला! मेरे साथ बोलो: ग + म + ला = गमला',
          'dialogue': 'मेरे साथ बोलो: ग... म... ला... गमला! गमले में सुंदर पौधे लगाओ!',
          'badge': 'HINDI VARNAMALA & PRONUNCIATION',
          'hindi_reading': {
            'word': 'गमला',
            'letters': ['ग', 'म', 'ला'],
            'meaning': 'Flower Pot (फूलों का गमला)',
            'level': 'वर्णमाला उच्चारण • Level 1',
            'sentence': 'गमले में लगे पौधों को रोज पानी देने से सुंदर फूल खिलते हैं।',
            'image_url': 'https://images.unsplash.com/photo-1485955900006-10f4d324d411?w=600',
          },
        },
        {
          'component': 'hindi_reading',
          'title': '📖 हिंदी उच्चारण: घर (Ghar)',
          'subtitle': 'घ से घर! मेरे साथ बोलो: घ + र = घर',
          'dialogue': 'मेरे साथ बोलो: घ... र... घर! हमारा प्यारा और सुंदर घर!',
          'badge': 'HINDI VARNAMALA & PRONUNCIATION',
          'hindi_reading': {
            'word': 'घर',
            'letters': ['घ', 'र'],
            'meaning': 'Home (प्यारा घर)',
            'level': 'वर्णमाला उच्चारण • Level 1',
            'sentence': 'हमारा घर प्यार और खुशियों से भरा एक प्यारा आशियाना है।',
            'image_url': 'https://images.unsplash.com/photo-1518780664697-55e3ad937233?w=600',
          },
        },
        {
          'component': 'hindi_reading',
          'title': '📖 हिंदी उच्चारण: मछली (Machh-Li)',
          'subtitle': 'म से मछली! मेरे साथ बोलो: म + छ + ली = मछली',
          'dialogue': 'मेरे साथ बोलो: म... छ... ली... मछली! मछली जल की रानी है!',
          'badge': 'HINDI VARNAMALA & PRONUNCIATION',
          'hindi_reading': {
            'word': 'मछली',
            'letters': ['म', 'छ', 'ली'],
            'meaning': 'Fish (जल की रानी मछली)',
            'level': 'वर्णमाला उच्चारण • Level 1',
            'sentence': 'मछली जल की रानी है, जीवन उसका पानी है!',
            'image_url': 'https://images.unsplash.com/photo-1522069169874-c58ec4b76be5?w=600',
          },
        },
        {
          'component': 'hindi_reading',
          'title': '📖 हिंदी उच्चारण: तितली (Tit-Li)',
          'subtitle': 'त से तितली! मेरे साथ बोलो: ति + त + ली = तितली',
          'dialogue': 'मेरे साथ बोलो: ति... त... ली... तितली! रंग-बिरंगी प्यारी तितली!',
          'badge': 'HINDI VARNAMALA & PRONUNCIATION',
          'hindi_reading': {
            'word': 'तितली',
            'letters': ['ति', 'त', 'ली'],
            'meaning': 'Butterfly (रंग-बिरंगी तितली)',
            'level': 'वर्णमाला उच्चारण • Level 1',
            'sentence': 'तितली फूलों पर मंडराती है और अपने पंखों से सबको खुश करती है।',
            'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/73/Monarch_Butterfly_Danaus_plexippus_Male_2664px.jpg/960px-Monarch_Butterfly_Danaus_plexippus_Male_2664px.jpg',
          },
        },
        {
          'component': 'hindi_reading',
          'title': '📖 हिंदी उच्चारण: आम (Aam)',
          'subtitle': 'आ से आम! मेरे साथ बोलो: आ + म = आम',
          'dialogue': 'मेरे साथ बोलो: आ... म... आम! फलों का राजा मीठा-मीठा आम!',
          'badge': 'HINDI VARNAMALA & PRONUNCIATION',
          'hindi_reading': {
            'word': 'आम',
            'letters': ['आ', 'म'],
            'meaning': 'Mango (फलों का राजा आम)',
            'level': 'वर्णमाला उच्चारण • Level 1',
            'sentence': 'पीला और रसीला आम गर्मियों में सबका मनपसंद फल होता है।',
            'image_url': 'https://images.unsplash.com/photo-1553279768-865429fa0078?w=600',
          },
        },
      ],
      'topic_maths': [
        {
          'category': '🔢 Maths Magic',
          'question': '⭐ Count the shiny stars: ⭐ ⭐ ⭐',
          'options': ['3 Stars ⭐', '2 Stars ⭐', '4 Stars ⭐', '5 Stars ⭐'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'One, two, three! There are exactly 3 bright stars!',
          'explanation': 'Great counting! Exactly three bright stars! ⭐',
        },
        {
          'category': '🔢 Maths Magic',
          'question': '🍎 If you have 2 apples and Puruva gives you 2 more: 2 + 2 = ?',
          'options': ['4 Apples 🍎', '3 Apples 🍎', '5 Apples 🍎', '6 Apples 🍎'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'Two plus two equals four! You have four delicious apples!',
          'explanation': '2 + 2 = 4! Bilkul sahi jawab! 🍎',
        },
        {
          'category': '🔢 Maths Magic',
          'question': '🎈 Count the colorful balloons: 🎈 🎈 🎈 🎈 🎈',
          'options': ['5 Balloons 🎈', '4 Balloons 🎈', '6 Balloons 🎈', '3 Balloons 🎈'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': '1, 2, 3, 4, 5! Five floating party balloons!',
          'explanation': 'Five colorful balloons! High-five! 🖐️',
        },
        {
          'category': '🔢 Maths Magic',
          'question': '🔢 Which magical number comes after 7?',
          'options': ['8 🎱', '6 🎲', '9 🎯', '5 🖐️'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'Seven, then eight! Eight comes right after seven!',
          'explanation': 'Number 8 comes after 7! 🎱',
        },
        {
          'category': '🔢 Maths Magic',
          'question': '🍪 You had 5 cookies and ate 1: 5 - 1 = ?',
          'options': ['4 Cookies 🍪', '3 Cookies 🍪', '2 Cookies 🍪', '5 Cookies 🍪'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'Five minus one is four! Four yummy cookies left!',
          'explanation': '5 minus 1 equals 4 cookies! 🍪',
        },
        {
          'category': '🔢 Maths Magic',
          'question': '🔺 How many corners does a Triangle have?',
          'options': ['3 Corners 🔺', '4 Corners ⬛', '5 Corners ⬟', '0 Corners ⚪'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'A triangle has three sharp corners! One, two, three!',
          'explanation': 'A triangle always has 3 corners and 3 sides! 🔺',
        },
      ],
      'topic_story': [
        {
          'component': 'story',
          'title': '🦅 The Thirsty Crow (प्यासा कौवा)',
          'badge': 'PANCHATANTRA MORAL STORY',
          'dialogue': 'चलो आज प्यासे कौवे की प्रसिद्ध कहानी सुनते हैं!',
          'story': {
            'title': '🦅 The Thirsty Crow (प्यासा कौवा)',
            'text': 'एक बार की बात है, एक कौवा बहुत प्यासा था। वह जंगल और शहर में पानी ढूंढ रहा था। तभी उसे एक बगीचे में एक मटका दिखाई दिया। मटके में थोड़ा सा पानी था, लेकिन उसकी चोंच नीचे तक नहीं पहुँच सकी। कौवे ने पास पड़े छोटे-छोटे कंकड़ देखे और एक-एक करके मटके में डालने लगा। धीरे-धीरे पानी ऊपर आ गया। कौवे ने खुशी-खुशी पानी पिया और अपनी प्यास बुझाई!',
            'moral': 'जहाँ चाह, वहाँ राह! बुद्धि और लगन से हर मुश्किल आसान हो जाती है।',
            'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c9/Corvus_splendens.jpg/960px-Corvus_splendens.jpg',
          },
        },
        {
          'component': 'story',
          'title': '🦁 The Lion & The Mouse (शेर और नन्हा चूहा)',
          'badge': 'AESOP FABLE MORAL STORY',
          'dialogue': 'चलो सुनते हैं दयालु शेर और नन्हे चूहे की सुंदर कहानी!',
          'story': {
            'title': '🦁 The Lion & The Mouse (शेर और नन्हा चूहा)',
            'text': 'जंगल में एक शेर सो रहा था। एक नटखट चूहा उसकी पीठ पर खेलने लगा। शेर गुस्से में जाग गया और चूहे को पकड़ लिया। चूहे ने विनती की, "मुझे छोड़ दो महाराज, कभी मैं भी आपके काम आऊंगा!" शेर हँसकर बोला, "तू इतना छोटा, मेरी क्या मदद करेगा!" पर उसने चूहे को छोड़ दिया। कुछ दिन बाद शेर शिकारी के मजबूत जाल में फँस गया। वह दहाड़ने लगा। चूहे ने आवाज़ सुनी और दौड़कर आया। उसने अपने तेज दाँतों से सारा जाल काट दिया और शेर को आज़ाद करा दिया!',
            'moral': 'दया कभी व्यर्थ नहीं जाती! कोई भी मित्र छोटा या कमज़ोर नहीं होता।',
            'image_url': 'https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600',
          },
        },
        {
          'component': 'story',
          'title': '🐢 The Tortoise & The Hare (कछुआ और खरगोश)',
          'badge': 'CLASSIC MORAL STORY',
          'dialogue': 'चलो कछुए और तेज़ खरगोश की दौड़ की कहानी सुनते हैं!',
          'story': {
            'title': '🐢 The Tortoise & The Hare (कछुआ और खरगोश)',
            'text': 'एक खरगोश को अपनी तेज़ चाल पर बहुत घमंड था। उसने कछुए का मज़ाक उड़ाया और दौड़ लगाने की चुनौती दी। दौड़ शुरू हुई, खरगोश तेज़ी से आगे निकल गया। उसने सोचा, "कछुआ तो बहुत पीछे है, क्यों न थोड़ी देर पेड़ की छाँव में सो लूँ!" खरगोश को गहरी नींद आ गई। कछुआ बिना रुके धीरे-धीरे लगातार चलता रहा और मंज़िल तक पहुँच गया। जब खरगोश जागा, उसने देखा कछुआ रेस जीत चुका था!',
            'moral': 'धीमी चाल और निरंतर प्रयास से हमेशा जीत हासिल होती है! कभी घमंड न करो।',
            'image_url': 'https://images.unsplash.com/photo-1437622368342-7a3d73a34c8f?w=600',
          },
        },
        {
          'component': 'story',
          'title': '🪓 The Honest Woodcutter (ईमानदार लकड़हारा)',
          'badge': 'HONESTY MORAL STORY',
          'dialogue': 'चलो ईमानदार लकड़हारे और नदी की परी की प्रेरणादायक कहानी सुनते हैं!',
          'story': {
            'title': '🪓 The Honest Woodcutter (ईमानदार लकड़हारा)',
            'text': 'एक गरीब लकड़हारा नदी के किनारे लकड़ी काट रहा था। अचानक उसकी लोहे की कुल्हाड़ी नदी में गिर गई। वह रोने लगा। तभी नदी से एक जलपरी प्रकट हुई। उसने सोने की कुल्हाड़ी निकाली और पूछा, "क्या यह तुम्हारी है?" लकड़हारे ने कहा, "नहीं, यह मेरी नहीं है।" फिर परी ने चाँदी की कुल्हाड़ी निकाली, लकड़हारे ने फिर मना कर दिया। अंत में परी ने उसकी पुरानी लोहे की कुल्हाड़ी निकाली। लकड़हारा खुशी से बोला, "हाँ! यही मेरी कुल्हाड़ी है!" परी उसकी सच्चाई और ईमानदारी से इतनी खुश हुई कि उसने तीनों कुल्हाड़ियाँ उसे उपहार में दे दीं!',
            'moral': 'ईमानदारी सबसे बड़ा गुण है! सच्चाई का फल हमेशा मीठा होता है।',
            'image_url': 'https://images.unsplash.com/photo-1448375240586-882707db888b?w=600',
          },
        },
        {
          'component': 'story',
          'title': '👑 Akbar & Birbal (अकबर और बीरबल: जादुई छड़ी)',
          'badge': 'WIT & WISDOM STORY',
          'dialogue': 'बीरबल की चतुराई की कहानी सुनते हैं - जादुई छड़ी का राज़!',
          'story': {
            'title': '👑 Akbar & Birbal (अकबर और बीरबल: जादुई छड़ी)',
            'text': 'बादशाह अकबर के महल से एक कीमती हार चोरी हो गया। अकबर ने बीरबल को चोर पकड़ने को कहा। बीरबल ने महल के सभी सेवकों को बुलाया और सबको बराबर नाप की एक-एक छड़ी दी। बीरबल ने कहा, "ये जादुई छड़ियाँ हैं! जिसने चोरी की होगी, उसकी छड़ी रात भर में दो इंच लंबी हो जाएगी।" असली चोर डर गया। उसने रात में अपनी छड़ी को दो इंच काट दिया ताकि वह पकड़े न जा सके। अगली सुबह बीरबल ने सबकी छड़ियाँ जाँची। जिस सेवक की छड़ी दो इंच छोटी थी, बीरबल ने तुरंत उसे चोर पहचान लिया!',
            'moral': 'चोर की दाढ़ी में तिनका! समझदारी और बुद्धि से बड़े-बड़े रहस्य सुलझ जाते हैं।',
            'image_url': 'https://images.unsplash.com/photo-1590073242678-70ee3fc28e8e?w=600',
          },
        },
      ],
      'topic_rhymes': [
        {
          'category': '🎶 Sweet Rhymes',
          'question': '🌙 "चंदा मामा दूर के, पुए पकाएं..." अगली पंक्ति क्या है?',
          'options': ['बूर के! आप खाएं थाली में 🍯', 'दूध के! 🥛', 'खीर के! 🥣', 'पानी के! 💧'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'चंदा मामा दूर के, पुए पकाएं बूर के! आप खाएं थाली में, मुन्ने को दें प्याली में!',
          'explanation': 'चंदा मामा दूर के, पुए पकाएं बूर के! 🌙',
        },
        {
          'category': '🎶 Sweet Rhymes',
          'question': '✨ "Twinkle, twinkle, little star, how I wonder..." What comes next?',
          'options': ['What you are! Up above the world so high ✨', 'Where you go! 🏃', 'Who you see! 👀', 'When you sleep! 😴'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'Twinkle twinkle little star, how I wonder what you are! Like a diamond in the sky!',
          'explanation': 'Twinkle, twinkle, little star, how I wonder what you are! ✨',
        },
        {
          'category': '🎶 Sweet Rhymes',
          'question': '🐟 "मछली जल की रानी है, जीवन उसका..." क्या है?',
          'options': ['पानी है! हाथ लगाओ तो डर जाएगी 💧', 'खाना है! 🍞', 'हवा है! 💨', 'गाना है! 🎵'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'मछली जल की रानी है, जीवन उसका पानी है! हाथ लगाओ तो डर जाएगी, बाहर निकालो तो मर जाएगी!',
          'explanation': 'मछली जल की रानी है, जीवन उसका पानी है! 🐟',
        },
        {
          'category': '🎶 Sweet Rhymes',
          'question': '🚌 "The wheels on the bus go..." How do they go?',
          'options': ['Round and round, all through the town! 🔄', 'Up and down! ↕️', 'Fast and slow! ⏩', 'Stop and go! 🛑'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'The wheels on the bus go round and round, round and round, all through the town!',
          'explanation': 'The wheels on the bus go round and round! 🚌',
        },
      ],
      'topic_habits': [
        {
          'category': '⭐ Good Habits',
          'question': '🪥 We should brush our teeth how many times every day?',
          'options': ['Twice a day (Morning & Night) 🪥', 'Only on Sundays 📅', 'Once a month ❌', 'Never ❌'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'Brush twice every day! In the morning and before sleeping at night for sparkling teeth!',
          'explanation': 'Brush morning and night to keep teeth healthy and bright! 🪥',
        },
        {
          'category': '⭐ Good Habits',
          'question': '🧼 What must you always do before eating delicious food?',
          'options': ['Wash hands with soap & water 🧼', 'Jump on the bed 🛏️', 'Watch TV loudly 📺', 'Run outside 🏃'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'Always wash your hands with soap before eating to keep all germs away!',
          'explanation': 'Washing hands with soap keeps germs away! 🧼',
        },
        {
          'category': '⭐ Good Habits',
          'question': '🤝 When someone gives you a gift or helps you, what magic word do you say?',
          'options': ['Thank You! 🙏', 'Go away! ❌', 'Nothing ❌', 'Mine! ❌'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'Say Thank You with a sweet smile! It makes everyone feel so happy!',
          'explanation': 'Thank You and Please are golden magic words! 🙏',
        },
        {
          'category': '⭐ Good Habits',
          'question': '🌙 Going to bed early at night helps you stay...',
          'options': ['Healthy, strong and smart! 💪🧠', 'Tired and sleepy 🥱', 'Angry 😡', 'Late for school 🏃'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'Early to bed and early to rise makes a kid healthy, strong and wise!',
          'explanation': 'Sleeping early gives you super energy for school and play! 🌟',
        },
      ],
      'topic_painting': [
        {
          'component': 'painting_canvas',
          'title': '🎨 Chalo Draw Karein: Suraj aur Pahad',
          'subtitle': 'Apne manpasand colors se suraj aur pahad draw kijiye!',
          'topic': 'sun_mountains',
          'outline_guide': 'sun',
          'badge': 'DRAWING',
          'dialogue': 'Wah! Chalo drawing canvas par sundar suraj aur pahad draw karte hain!',
        },
        {
          'component': 'painting_canvas',
          'title': '🎨 Paint a Cute House',
          'subtitle': 'Sundar sa chhota ghar banao aur rang bharo!',
          'topic': 'house',
          'outline_guide': 'house',
          'badge': 'DRAWING',
          'dialogue': 'Chalo canvas par ek sundar sa pyara ghar banate hain!',
        },
        {
          'component': 'painting_canvas',
          'title': '🎨 Rang-birangi Butterfly',
          'subtitle': 'Titli ke sundar pankh draw kijiye!',
          'topic': 'butterfly',
          'outline_guide': 'butterfly',
          'badge': 'DRAWING',
          'dialogue': 'Rang-birangi titli ke sundar pankh draw kijiye!',
        },
      ],
      'topic_games': [
        {
          'component': 'memory_match',
          'title': '🎮 Animal Memory Match',
          'badge': 'GAME TIME',
          'dialogue': 'Chalo memory match game khelte hain! Same animals ko pair kijiye!',
          'game_data': {
            'total_pairs': '3',
            'matched_pairs': '0',
            'status': 'playing',
            'cards': [
              {'symbol': '🦁', 'is_flipped': false, 'is_matched': false, 'pair_id': 0},
              {'symbol': '🐘', 'is_flipped': false, 'is_matched': false, 'pair_id': 1},
              {'symbol': '🦁', 'is_flipped': false, 'is_matched': false, 'pair_id': 0},
              {'symbol': '🐵', 'is_flipped': false, 'is_matched': false, 'pair_id': 2},
              {'symbol': '🐘', 'is_flipped': false, 'is_matched': false, 'pair_id': 1},
              {'symbol': '🐵', 'is_flipped': false, 'is_matched': false, 'pair_id': 2},
            ],
          },
        },
        {
          'component': 'tic_tac_toe',
          'title': '🎮 Tic-Tac-Toe vs Puruva AI',
          'badge': 'MINI GAME',
          'dialogue': 'Chalo Tic-Tac-Toe khelte hain! Aap ho X aur main hoon O!',
        },
      ],
      'topic_places': [
        {
          'component': 'places_gallery',
          'title': '🏛️ Taj Mahal, Agra',
          'badge': 'EXPLORER',
          'dialogue': 'Namaste explorer! Chalo Taj Mahal ghoomein! Yeh pure white marble se bana hai!',
          'place': {
            'name': 'Taj Mahal',
            'city': 'Agra',
            'state': 'Uttar Pradesh',
            'category': 'Wonder of the World',
            'rating': '5.0',
            'best_for_kids': 'Made of pure white marble! It sparkles under the full moon.',
            'fun_fact': 'The Taj Mahal changes colors throughout the day: pinkish in morning, white in afternoon, and golden in moonlight!',
            'images': [
              {'url': 'https://images.unsplash.com/photo-1564507592333-c60657eea523?w=600', 'caption': 'Taj Mahal Front View'},
            ],
            'action_chips': [
              {'id': 'fact1', 'label': 'White Marble 🏛️'},
              {'id': 'fact2', 'label': 'Yamuna River 🌊'},
              {'id': 'fact3', 'label': 'Full Moon Wonder ✨'},
            ],
          },
        },
        {
          'component': 'places_gallery',
          'title': '🏛️ Red Fort (Lal Qila), Delhi',
          'badge': 'EXPLORER',
          'dialogue': 'Dekho Dilli ka Lal Qila! Red Fort laal balua patthar se bana hai!',
          'place': {
            'name': 'Red Fort (Lal Qila)',
            'city': 'Delhi',
            'state': 'Delhi NCR',
            'category': 'Historic Palace',
            'rating': '4.8',
            'best_for_kids': 'Huge red sandstone walls and beautiful gardens!',
            'fun_fact': 'Every year on 15th August, India\'s Prime Minister hoists the National Flag here!',
            'images': [
              {'url': 'https://images.unsplash.com/photo-1587474260584-136574528ed5?w=600', 'caption': 'Red Fort Grand View'},
            ],
            'action_chips': [
              {'id': 'fact1', 'label': 'Red Sandstone 🪨'},
              {'id': 'fact2', 'label': 'Independence Day 🇮🇳'},
              {'id': 'fact3', 'label': 'Diwan-i-Khas 👑'},
            ],
          },
        },
        {
          'component': 'places_gallery',
          'title': '🏛️ Qutub Minar, Delhi',
          'badge': 'EXPLORER',
          'dialogue': 'Qutub Minar duniya ka sabse ooncha brick minaret hai! 73 meters tall!',
          'place': {
            'name': 'Qutub Minar',
            'city': 'Delhi',
            'state': 'Delhi NCR',
            'category': 'Tallest Brick Minaret',
            'rating': '4.7',
            'best_for_kids': 'It has 379 spiral steps inside!',
            'fun_fact': 'Near Qutub Minar, there is an iron pillar that hasn\'t rusted for over 1600 years!',
            'images': [
              {'url': 'https://images.unsplash.com/photo-1548013146-72479768bada?w=600', 'caption': 'Qutub Minar Tower'},
            ],
            'action_chips': [
              {'id': 'fact1', 'label': '379 Steps 🧗'},
              {'id': 'fact2', 'label': 'Rust-Free Iron 🛡️'},
              {'id': 'fact3', 'label': '73m Tall 🗼'},
            ],
          },
        },
      ],
      'topic_videos': [
        {
          'component': 'video_player',
          'title': '🎬 The Thirsty Crow Story',
          'badge': 'KIDS THEATRE',
          'dialogue': 'Chalo pyase kauwe ki kahani ka animated video dekhte hain!',
          'video': {
            'title': 'The Thirsty Crow & The Pebbles',
            'duration': '2 min',
            'moral': 'Where there is a will, there is a way! Hard work always succeeds.',
            'poster_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5c/Double-alaskan-rainbow.jpg/960px-Double-alaskan-rainbow.jpg',
          },
        },
        {
          'component': 'video_player',
          'title': '🎬 Chanda Mama Animated Balgeet',
          'badge': 'KIDS THEATRE',
          'dialogue': 'Chanda mama door ke animated rhyme video play ho rahi hai!',
          'video': {
            'title': 'Chanda Mama Door Ke Animated Song',
            'duration': '3 min',
            'moral': 'Sing along and dance with cute little stars!',
            'poster_url': 'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=600',
          },
        },
      ],
      'topic_music': [
        {
          'component': 'musical_instrument',
          'title': '🎹 Rainbow Magic Piano',
          'badge': 'MUSIC STUDIO',
          'dialogue': 'Tap the colorful keys to play sweet melodies! Sa Re Ga Ma Pa Dha Ni Sa!',
          'instrument': {
            'name': 'Rainbow Piano',
            'icon': '🎹',
            'sound_desc': 'Tap any key to play magical piano tunes!',
            'fun_fact': 'Playing musical instruments boosts memory and math skills!',
            'rainbow_keys': [
              {'note': 'Sa (Do)', 'color': 0xffef4444, 'sound': 'note_chime'},
              {'note': 'Re (Re)', 'color': 0xfff97316, 'sound': 'note_chime'},
              {'note': 'Ga (Mi)', 'color': 0xffeab308, 'sound': 'note_chime'},
              {'note': 'Ma (Fa)', 'color': 0xff10b981, 'sound': 'note_chime'},
              {'note': 'Pa (Sol)', 'color': 0xff06b6d4, 'sound': 'note_chime'},
              {'note': 'Dha (La)', 'color': 0xff3b82f6, 'sound': 'note_chime'},
              {'note': 'Ni (Ti)', 'color': 0xff8b5cf6, 'sound': 'note_chime'},
              {'note': 'Sa (Do)', 'color': 0xffec4899, 'sound': 'note_chime'},
            ],
          },
        },
      ],
      'topic_animals': [
        {
          'component': 'english_phonics',
          'title': '🦁 Learn to Pronounce: LION',
          'subtitle': 'Say Lion! Roaaar! King of the jungle!',
          'dialogue': 'Repeat after me! L for Lion! L - I - O - N, Lion! Roaaar! King of the jungle, Lion!',
          'badge': 'ANIMAL SAFARI & PRONUNCIATION',
          'english_phonics': {
            'word': 'LION',
            'phonetic': 'laɪ.ən',
            'letters': ['L', 'I', 'O', 'N'],
            'vowel_group': 'Roaaar! 🦁',
            'meaning': 'Lion (शेर)',
            'sentence': 'The majestic lion roars loudly across the jungle!',
            'image_url': 'https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🐘 Learn to Pronounce: ELEPHANT',
          'subtitle': 'Say Elephant! Pawoo! Gentle giant!',
          'dialogue': 'Repeat after me! E for Elephant! E - L - E - P - H - A - N - T, Elephant! Pawoo!',
          'badge': 'ANIMAL SAFARI & PRONUNCIATION',
          'english_phonics': {
            'word': 'ELEPHANT',
            'phonetic': 'ɛl.ɪ.fənt',
            'letters': ['E', 'L', 'E', 'P', 'H', 'A', 'N', 'T'],
            'vowel_group': 'Pawoo! 🐘',
            'meaning': 'Elephant (हाथी)',
            'sentence': 'The big elephant sprays cool water with its long trunk!',
            'image_url': 'https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🐵 Learn to Pronounce: MONKEY',
          'subtitle': 'Say Monkey! Ooh-ooh-aah-aah! Loves bananas!',
          'dialogue': 'Repeat after me! M for Monkey! M - O - N - K - E - Y, Monkey! Ooh ooh aah aah!',
          'badge': 'ANIMAL SAFARI & PRONUNCIATION',
          'english_phonics': {
            'word': 'MONKEY',
            'phonetic': 'mʌŋ.ki',
            'letters': ['M', 'O', 'N', 'K', 'E', 'Y'],
            'vowel_group': 'Ooh-aah! 🐵',
            'meaning': 'Monkey (बंदर)',
            'sentence': 'The playful monkey swings happily from branch to branch!',
            'image_url': 'https://images.unsplash.com/photo-1540573133985-87b6da6d54a9?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🦚 Learn to Pronounce: PEACOCK',
          'subtitle': 'Say Peacock! Pee-hu pee-hu! National bird of India!',
          'dialogue': 'Repeat after me! P for Peacock! P - E - A - C - O - C - K, Peacock! Pee-hu pee-hu!',
          'badge': 'ANIMAL SAFARI & PRONUNCIATION',
          'english_phonics': {
            'word': 'PEACOCK',
            'phonetic': 'piː.kɒk',
            'letters': ['P', 'E', 'A', 'C', 'O', 'C', 'K'],
            'vowel_group': 'Pee-hu! 🦚',
            'meaning': 'Peacock (मोर)',
            'sentence': 'The beautiful peacock dances gracefully when it rains!',
            'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7f/Peacock_on_tree_%2852077240794%29.jpg/960px-Peacock_on_tree_%2852077240794%29.jpg',
          },
        },
      ],
    };

    if (activityId == 'ai_mode') {
      _applyState(() {
        _currentActivityId = 'ai_mode';
        _selectedCategory = 'AI Mode';
        _activeQuizQuestionData = null;
        _activeInteractiveSheetData = null;
        _isMenuOpen = false;
        _liveSubtitle = 'AI Mode active hai! Mujhse kuch bhi poocho!';
        _updateKaraokeWords(_liveSubtitle);
      });
      _speakText('Main AI Mode mein hoon! Chalo baatein karte hain, sawaal poocho ya koi bhi kahani suno!');
      return;
    }

    final pool = activityPools[activityId] ?? activityPools['topic_abcd']!;
    final lastIdx = _lastUsedCategoryIndex[activityId] ?? -1;

    // Pick a non-repeating random index
    int nextIdx;
    if (pool.length <= 1) {
      nextIdx = 0;
    } else {
      do {
        nextIdx = DateTime.now().microsecondsSinceEpoch % pool.length;
      } while (nextIdx == lastIdx);
    }
    _lastUsedCategoryIndex[activityId] = nextIdx;

    final selectedItem = Map<String, dynamic>.from(pool[nextIdx]);
    final dialogue = selectedItem['dialogue'] as String? ?? 'Let us learn together! 🌟';
    final isComponentSheet = selectedItem.containsKey('component');

    _applyState(() {
      _currentActivityId = activityId;
      _selectedCategory = activityTitle;
      _isMenuOpen = false; // Close menu to show the selected activity immediately!
      if (isComponentSheet) {
        _activeInteractiveSheetData = selectedItem;
        _activeQuizQuestionData = null;
      } else {
        _activeQuizQuestionData = selectedItem;
        _activeInteractiveSheetData = null;
      }
      _liveSubtitle = dialogue;
      _updateKaraokeWords(dialogue);
    });

    final sheetObj = isComponentSheet ? _activeInteractiveSheetData : _activeQuizQuestionData;
    final mType = isComponentSheet
        ? ((selectedItem['component']?.toString() == 'story') ? 'story_card' : 'bottom_sheet')
        : 'quiz_question';
    _persistDashboardTimelineEvent(
      sender: 'ai',
      msgType: mType,
      content: (selectedItem['title'] ?? selectedItem['question'] ?? activityTitle).toString(),
      payload: sheetObj,
      agentTask: 'dashboard_activity_open',
      toolName: activityId,
    );

    // Universally vocalize the question / full story using TTS & LiveKit
    String speechText = dialogue;
    if (isComponentSheet && selectedItem['story'] != null) {
      final s = selectedItem['story'] as Map;
      speechText = '$dialogue ${s['title'] ?? ''}! ${s['text'] ?? ''} Seekh: ${s['moral'] ?? ''}';
    } else if (isComponentSheet && selectedItem['english_phonics'] != null) {
      final ep = selectedItem['english_phonics'] as Map;
      speechText = '$dialogue ${ep['word']}! ${ep['sentence'] ?? ''}';
    } else if (isComponentSheet && selectedItem['hindi_reading'] != null) {
      final hr = selectedItem['hindi_reading'] as Map;
      speechText = '$dialogue ${hr['word']}! ${hr['sentence'] ?? ''}';
    } else if (!isComponentSheet && selectedItem['question'] != null) {
      speechText = '$dialogue ${selectedItem['question']}';
    }
    _speakText(speechText);

    // Send data channel event to LiveKit AI agent
    try {
      final payload = jsonEncode({
        'type': 'topic_request',
        'topic': activityId,
        'title': activityTitle,
        'selected_question': selectedItem['question'] ?? selectedItem['title'] ?? '',
      });
      _room?.localParticipant?.publishData(utf8.encode(payload), reliable: true);
    } catch (_) {}
  }

}
