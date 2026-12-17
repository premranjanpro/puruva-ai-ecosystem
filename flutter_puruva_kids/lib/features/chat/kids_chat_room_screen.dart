import 'dart:convert';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'fireworks_overlay.dart';
import 'friend_quiz_widgets.dart';
import 'instrument_video_bubbles.dart';
import 'scratch_mystery_box_bubble.dart';

class KidsChatRoomScreen extends StatefulWidget {
  final String apiBaseUrl;
  final String userId;
  final String title;
  final bool isPuruvaAi;

  const KidsChatRoomScreen({
    super.key,
    required this.apiBaseUrl,
    required this.userId,
    required this.title,
    this.isPuruvaAi = true,
  });

  @override
  State<KidsChatRoomScreen> createState() => _KidsChatRoomScreenState();
}

class _KidsChatRoomScreenState extends State<KidsChatRoomScreen> {
  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final stt.SpeechToText _stt = stt.SpeechToText();
  bool _isListening = false;
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final ValueNotifier<List<Map<String, dynamic>>> _messages = ValueNotifier([]);
  final ValueNotifier<int> _stars = ValueNotifier(0);
  final ValueNotifier<int?> _fireworkStars = ValueNotifier(null);
  final List<String> _seenItemIds = [];
  int _turnCount = 0;
  bool _isSpeaking = false;
  bool _voicePaused = false;
  bool _isThinking = false;

  String get _peerId =>
      widget.isPuruvaAi ? 'puruva_ai' : widget.title.trim().toLowerCase();

  @override
  void initState() {
    super.initState();
    _tts.setLanguage('hi-IN').catchError((_) {});
    _loadHistoryAndStart();
  }

  @override
  void dispose() {
    _tts.stop();
    _audioPlayer.dispose();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    _messages.dispose();
    _stars.dispose();
    _fireworkStars.dispose();
    super.dispose();
  }

