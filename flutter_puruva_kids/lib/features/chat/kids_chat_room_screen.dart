import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:http/http.dart' as http;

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
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final ValueNotifier<List<Map<String, dynamic>>> _messages = ValueNotifier([]);
  final ValueNotifier<int> _stars = ValueNotifier(0);
  final ValueNotifier<bool> _showFireworks = ValueNotifier(false);
  int _turnCount = 0;

  String get _peerId => widget.isPuruvaAi ? 'puruva_ai' : widget.title.trim().toLowerCase();

  @override
  void initState() {
    super.initState();
    _tts.setLanguage('hi-IN').catchError((_) {});
    _loadHistoryAndStart();
  }

  Future<void> _loadHistoryAndStart() async {
    try {
      final res = await http.get(Uri.parse(
          '${widget.apiBaseUrl}/api/kids/chat/history?userId=${Uri.encodeComponent(widget.userId)}&peerId=${Uri.encodeComponent(_peerId)}'));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final savedStars = (data['totalStars'] is int) ? data['totalStars'] as int : 0;
        _stars.value = savedStars;
        final rawList = (data['messages'] as List?) ?? [];
        if (rawList.isNotEmpty) {
          _messages.value = rawList
              .map((e) => {
                    'sender': (e['sender'] ?? 'ai').toString(),
                    'type': 'text',
                    'text': (e['text'] ?? '').toString(),
                  })
              .where((m) => (m['text'] as String).isNotEmpty)
              .toList();
        }
      }
    } catch (_) {}

    if (!mounted) return;
    if (widget.isPuruvaAi) {
      if (_messages.value.isEmpty) {
        _speakAndAppend('Namaste Champ! 🎉 Chalo aaj mazedar puzzles aur study games khelte hain!');
      }
      _loadNextItem();
    } else if (_messages.value.isEmpty) {
      _appendBubble({'sender': 'ai', 'type': 'text', 'text': 'Hi! ${widget.title} is online. Tap 📞 or 📹 above to call!'}, persist: false);
    }
  }

  Future<void> _persistMessage(String sender, String text, {int starsDelta = 0}) async {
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

  @override
  void dispose() {
    _tts.stop();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    _messages.dispose();
    _stars.dispose();
    _showFireworks.dispose();
    super.dispose();
  }

  Future<void> _speakAndAppend(String text) async {
    _appendBubble({'sender': 'ai', 'type': 'text', 'text': text});
    try {
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {}
  }

  void _appendBubble(Map<String, dynamic> msg, {bool persist = true, int starsDelta = 0}) {
    _messages.value = [..._messages.value, msg];
    if (persist && msg['type'] == 'text') {
      _persistMessage(
        (msg['sender'] ?? 'ai').toString(),
        (msg['text'] ?? '').toString(),
        starsDelta: starsDelta,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _loadNextItem() async {
    _turnCount++;
    if (_turnCount % 4 == 0) {
      try {
        final mRes = await http.get(Uri.parse('${widget.apiBaseUrl}/api/kids/mystery-boxes/next?userId=${Uri.encodeComponent(widget.userId)}'));
        if (mRes.statusCode == 200) {
          final mData = jsonDecode(mRes.body);
          if (mData['available'] == true && mData['box'] != null) {
            _appendBubble({'sender': 'ai', 'type': 'mystery_box', 'box': Map<String, dynamic>.from(mData['box'])});
            await _tts.speak('Surprise! Ek Mystery Box aaya hai! Tap karke kholo!');
            return;
          }
        }
      } catch (_) {}
    }
    try {
      final res = await http.get(Uri.parse('${widget.apiBaseUrl}/api/kids/chat/next-item?userId=${Uri.encodeComponent(widget.userId)}'));
      if (res.statusCode == 200) {
        final item = jsonDecode(res.body) as Map<String, dynamic>;
        _appendBubble({'sender': 'ai', 'type': 'study_item', 'item': item});
        final prompt = (item['promptText'] ?? item['title'] ?? '').toString();
        if (prompt.isNotEmpty) {
          await _tts.speak(prompt);
        }
      }
    } catch (_) {}
  }

  Future<void> _handleAnswer(Map<String, dynamic> item, String answerText, bool isCorrect) async {
    _appendBubble({'sender': 'user', 'type': 'text', 'text': answerText});
    if (isCorrect) {
      _stars.value += 2;
      _showFireworks.value = true;
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) _showFireworks.value = false;
      });
      await _speakAndAppend('🎆 Shabash Champ! Bilkul sahi jawab! +2 ⭐ mile!');
    } else {
      await _speakAndAppend('Oops! Koi baat nahi, chalo next dekhte hain 😊');
    }

    try {
      await http.post(
        Uri.parse('${widget.apiBaseUrl}/api/kids/chat/answer'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'userId': widget.userId,
          'itemId': item['id']?.toString() ?? '',
          'domain': item['domain']?.toString() ?? '',
          'answerText': answerText,
          'isCorrect': isCorrect,
          'rewardStars': 2,
        }),
      );
    } catch (_) {}

    if (widget.isPuruvaAi) {
      await Future.delayed(const Duration(milliseconds: 600));
      if (mounted) _loadNextItem();
    }
  }

  Future<void> _sendText([String? preset]) async {
    final txt = (preset ?? _inputCtrl.text).trim();
    if (txt.isEmpty) return;
    _inputCtrl.clear();
    _appendBubble({'sender': 'user', 'type': 'text', 'text': txt});
    if (!widget.isPuruvaAi) return;

    final lower = txt.toLowerCase();
    if (lower.contains('call ') || lower.contains('call my friend')) {
      final friendName = txt.replaceAll(RegExp(r'call( my friend)?', caseSensitive: false), '').trim();
      final target = friendName.isEmpty ? 'Friend' : friendName;
      await _speakAndAppend('Chalo $target ko call lagate hain! 📞');
      _appendBubble({'sender': 'ai', 'type': 'call_friend', 'friend': target});
      return;
    }

    try {
      final sRes = await http.get(Uri.parse('${widget.apiBaseUrl}/api/kids/chat/search?q=${Uri.encodeComponent(txt)}'));
      if (sRes.statusCode == 200) {
        final item = jsonDecode(sRes.body) as Map<String, dynamic>;
        _appendBubble({'sender': 'ai', 'type': 'study_item', 'item': item});
        final prompt = (item['promptText'] ?? item['title'] ?? '').toString();
        if (prompt.isNotEmpty) await _tts.speak(prompt);
        return;
      }
    } catch (_) {}

    await _speakAndAppend('Wah! "$txt" — chalo next dekhte hain!');
    _loadNextItem();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1120),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1B4B),
        title: Text(widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(icon: const Icon(Icons.call), onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('📞 Starting Audio Call...')))),
          IconButton(icon: const Icon(Icons.videocam), onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('📹 Starting Video Call...')))),
          ValueListenableBuilder<int>(
            valueListenable: _stars,
            builder: (_, s, __) => Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(child: Text('⭐ $s', style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold))),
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
                  builder: (_, list, __) => ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.all(12),
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final m = list[i];
                      final isUser = m['sender'] == 'user';
                      if (m['type'] == 'call_friend') {
                        final fname = m['friend']?.toString() ?? 'Friend';
                        return Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: const Color(0xFF1E293B), borderRadius: BorderRadius.circular(16)),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('📞 Call $fname', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
                                      icon: const Icon(Icons.call, size: 16, color: Colors.white),
                                      label: const Text('Audio Call', style: TextStyle(color: Colors.white)),
                                      onPressed: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('📞 Calling $fname (Audio)...'))),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4F46E5)),
                                      icon: const Icon(Icons.videocam, size: 16, color: Colors.white),
                                      label: const Text('Video Call', style: TextStyle(color: Colors.white)),
                                      onPressed: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('📹 Calling $fname (Video)...'))),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      if (m['type'] == 'mystery_box') {
                        final box = m['box'] as Map<String, dynamic>;
                        return GestureDetector(
                          onTap: () async {
                            try {
                              await http.post(
                                Uri.parse('${widget.apiBaseUrl}/api/kids/mystery-boxes/claim'),
                                headers: {'Content-Type': 'application/json'},
                                body: jsonEncode({'userId': widget.userId, 'mysteryBoxId': box['id']}),
                              );
                            } catch (_) {}
                            final reward = (box['rewardStars'] is int) ? box['rewardStars'] as int : 5;
                            _stars.value += reward;
                            _showFireworks.value = true;
                            Future.delayed(const Duration(seconds: 2), () {
                              if (mounted) _showFireworks.value = false;
                            });
                            await _speakAndAppend('🎆 ${box['badgeEmoji'] ?? '🎁'} ${box['surpriseMessage']} (+$reward ⭐)');
                            _loadNextItem();
                          },
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFD97706)]),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(child: Text('${box['badgeEmoji'] ?? '🎁'} ${box['title']} — Tap to Open!', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold))),
                                Text('+${box['rewardStars'] ?? 5} ⭐', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900)),
                              ],
                            ),
                          ),
                        );
                      }
                      if (m['type'] == 'study_item') {
                        final item = m['item'] as Map<String, dynamic>;
                        return _StudyChatBubble(item: item, onAnswer: _handleAnswer);
                      }
                      return Align(
                        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: isUser ? const Color(0xFF4F46E5) : const Color(0xFF1E293B),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(m['text']?.toString() ?? '', style: const TextStyle(color: Colors.white, fontSize: 14)),
                        ),
                      );
                    },
                  ),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    ActionChip(label: const Text('👋 Namaste'), onPressed: () => _sendText('👋 Namaste!')),
                    const SizedBox(width: 6),
                    ActionChip(label: const Text('🎁 Send ⭐'), onPressed: () => _sendText('🎁 Sent 2 ⭐ Rewards!')),
                    const SizedBox(width: 6),
                    ActionChip(label: const Text('🎉'), onPressed: () => _sendText('🎉')),
                    const SizedBox(width: 6),
                    ActionChip(label: const Text('🦁'), onPressed: () => _sendText('🦁')),
                    const SizedBox(width: 6),
                    ActionChip(label: const Text('❤️'), onPressed: () => _sendText('❤️')),
                  ],
                ),
              ),
              Container(
                color: const Color(0xFF1E293B),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Row(
                  children: [
                    IconButton(icon: const Icon(Icons.mic, color: Colors.cyanAccent), onPressed: () => _sendText('🎤 Voice reply')),
                    Expanded(
                      child: TextField(
                        controller: _inputCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(hintText: 'Type or tap an option...', hintStyle: TextStyle(color: Colors.white54), border: InputBorder.none),
                        onSubmitted: (_) => _sendText(),
                      ),
                    ),
                    IconButton(icon: const Icon(Icons.send, color: Color(0xFF818CF8)), onPressed: _sendText),
                  ],
                ),
              ),
            ],
          ),
          ValueListenableBuilder<bool>(
            valueListenable: _showFireworks,
            builder: (_, show, __) => show
                ? IgnorePointer(
                    child: Container(
                      alignment: Alignment.center,
                      child: const Text('🎆✨🎉⭐🎉✨🎆', style: TextStyle(fontSize: 42)),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _StudyChatBubble extends StatelessWidget {
  final Map<String, dynamic> item;
  final Future<void> Function(Map<String, dynamic> item, String answerText, bool isCorrect) onAnswer;

  const _StudyChatBubble({required this.item, required this.onAnswer});

  @override
  Widget build(BuildContext context) {
    final title = (item['title'] ?? 'Study Activity').toString();
    final prompt = (item['promptText'] ?? '').toString();
    final img = (item['imageUrl'] ?? '').toString();
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 310),
        decoration: BoxDecoration(color: const Color(0xFF1E293B), borderRadius: BorderRadius.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${item['emoji'] ?? '🌟'} $title', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14.5)),
            if (prompt.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(prompt, style: const TextStyle(color: Colors.white70, fontSize: 13)),
            ],
            if (img.startsWith('http')) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(img, height: 130, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
            ],
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 3.1,
              children: [
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A), padding: EdgeInsets.zero),
                  onPressed: () => onAnswer(item, '✅ $title', true),
                  child: Text('✅ $title', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF334155), padding: EdgeInsets.zero),
                  onPressed: () => onAnswer(item, '🤔 Hint Please', false),
                  child: const Text('🤔 Hint', style: TextStyle(color: Colors.white, fontSize: 12)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4F46E5), padding: EdgeInsets.zero),
                  onPressed: () => onAnswer(item, '🔊 Speak Again', true),
                  child: const Text('🔊 Repeat', style: TextStyle(color: Colors.white, fontSize: 12)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0284C7), padding: EdgeInsets.zero),
                  onPressed: () => onAnswer(item, '👉 Next Item', true),
                  child: const Text('👉 Next', style: TextStyle(color: Colors.white, fontSize: 12)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