  Future<void> _speakNeural(String text) async {
    if (_voicePaused) return;
    final clean = text.trim();
    if (clean.isEmpty) return;
    setState(() => _isSpeaking = true);
    try {
      final res = await http
          .post(
            Uri.parse('${widget.apiBaseUrl}/api/kids/tts'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'text': clean,
              'voice': 'en-IN-NeerjaNeural',
              'rate': '+0%',
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        await _audioPlayer.stop();
        await _audioPlayer.play(BytesSource(Uint8List.fromList(res.bodyBytes)));
        if (mounted) setState(() => _isSpeaking = false);
        return;
      }
    } catch (_) {}

    try {
      await _tts.stop();
      await _tts.speak(clean);
    } catch (_) {}
    if (mounted) setState(() => _isSpeaking = false);
  }

  Future<void> _loadHistoryAndStart() async {
    try {
      final res = await http.get(
        Uri.parse(
          '${widget.apiBaseUrl}/api/kids/chat/history?userId=${Uri.encodeComponent(widget.userId)}&peerId=${Uri.encodeComponent(_peerId)}',
        ),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final savedStars =
            (data['totalStars'] is int) ? data['totalStars'] as int : 0;
        _stars.value = savedStars;
        final rawList = (data['messages'] as List?) ?? [];
        if (rawList.isNotEmpty) {
          _messages.value = rawList
              .map((e) {
                final mType = (e['msgType'] ?? e['type'] ?? 'text').toString();
                final rawJson = e['metadataJson'] ?? e['payloadJson'];
                if (mType == 'study_card' && rawJson != null) {
                  try {
                    final item = jsonDecode(rawJson.toString()) as Map<String, dynamic>;
                    return {
                      'sender': 'ai',
                      'type': 'study_card',
                      'item': item,
                      'answered': true,
                      'sceneIndex': 0,
                      'riddleRevealed': true,
                    };
                  } catch (_) {}
                }
                return {
                  'sender': (e['sender'] ?? 'ai').toString(),
                  'type': 'text',
                  'text': (e['text'] ?? '').toString(),
                };
              })
              .where((m) => m['type'] == 'study_card' || (m['text'] as String).isNotEmpty)
              .toList();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_scrollCtrl.hasClients) {
              _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
            }
          });
        }
      }
    } catch (_) {}

    if (!mounted) return;
    if (widget.isPuruvaAi) {
      await _loadGreeting();
      await _loadNextItem();
    } else if (_messages.value.isEmpty) {
      _appendBubble({
        'sender': 'ai',
        'type': 'text',
        'text': 'Hi! ${widget.title} is online. Tap 📞 or 📹 above to call!',
      }, persist: false);
    }
  }

  Future<void> _loadGreeting() async {
    try {
      final res = await http.get(
        Uri.parse(
          '${widget.apiBaseUrl}/api/kids/chat/greeting?userId=${Uri.encodeComponent(widget.userId)}',
        ),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final text = (data['text'] ?? '').toString().trim();
        if (text.isNotEmpty) {
          _speakAndAppend(text);
          return;
        }
      }
    } catch (_) {}
    _speakAndAppend(
      'Namaste Champ! 🎉 Chalo aaj mazedar puzzles aur study games khelte hain!',
    );
  }

  Future<void> _persistMessage(
    String sender,
    String text, {
    int starsDelta = 0,
  }) async {
    if (text.trim().isEmpty) return;
    try {
      await http.post(
        Uri.parse('${widget.apiBaseUrl}/api/kids/chat/messages'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'userId': widget.userId,
          'peerId': _peerId,
          'sender': sender,
          'msgType': 'text',
          'content': text.trim(),
          'starsDelta': starsDelta,
        }),
      );
    } catch (_) {}
  }

  void _appendBubble(Map<String, dynamic> msg, {bool persist = true}) {
    final next = List<Map<String, dynamic>>.from(_messages.value)..add(msg);
    _messages.value = next;
    if (persist && msg['type'] == 'text') {
      _persistMessage(
        (msg['sender'] ?? 'ai').toString(),
        (msg['text'] ?? '').toString(),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _speakAndAppend(String text) {
    _appendBubble({'sender': 'ai', 'type': 'text', 'text': text});
    _speakNeural(text);
  }

  void _triggerFireworks(int starsAdded) {
    _stars.value += starsAdded;
    _fireworkStars.value = starsAdded;
  }

  Future<void> _loadNextItem({String? category}) async {
    _turnCount++;
    const mixCats = [
      'quiz',
      'alphabet',
      'varnamala',
      'story',
      'puzzle',
      'counting',
      'habit',
      'drawing_sketch',
      'rhyme',
      'curiosity',
      'instrument',
      'video',
    ];
    final effectiveCat = category ?? mixCats[_turnCount % mixCats.length];
    try {
      final exclude = _seenItemIds.take(40).join(',');
      final uri = Uri.parse(
        '${widget.apiBaseUrl}/api/kids/chat/next-item?userId=${Uri.encodeComponent(widget.userId)}&excludeIds=${Uri.encodeComponent(exclude)}&category=${Uri.encodeComponent(effectiveCat)}',
      );
      final res = await http.get(uri);
      if (res.statusCode == 200) {
        final item = jsonDecode(res.body) as Map<String, dynamic>;
        final id = (item['id'] ?? '').toString();
        if (id.isNotEmpty) _seenItemIds.add(id);

        _appendBubble({
          'sender': 'ai',
          'type': 'study_card',
          'item': item,
          'answered': false,
          'sceneIndex': 0,
          'riddleRevealed': false,
        }, persist: false);

        // Persist study_card with payloadJson so history restores cards + images
        http.post(
          Uri.parse('${widget.apiBaseUrl}/api/kids/chat/messages'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'userId': widget.userId,
            'peerId': _peerId,
            'sender': 'ai',
            'msgType': 'study_card',
            'content': (item['title'] ?? 'Study Card').toString(),
            'payloadJson': jsonEncode(item),
            'starsDelta': 0,
          }),
        ).catchError((_) => http.Response('', 500));

        final speakText =
            (item['voiceText'] ?? item['speakText'] ?? item['question'] ?? item['title'] ?? '')
                .toString();
        if (speakText.isNotEmpty) _speakNeural(speakText);
      }
    } catch (_) {}

    if (_turnCount % 3 == 0) {
      await _loadMysteryBox();
    }
  }

  Future<void> _loadMysteryBox() async {
    try {
      final res = await http.get(
        Uri.parse(
          '${widget.apiBaseUrl}/api/kids/mystery-boxes/next?userId=${Uri.encodeComponent(widget.userId)}',
        ),
      );
      if (res.statusCode == 200) {
        final box = jsonDecode(res.body) as Map<String, dynamic>;
        if (box['available'] == true) {
          _appendBubble({
            'sender': 'ai',
            'type': 'mystery_box',
            'box': box,
          }, persist: false);
        }
      }
    } catch (_) {}
  }

  Future<void> _handleUserText(String raw) async {
    final text = raw.trim();
    if (text.isEmpty) return;
    _inputCtrl.clear();
    _appendBubble({'sender': 'kid', 'type': 'text', 'text': text});

    if (!widget.isPuruvaAi) return;

    final lower = text.toLowerCase();
    if (lower.contains('support') || lower.contains('help') || lower.contains('contact')) {
      _speakAndAppend(
        '📞 Puruva Support:\n• Phone: +91-9999999999\n• Email: support@puruva.ai\n• Timing: 9:00 AM – 8:00 PM IST',
      );
      return;
    }
    if (lower.contains('report') || lower.contains('progress')) {
      _speakAndAppend(
        '📊 My Learning Report:\n• Total Stars: ⭐ ${_stars.value}\n• Activities Today: ${_seenItemIds.length}\n• Status: Super Champ! 🏆',
      );
      return;
    }
    if (lower.contains('detail') || lower.contains('profile') || lower.contains('account')) {
      _speakAndAppend(
        '👤 My Kid Profile:\n• User ID: ${widget.userId}\n• Total Stars: ⭐ ${_stars.value}\n• Status: Active Explorer 🌟',
      );
      return;
    }
    if (lower.contains('story') || lower.contains('kahani')) {
      await _loadNextItem(category: 'story');
      return;
    }
    if (lower.contains('draw') || lower.contains('drwaing') || lower.contains('sketch') || lower.contains('color') || lower.contains('fill') || lower.contains('paint') || lower.contains('rang')) {
      await _loadNextItem(category: 'drawing_sketch');
      return;
    }
    if (lower.contains('music') || lower.contains('instrument') || lower.contains('piano') || lower.contains('drum')) {
      await _loadNextItem(category: 'instrument');
      return;
    }
    if (lower.contains('video')) {
      await _loadNextItem(category: 'video');
      return;
    }
    if (lower.contains('puzzle')) {
      await _loadNextItem(category: 'puzzle');
      return;
    }
    if (lower.contains('rhyme') || lower.contains('poem')) {
      await _loadNextItem(category: 'rhyme');
      return;
    }
    if (lower.contains('alphabet') || lower.contains('abc') || lower.replaceAll(' ', '').contains('abcd')) {
      await _loadNextItem(category: 'alphabet');
      return;
    }
    if (lower.contains('varnamala') || lower.contains('hindi')) {
      await _loadNextItem(category: 'varnamala');
      return;
    }
    if (lower.contains('count') || lower.contains('number') || lower.replaceAll(' ', '').contains('123')) {
      await _loadNextItem(category: 'counting');
      return;
    }
    if (lower.contains('habit')) {
      await _loadNextItem(category: 'habit');
      return;
    }
    if (lower.contains('math') || lower.contains('table')) {
      await _loadNextItem(category: 'maths_table');
      return;
    }

    try {
      final res = await http.get(
        Uri.parse(
          '${widget.apiBaseUrl}/api/kids/chat/search?q=${Uri.encodeComponent(text)}',
        ),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        if (data['found'] == true && data['item'] is Map<String, dynamic>) {
          final item = data['item'] as Map<String, dynamic>;
          _appendBubble({
            'sender': 'ai',
            'type': 'study_card',
            'item': item,
            'answered': false,
            'sceneIndex': 0,
            'riddleRevealed': false,
          }, persist: false);
          final speakText =
              (item['voiceText'] ?? item['speakText'] ?? item['title'] ?? '').toString();
          if (speakText.isNotEmpty) _speakNeural(speakText);
          return;
        }
      }
    } catch (_) {}

    setState(() => _isThinking = true);
    try {
      final aiRes = await http
          .post(
            Uri.parse('${widget.apiBaseUrl}/api/kids/chat/ai-reply'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'userId': widget.userId, 'message': text}),
          )
          .timeout(const Duration(seconds: 15));
      if (aiRes.statusCode == 200) {
        final aiData = jsonDecode(aiRes.body) as Map<String, dynamic>;
        final reply = (aiData['replyText'] ?? '').toString().trim();
        if (reply.isNotEmpty) _speakAndAppend(reply);
        if (aiData['studyCard'] is Map<String, dynamic>) {
          _appendBubble({
            'sender': 'ai',
            'type': 'study_card',
            'item': aiData['studyCard'],
            'answered': false,
            'sceneIndex': 0,
            'riddleRevealed': false,
          }, persist: false);
        }
        if (mounted) setState(() => _isThinking = false);
        return;
      }
    } catch (_) {}
    if (mounted) setState(() => _isThinking = false);

    _speakAndAppend(
      'Wah! "$text" ke baare mein aur seekhte hain! Chalo agla card dekho:',
    );
    await _loadNextItem();
  }

  void _onQuizOptionTap(
    int msgIndex,
    String chosen,
    String correctAnswer,
  ) {
    final list = List<Map<String, dynamic>>.from(_messages.value);
    final msg = Map<String, dynamic>.from(list[msgIndex]);
    if (msg['answered'] == true) return;
    msg['answered'] = true;
    msg['chosen'] = chosen;
    list[msgIndex] = msg;
    _messages.value = list;

    final item = (msg['item'] is Map)
        ? Map<String, dynamic>.from(msg['item'] as Map)
        : <String, dynamic>{};
    final expected = correctAnswer.trim().isNotEmpty
        ? correctAnswer.trim()
        : ((item['bubbleType'] == 'yes_no_card') ? 'Yes' : '');
    final isRight = expected.isNotEmpty &&
        chosen.trim().toLowerCase() == expected.toLowerCase();

    _appendBubble({'sender': 'kid', 'type': 'text', 'text': chosen});
    if (isRight) {
      _triggerFireworks(2);
      _persistMessage('ai', 'Shabash! Sahi jawab: $chosen (+2 ⭐)', starsDelta: 2);
      _speakAndAppend('Shabash Champ! Bilkul sahi jawab! +2 ⭐ mile!');
    } else {
      final exp = (item['explanation'] ?? item['subtitle'] ?? '').toString().trim();
      final explainText = exp.isNotEmpty
          ? 'Arey Champ! $exp (Sahi jawab: $expected)'
          : 'Arey Champ! Sahi jawab hai: $expected. Koi baat nahi, aage try karte hain!';
      _appendBubble({
        'sender': 'ai',
        'type': 'sad_explain',
        'text': explainText,
      });
      _speakNeural(explainText);
    }
    Future.delayed(const Duration(milliseconds: 1100), () {
      if (mounted) _loadNextItem();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D1117),
      appBar: AppBar(
        backgroundColor: const Color(0xFF161B22),
        foregroundColor: Colors.white,
        title: Row(
          children: [
            Text(widget.isPuruvaAi ? '🤖 ' : '👋 '),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _isSpeaking ? 'Speaking...' : 'Online • Ready to Play',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF80ED99),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _voicePaused ? 'Start AI Voice' : 'Pause AI Voice',
            icon: Icon(
              _voicePaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
              color: _voicePaused ? const Color(0xFF80ED99) : const Color(0xFFFFD166),
            ),
            onPressed: () {
              setState(() => _voicePaused = !_voicePaused);
              if (_voicePaused) {
                _audioPlayer.stop();
                _tts.stop();
              }
            },
          ),
          ValueListenableBuilder<int>(
            valueListenable: _stars,
            builder: (_, stars, __) => Container(
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFFFB703).withOpacity(0.18),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFFB703)),
              ),
              child: Text(
                '⭐ $stars',
                style: const TextStyle(
                  color: Color(0xFFFFD166),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: ValueListenableBuilder<List<Map<String, dynamic>>>(
                  valueListenable: _messages,
                  builder: (_, msgs, __) {
                    return ListView.builder(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.all(12),
                      itemCount: msgs.length,
                      itemBuilder: (context, idx) => _buildBubble(idx, msgs[idx]),
                    );
                  },
                ),
              ),
              if (_isThinking)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '🤖 Puruva is thinking...',
                      style: TextStyle(color: Color(0xFF80ED99), fontSize: 12),
                    ),
                  ),
                ),
              _buildQuickChips(),
              _buildInputBar(),
            ],
          ),
          ValueListenableBuilder<int?>(
            valueListenable: _fireworkStars,
            builder: (_, stars, __) {
              if (stars == null) return const SizedBox.shrink();
              return Positioned.fill(
                child: FireworksCelebrationOverlay(
                  starsAwarded: stars,
                  onCompleted: () => _fireworkStars.value = null,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBubble(int idx, Map<String, dynamic> msg) {
    final type = (msg['type'] ?? 'text').toString();
    if (type == 'sad_explain') {
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(14),
          constraints: const BoxConstraints(maxWidth: 310),
          decoration: BoxDecoration(
            color: const Color(0xFF2D1B2E),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFFF6B6B)),
          ),
          child: Row(
            children: [
              const Text('😢', style: TextStyle(fontSize: 42)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  (msg['text'] ?? '').toString(),
                  style: const TextStyle(color: Colors.white, fontSize: 13.5),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (type == 'friend_quiz') {
      final quiz = Map<String, dynamic>.from(msg['quiz'] as Map);
      return FriendQuizBubble(
        quiz: quiz,
        onSubmitted: (score, total) {
          _triggerFireworks(score > 0 ? score : 1);
          _persistMessage('kid', 'Answered 5-Question Quiz: $score/$total 🎉');
        },
      );
    }
    if (type == 'mystery_box') {
      final box = Map<String, dynamic>.from(msg['box'] as Map);
      return ScratchMysteryBoxBubble(
        box: box,
        onRevealed: (starsAwarded, revealMsg) {
          _triggerFireworks(starsAwarded);
          _persistMessage('ai', revealMsg, starsDelta: starsAwarded);
          _speakAndAppend(revealMsg);
        },
      );
    }
    if (type == 'study_card') {
      return _buildStudyCard(idx, msg);
    }

    final isKid = msg['sender'] == 'kid';
    return Align(
      alignment: isKid ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 300),
        decoration: BoxDecoration(
          color: isKid ? const Color(0xFF4F46E5) : const Color(0xFF1F2937),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          (msg['text'] ?? '').toString(),
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
      ),
    );
  }

  Widget _buildStudyCard(int idx, Map<String, dynamic> msg) {
    final item = Map<String, dynamic>.from(msg['item'] as Map);
    final renderType =
        (item['bubbleType'] ?? item['renderType'] ?? 'study_flashcard').toString();
    final emoji = (item['emoji'] ?? '🌟').toString();
    final title = (item['title'] ?? '').toString();
    final subtitle = (item['subtitle'] ?? '').toString();
    final question = (item['question'] ?? '').toString();
    final imageUrl = (item['imageUrl'] ?? '').toString();
    final hint = (item['hint'] ?? '').toString();
    final explanation = (item['explanation'] ?? '').toString();
    final rewardStars = item['rewardStars'] is int ? item['rewardStars'] as int : 2;
    final correctIdx = item['correctIndex'] is int ? item['correctIndex'] as int : 0;
    final rawOptions = (item['options'] as List?) ?? [];
    final options = rawOptions.map((e) {
      if (e is Map) {
        return {
          'label': (e['label'] ?? '').toString(),
          'imageUrl': (e['imageUrl'] ?? '').toString(),
        };
      }
      return {'label': e.toString(), 'imageUrl': ''};
    }).toList();
    final answer = (item['answer'] ??
            (correctIdx >= 0 && correctIdx < options.length
                ? options[correctIdx]['label']
                : ''))
        .toString();
    final answered = msg['answered'] == true;
    final riddleRevealed = msg['riddleRevealed'] == true;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF30363D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(emoji, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15.5,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.volume_up_rounded, color: Color(0xFF58A6FF)),
                onPressed: () => _speakNeural(
                  (item['voiceText'] ?? item['speakText'] ?? question ?? title).toString(),
                ),
              ),
            ],
          ),
          if (subtitle.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                subtitle,
                style: const TextStyle(color: Color(0xFF8B949E), fontSize: 13),
              ),
            ),
          if (imageUrl.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  imageUrl.startsWith('http')
                      ? imageUrl
                      : '${widget.apiBaseUrl}$imageUrl',
                  height: 150,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
          if (question.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                question,
                style: const TextStyle(
                  color: Color(0xFFE6EDF3),
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          if ((item['category'] ?? '').toString() == 'puzzle' &&
              title.toLowerCase().contains('jigsaw') &&
              imageUrl.isNotEmpty)
            _JigsawSwapBubble(
              imageUrl: imageUrl.startsWith('http')
                  ? imageUrl
                  : '${widget.apiBaseUrl}$imageUrl',
              onSolved: () {
                _triggerFireworks(3);
                _speakAndAppend('Shabash Champ! Jigsaw solve kar diya! +3 ⭐ mile!');
                Future.delayed(const Duration(milliseconds: 1200), () {
                  if (mounted) _loadNextItem();
                });
              },
            )
          else if ((item['category'] ?? '').toString() == 'instrument') ...[
            InstrumentPadBubble(
              item: item,
              onPlayNote: (note) => _speakNeural(note),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () {
                _triggerFireworks(rewardStars);
                _loadNextItem();
              },
              child: Text('Done Playing (+$rewardStars ⭐) 👉'),
            ),
          ] else if ((item['category'] ?? '').toString() == 'video')
            VideoPlayerBubble(
              videoUrl: (item['videoUrl'] ??
                      'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4')
                  .toString(),
              onVideoStarted: () {
                _audioPlayer.stop();
                _tts.stop();
              },
              onVideoCompleted: () {
                _triggerFireworks(3);
                _speakAndAppend('Wah Champ! Video kaisa laga? +3 ⭐ mile!');
                Future.delayed(const Duration(seconds: 2), () {
                  if (mounted) _loadNextItem();
                });
              },
            )
          else if (renderType == 'story_scene')
            _buildStoryScenes(idx, msg, item)
          else if (renderType == 'yes_no_card')
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2EA043),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: answered
                        ? null
                        : () => _onQuizOptionTap(idx, 'Yes', answer),
                    icon: const Icon(Icons.thumb_up_alt_rounded, size: 18),
                    label: const Text('YES'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDA3633),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: answered
                        ? null
                        : () => _onQuizOptionTap(idx, 'No', answer),
                    icon: const Icon(Icons.thumb_down_alt_rounded, size: 18),
                    label: const Text('NO'),
                  ),
                ),
              ],
            )
          else if (renderType == 'drawing_card')
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF3A0CA3), Color(0xFF4361EE)],
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '🎨 Drawing Studio Challenge',
                    style: TextStyle(
                      color: Color(0xFFFFD166),
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const _MiniDrawingCanvas(),
                  const SizedBox(height: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF06D6A0),
                      foregroundColor: Colors.black,
                    ),
                    onPressed: () {
                      _triggerFireworks(rewardStars);
                      _persistMessage('kid', '🎨 Completed Drawing: $title (+$rewardStars ⭐)', starsDelta: rewardStars);
                      _loadNextItem();
                    },
                    icon: const Icon(Icons.brush_rounded, size: 18),
                    label: Text('Done Drawing! (+$rewardStars ⭐)'),
                  ),
                ],
              ),
            )
          else if (renderType == 'quote_or_rhyme')
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E293B), Color(0xFF334155)],
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF38BDF8)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '✨ $subtitle',
                    style: const TextStyle(
                      color: Colors.white,
                      fontStyle: FontStyle.italic,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: () {
                      _triggerFireworks(rewardStars);
                      _loadNextItem();
                    },
                    child: Text('Next (+$rewardStars ⭐) 👉'),
                  ),
                ],
              ),
            )
          else if (renderType == 'riddle_reveal') ...[
            if (!riddleRevealed)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF7209B7),
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  final list = List<Map<String, dynamic>>.from(_messages.value);
                  list[idx] = {...msg, 'riddleRevealed': true};
                  _messages.value = list;
                  _triggerFireworks(rewardStars);
                  if (explanation.isNotEmpty) _speakNeural(explanation);
                },
                icon: const Icon(Icons.lightbulb_outline, size: 18),
                label: const Text('Tap to Reveal Answer!'),
              )
            else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F2937),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF80ED99)),
                ),
                child: Text(
                  '💡 $answer${explanation.isNotEmpty ? '\n$explanation' : ''}',
                  style: const TextStyle(color: Color(0xFF80ED99), fontSize: 13.5),
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => _loadNextItem(),
                child: const Text('Next 👉'),
              ),
            ],
          ] else if (options.isNotEmpty) ...[
            if (hint.isNotEmpty && !answered)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '💡 Hint: $hint',
                  style: const TextStyle(color: Color(0xFFFFD166), fontSize: 12),
                ),
              ),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.6,
              children: options.map((opt) {
                final label = opt['label'] ?? '';
                final isChosen = msg['chosen'] == label;
                return ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: answered && isChosen
                        ? const Color(0xFF2EA043)
                        : const Color(0xFF21262D),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: answered && isChosen
                            ? const Color(0xFF2EA043)
                            : const Color(0xFF30363D),
                      ),
                    ),
                  ),
                  onPressed: answered
                      ? null
                      : () => _onQuizOptionTap(idx, label, answer),
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12),
                  ),
                );
              }).toList(),
            ),
          ] else
            Row(
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF238636),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    _triggerFireworks(rewardStars);
                    _loadNextItem();
                  },
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: Text('Got it! (+$rewardStars ⭐)'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => _loadNextItem(),
                  child: const Text('Next 👉'),
                ),
              ],
            ),
          if ((item['id'] ?? '').toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF21262D),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '📚 Source: ${(item['category'] ?? 'study')} • ${item['id']}',
                  style: const TextStyle(color: Color(0xFF8B949E), fontSize: 11),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStoryScenes(
    int idx,
    Map<String, dynamic> msg,
    Map<String, dynamic> item,
  ) {
    final scenes = ((item['scenes'] as List?) ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    if (scenes.isEmpty) {
      return ElevatedButton(
        onPressed: () => _loadNextItem(),
        child: const Text('Next Story 👉'),
      );
    }
    final sceneIdx = (msg['sceneIndex'] is int ? msg['sceneIndex'] as int : 0)
        .clamp(0, scenes.length - 1);
    final scene = scenes[sceneIdx];
    final narration = (scene['narrationHi'] ??
            scene['narrationEn'] ??
            scene['narration'] ??
            scene['textHi'] ??
            scene['textEn'] ??
            scene['text'] ??
            '')
        .toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Scene ${sceneIdx + 1} / ${scenes.length}',
          style: const TextStyle(color: Color(0xFF58A6FF), fontSize: 12),
        ),
        const SizedBox(height: 6),
        Text(
          narration,
          style: const TextStyle(color: Colors.white, fontSize: 14),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: sceneIdx > 0
                  ? () {
                      final list =
                          List<Map<String, dynamic>>.from(_messages.value);
                      list[idx] = {
                        ...msg,
                        'sceneIndex': sceneIdx - 1,
                      };
                      _messages.value = list;
                    }
                  : null,
              child: const Text('◀ Prev'),
            ),
            ElevatedButton(
              onPressed: () {
                if (sceneIdx + 1 < scenes.length) {
                  final list =
                      List<Map<String, dynamic>>.from(_messages.value);
                  list[idx] = {
                    ...msg,
                    'sceneIndex': sceneIdx + 1,
                  };
                  _messages.value = list;
                  final nextNarration =
                      (scenes[sceneIdx + 1]['narration'] ?? '').toString();
                  if (nextNarration.isNotEmpty) _speakNeural(nextNarration);
                } else {
                  _triggerFireworks(3);
                  _loadNextItem();
                }
              },
              child: Text(
                sceneIdx + 1 < scenes.length ? 'Next ▶' : 'Finish (+3 ⭐)',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickChips() {
    if (!widget.isPuruvaAi) {
      const gifts = [
        ('🌸 Flower', '🌸 Sent you a Flower!'),
        ('🎉 Greetings', '🎉 Warm Greetings!'),
        ('⭐ Star', '⭐ Sent you a Gold Star!'),
        ('🍫 Chocolate', '🍫 Yummy Chocolate for you!'),
        ('🎈 Balloon', '🎈 Happy Balloon!'),
        ('❓ 5-Q Quiz', '__quiz__'),
      ];
      return SizedBox(
        height: 42,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          itemCount: gifts.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final (label, payload) = gifts[i];
            return ActionChip(
              backgroundColor: const Color(0xFF21262D),
              label: Text(label, style: const TextStyle(color: Colors.white)),
              onPressed: () {
                if (payload == '__quiz__') {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => FriendQuizBuilderSheet(
                      apiBaseUrl: widget.apiBaseUrl,
                      userId: widget.userId,
                      onSendQuiz: (quizSet) {
                        _appendBubble({
                          'sender': 'kid',
                          'type': 'friend_quiz',
                          'quiz': quizSet,
                        }, persist: false);
                        _persistMessage('kid', '❓ Sent 5-Question Friendship Quiz!');
                      },
                    ),
                  );
                } else {
                  _appendBubble({'sender': 'kid', 'type': 'text', 'text': payload});
                }
              },
            );
          },
        ),
      );
    }

    const chips = [
      ('👋 Namaste', 'Namaste'),
      ('🦁 Lion', 'lion'),
      ('🍎 Apple', 'apple'),
      ('🎁 Mystery', 'mystery'),
      ('👉 Next', 'next'),
    ];
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        itemCount: chips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final (label, query) = chips[i];
          return ActionChip(
            backgroundColor: const Color(0xFF21262D),
            label: Text(label, style: const TextStyle(color: Colors.white)),
            onPressed: () {
              if (query == 'next') {
                _loadNextItem();
              } else if (query == 'mystery') {
                _loadMysteryBox();
              } else {
                _handleUserText(query);
              }
            },
          );
        },
      ),
    );
  }

  Widget _buildInputBar() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        color: const Color(0xFF161B22),
        child: Row(
          children: [
            IconButton(
              icon: Icon(
                _isListening ? Icons.mic : Icons.mic_none_rounded,
                color: _isListening ? const Color(0xFFFF4D6D) : const Color(0xFF8B949E),
              ),
              onPressed: () async {
                if (_isListening) {
                  await _stt.stop();
                  if (mounted) setState(() => _isListening = false);
                  return;
                }
                final ok = await _stt.initialize();
                if (!ok || !mounted) return;
                setState(() => _isListening = true);
                await _stt.listen(
                  onResult: (res) {
                    _inputCtrl.text = res.recognizedWords;
                    if (res.finalResult && res.recognizedWords.trim().isNotEmpty) {
                      setState(() => _isListening = false);
                      _handleUserText(res.recognizedWords);
                    }
                  },
                );
              },
            ),
            Expanded(
              child: TextField(
                controller: _inputCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Type lion, apple, puzzle...',
                  hintStyle: const TextStyle(color: Color(0xFF8B949E)),
                  filled: true,
                  fillColor: const Color(0xFF0D1117),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
                onSubmitted: _handleUserText,
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.send_rounded, color: Color(0xFF58A6FF)),
              onPressed: () => _handleUserText(_inputCtrl.text),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniDrawingCanvas extends StatefulWidget {
  const _MiniDrawingCanvas();

  @override
  State<_MiniDrawingCanvas> createState() => _MiniDrawingCanvasState();
}

class _MiniDrawingCanvasState extends State<_MiniDrawingCanvas> {
  final List<(Offset?, Color)> _strokes = [];
  Color _selectedColor = const Color(0xFFFFD166);

  static const _palette = [
    Color(0xFFFF4D6D),
    Color(0xFFFFD166),
    Color(0xFF4CC9F0),
    Color(0xFF06D6A0),
    Color(0xFF9D4EDD),
    Color(0xFFFFFFFF),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: _palette.map((c) {
            final isSel = _selectedColor == c;
            return GestureDetector(
              onTap: () => setState(() => _selectedColor = c),
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSel ? Colors.white : Colors.transparent,
                    width: 2.5,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
        Container(
          height: 120,
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFF0D1117),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF58A6FF)),
          ),
          child: GestureDetector(
            onPanUpdate: (d) =>
                setState(() => _strokes.add((d.localPosition, _selectedColor))),
            onPanEnd: (_) => setState(() => _strokes.add((null, _selectedColor))),
            child: CustomPaint(
              painter: _CanvasPainter(_strokes),
              child: _strokes.isEmpty
                  ? const Center(
                      child: Text(
                        '✏️ Ungli se yahan draw karo!',
                        style: TextStyle(color: Color(0xFF8B949E), fontSize: 12),
                      ),
                    )
                  : null,
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => setState(() => _strokes.clear()),
            child: const Text('Clear', style: TextStyle(color: Colors.white70, fontSize: 12)),
          ),
        ),
      ],
    );
  }
}

class _CanvasPainter extends CustomPainter {
  final List<(Offset?, Color)> points;
  _CanvasPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < points.length - 1; i++) {
      final (p1, c1) = points[i];
      final (p2, _) = points[i + 1];
      if (p1 != null && p2 != null) {
        final p = Paint()
          ..color = c1
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(p1, p2, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CanvasPainter oldDelegate) => true;
}

class _JigsawSwapBubble extends StatefulWidget {
  final String imageUrl;
  final VoidCallback onSolved;

  const _JigsawSwapBubble({required this.imageUrl, required this.onSolved});

  @override
  State<_JigsawSwapBubble> createState() => _JigsawSwapBubbleState();
}

class _JigsawSwapBubbleState extends State<_JigsawSwapBubble> {
  List<int> _order = [1, 3, 0, 2];
  int? _selectedIdx;
  bool _solved = false;

  void _onTileTap(int idx) {
    if (_solved) return;
    if (_selectedIdx == null) {
      setState(() => _selectedIdx = idx);
      return;
    }
    if (_selectedIdx == idx) {
      setState(() => _selectedIdx = null);
      return;
    }
    setState(() {
      final tmp = _order[_selectedIdx!];
      _order[_selectedIdx!] = _order[idx];
      _order[idx] = tmp;
      _selectedIdx = null;
      if (_order[0] == 0 && _order[1] == 1 && _order[2] == 2 && _order[3] == 3) {
        _solved = true;
        widget.onSolved();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _solved ? '🎉 Jigsaw Solved!' : '👆 Kisi bhi 2 tukdon par tap karke swap karo:',
          style: TextStyle(
            color: _solved ? const Color(0xFF80ED99) : const Color(0xFFFFD166),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 4,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            childAspectRatio: 1.35,
          ),
          itemBuilder: (_, idx) {
            final piece = _order[idx];
            final row = piece ~/ 2;
            final col = piece % 2;
            final isSel = _selectedIdx == idx;
            return GestureDetector(
              onTap: () => _onTileTap(idx),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: isSel ? const Color(0xFFFFD166) : const Color(0xFF30363D),
                    width: isSel ? 2.5 : 1,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: ClipRect(
                      child: Align(
                        alignment: Alignment(col == 0 ? -1.0 : 1.0, row == 0 ? -1.0 : 1.0),
                        widthFactor: 0.5,
                        heightFactor: 0.5,
                        child: Image.network(widget.imageUrl),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
