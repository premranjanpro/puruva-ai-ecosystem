import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../services/api_client.dart';
import '../services/signalr_service.dart';
import 'calling_screen.dart';
import '../widgets/friend_quiz_widgets.dart';

class DirectChatMessage {
  final String id;
  final String senderId;
  final String text;
  final String messageType;
  final DateTime timestamp;
  final bool isMe;

  DirectChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    this.messageType = 'text',
    required this.timestamp,
    required this.isMe,
  });
}

class ChatGift {
  final String id;
  final String name;
  final String emoji;
  final String tagline;
  final int coins;
  final List<Color> gradient;

  const ChatGift({
    required this.id,
    required this.name,
    required this.emoji,
    required this.tagline,
    required this.coins,
    required this.gradient,
  });
}

final List<ChatGift> kChatGifts = [
  const ChatGift(
    id: 'red_rose',
    name: 'Red Velvet Rose',
    emoji: '🌹',
    tagline: 'Pure romance & heartfelt love',
    coins: 10,
    gradient: [Color(0xFFE11D48), Color(0xFF9F1239)],
  ),
  const ChatGift(
    id: 'bouquet',
    name: 'Flower Bouquet',
    emoji: '💐',
    tagline: 'Fresh blossoms to make you smile',
    coins: 25,
    gradient: [Color(0xFFEC4899), Color(0xFFC026D3)],
  ),
  const ChatGift(
    id: 'chocolates',
    name: 'Heart Chocolates',
    emoji: '🍫',
    tagline: 'Sweet delights for sweet conversations',
    coins: 15,
    gradient: [Color(0xFFD97706), Color(0xFF78350F)],
  ),
  const ChatGift(
    id: 'surprise_gift',
    name: 'Golden Gift Box',
    emoji: '🎁',
    tagline: 'Wrapped with romance & magic',
    coins: 50,
    gradient: [Color(0xFFF59E0B), Color(0xFFB45309)],
  ),
  const ChatGift(
    id: 'diamond_ring',
    name: 'Diamond Ring',
    emoji: '💍',
    tagline: 'Shining token of eternal affection',
    coins: 99,
    gradient: [Color(0xFF38BDF8), Color(0xFF6366F1)],
  ),
  const ChatGift(
    id: 'teddy_bear',
    name: 'Cuddly Teddy',
    emoji: '🧸',
    tagline: 'Warm cuddles across any distance',
    coins: 30,
    gradient: [Color(0xFFFB923C), Color(0xFFC2410C)],
  ),
  const ChatGift(
    id: 'royal_crown',
    name: 'Royal Crown',
    emoji: '👑',
    tagline: 'Royalty treatment just for you',
    coins: 75,
    gradient: [Color(0xFFFACC15), Color(0xFFA16207)],
  ),
  const ChatGift(
    id: 'love_letter',
    name: 'Love Letter',
    emoji: '💌',
    tagline: 'Words written straight from the heart',
    coins: 20,
    gradient: [Color(0xFFF43F5E), Color(0xFF991B1B)],
  ),
];

class DirectChatScreen extends StatefulWidget {
  final String hostUserId;
  final String hostUsername;
  final String? hostGender;
  final String? hostRate;
  final bool isHostOnline;

  const DirectChatScreen({
    super.key,
    required this.hostUserId,
    required this.hostUsername,
    this.hostGender,
    this.hostRate,
    this.isHostOnline = true,
  });

  @override
  State<DirectChatScreen> createState() => _DirectChatScreenState();
}

class _DirectChatScreenState extends State<DirectChatScreen> {
  final List<DirectChatMessage> _messages = [];
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isLoading = true;
  bool _isPartnerTyping = false;

  final List<String> _icebreakers = [
    'Hi! 👋',
    'Free for a quick call? 📞',
    'Loved your profile! ✨',
    'Which city are you from? 📍',
    'Chai or Coffee? ☕',
  ];

  @override
  void initState() {
    super.initState();
    _fetchHistory();
    _setupSignalRListeners();
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _setupSignalRListeners() {
    SignalRService().onDirectMessageReceived = (data) {
      if (!mounted) return;
      final senderId = data['senderId']?.toString() ?? '';
      final myId = ApiClient.user?['id']?.toString() ?? '';
      
      // Do not process if sender is self (already added locally)
      if (senderId == myId) return;

      if (senderId == widget.hostUserId) {
        final text = data['text']?.toString() ?? '';
        // Deduplicate against existing recent messages
        final isDuplicate = _messages.any((m) =>
            !m.isMe &&
            m.text == text &&
            DateTime.now().difference(m.timestamp).inSeconds.abs() < 4);
        if (isDuplicate) return;

        setState(() {
          _messages.add(DirectChatMessage(
            id: data['id']?.toString() ?? UniqueKey().toString(),
            senderId: senderId,
            text: text,
            messageType: data['messageType']?.toString() ?? 'text',
            timestamp: DateTime.now(),
            isMe: false,
          ));
        });
        _scrollToBottom();
      }
    };

    SignalRService().onUserTyping = (senderId, isTyping) {
      if (!mounted) return;
      if (senderId == widget.hostUserId) {
        setState(() => _isPartnerTyping = isTyping);
      }
    };
  }

  Future<void> _fetchHistory() async {
    try {
      final res = await http.get(
        Uri.parse('${ApiClient.baseUrl}/api/chat/messages/${widget.hostUserId}'),
        headers: ApiClient.headers,
      ).timeout(const Duration(seconds: 4));

      if (res.statusCode == 200) {
        final List<dynamic> data = jsonDecode(res.body);
        final myId = ApiClient.user?['id']?.toString() ?? '';

        final loaded = data.map<DirectChatMessage>((m) {
          final sId = m['sender_id']?.toString() ?? '';
          return DirectChatMessage(
            id: m['id']?.toString() ?? UniqueKey().toString(),
            senderId: sId,
            text: m['text']?.toString() ?? '',
            messageType: m['message_type']?.toString() ?? 'text',
            timestamp: DateTime.tryParse(m['created_at']?.toString() ?? '') ?? DateTime.now(),
            isMe: sId == myId,
          );
        }).toList();

        // Deduplicate messages by ID and content proximity
        final seenKeys = <String>{};
        final List<DirectChatMessage> deduplicated = [];
        for (final m in loaded) {
          final key = '${m.senderId}_${m.text}_${m.timestamp.millisecondsSinceEpoch ~/ 4000}';
          if (!seenKeys.contains(m.id) && !seenKeys.contains(key)) {
            seenKeys.add(m.id);
            seenKeys.add(key);
            deduplicated.add(m);
          }
        }

        if (mounted) {
          setState(() {
            _messages.clear();
            _messages.addAll(deduplicated);
            _isLoading = false;
          });
          _scrollToBottom();
        }
        return;
      }
    } catch (e) {
      print('[DirectChat] Error fetching history: $e');
    }

    if (mounted) setState(() => _isLoading = false);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 60,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage(String text) async {
    final clean = text.trim();
    if (clean.isEmpty) return;

    _textController.clear();
    final myId = ApiClient.user?['id']?.toString() ?? '';

    setState(() {
      _messages.add(DirectChatMessage(
        id: UniqueKey().toString(),
        senderId: myId,
        text: clean,
        timestamp: DateTime.now(),
        isMe: true,
      ));
    });
    _scrollToBottom();

    try {
      HapticFeedback.lightImpact();
    } catch (_) {}

    // Send via SignalR (SignalR automatically saves to DB and dispatches in CallHub.cs)
    final sentViaSignalR = await SignalRService().sendDirectMessage(widget.hostUserId, clean);

    // Fallback sync to REST only if SignalR is offline
    if (!sentViaSignalR) {
      try {
        await http.post(
          Uri.parse('${ApiClient.baseUrl}/api/chat/send'),
          headers: ApiClient.headers,
          body: jsonEncode({
            'RecipientId': widget.hostUserId,
            'Text': clean,
            'MessageType': 'text',
          }),
        );
      } catch (_) {}
    }
  }

  Future<void> _sendGift(ChatGift gift) async {
    final myId = ApiClient.user?['id']?.toString() ?? '';
    final payload = jsonEncode({
      'type': 'gift',
      'giftId': gift.id,
      'giftName': gift.name,
      'emoji': gift.emoji,
      'tagline': gift.tagline,
      'coins': gift.coins,
    });
    final giftText = '[GIFT]:$payload';

    setState(() {
      _messages.add(DirectChatMessage(
        id: UniqueKey().toString(),
        senderId: myId,
        text: giftText,
        messageType: 'gift',
        timestamp: DateTime.now(),
        isMe: true,
      ));
    });
    _scrollToBottom();

    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}

    // Send via SignalR
    final sentViaSignalR = await SignalRService().sendDirectMessage(widget.hostUserId, giftText);

    // Fallback sync to REST
    if (!sentViaSignalR) {
      try {
        await http.post(
          Uri.parse('${ApiClient.baseUrl}/api/chat/send'),
          headers: ApiClient.headers,
          body: jsonEncode({
            'RecipientId': widget.hostUserId,
            'Text': giftText,
            'MessageType': 'gift',
          }),
        );
      } catch (_) {}
    }
  }

  void _showGiftBottomSheet(BuildContext context, Color accentColor) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          height: 450,
          padding: const EdgeInsets.all(18),
          decoration: const BoxDecoration(
            color: Color(0xFF160E2A),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: [
              BoxShadow(color: Colors.black54, blurRadius: 20, offset: Offset(0, -4)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Text(
                    'Send Romantic Gift 💖',
                    style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amberAccent.withOpacity(0.4)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('🪙', style: TextStyle(fontSize: 12)),
                        SizedBox(width: 4),
                        Text('Gift Zone', style: TextStyle(color: Colors.amberAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Send roses, flower bouquets and romantic treats to ${widget.hostUsername} ✨',
                style: TextStyle(color: Colors.white.withOpacity(0.65), fontSize: 11.5),
              ),
              const SizedBox(height: 16),

              // Gift grid
              Expanded(
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.76,
                  ),
                  itemCount: kChatGifts.length,
                  itemBuilder: (context, idx) {
                    final gift = kChatGifts[idx];
                    return GestureDetector(
                      onTap: () {
                        Navigator.pop(ctx);
                        _sendGift(gift);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: gift.gradient.first,
                            duration: const Duration(seconds: 2),
                            content: Row(
                              children: [
                                Text(gift.emoji, style: const TextStyle(fontSize: 22)),
                                const SizedBox(width: 10),
                                Text('Sent ${gift.name} to ${widget.hostUsername}! 💖'),
                              ],
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white.withOpacity(0.12)),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(colors: gift.gradient),
                                boxShadow: [
                                  BoxShadow(
                                    color: gift.gradient.first.withOpacity(0.4),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Text(gift.emoji, style: const TextStyle(fontSize: 22)),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              gift.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '🪙 ${gift.coins}',
                              style: const TextStyle(color: Colors.amberAccent, fontSize: 10, fontWeight: FontWeight.w800),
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

  @override
  Widget build(BuildContext context) {
    final isFemale = (widget.hostGender ?? '').toLowerCase().contains('fem');
    final accentColor = isFemale ? const Color(0xFFEC4899) : const Color(0xFF3B82F6);

    return Scaffold(
      backgroundColor: const Color(0xFF090614),
      appBar: AppBar(
        backgroundColor: const Color(0xFF130E26),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Stack(
              children: [
                CircleAvatar(
                  radius: 19,
                  backgroundColor: accentColor.withOpacity(0.2),
                  child: Text(
                    widget.hostUsername.isNotEmpty ? widget.hostUsername[0].toUpperCase() : '?',
                    style: TextStyle(color: accentColor, fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: widget.isHostOnline ? const Color(0xFF10B981) : Colors.grey,
                      border: Border.all(color: const Color(0xFF130E26), width: 1.5),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.hostUsername,
                    style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    _isPartnerTyping
                        ? 'typing...'
                        : (widget.isHostOnline ? 'Online • Ready to chat' : 'Offline'),
                    style: TextStyle(
                      color: _isPartnerTyping ? accentColor : Colors.white54,
                      fontSize: 11,
                      fontWeight: _isPartnerTyping ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.quiz_outlined, color: Colors.white),
            tooltip: '5-Question Friendship Quiz',
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => FriendQuizBuilderSheet(
                  apiBaseUrl: ApiClient.baseUrl,
                  userId: _myUserId ?? 'user',
                  onSendQuiz: (quizSet) {
                    _sendMessage('❓ Sent 5-Question Quiz: ${quizSet['title'] ?? 'How Well Do You Know Me?'}');
                  },
                ),
              );
            },
          ),
          // Direct voice call button
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(7),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
              ),
              child: const Icon(Icons.phone_rounded, color: Colors.white, size: 17),
            ),
            tooltip: 'Call Now',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CallingScreen(
                    hostUserId: widget.hostUserId,
                    username: widget.hostUsername,
                    rate: widget.hostRate ?? '₹3/min',
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Quick Icebreakers Pill Bar
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: _icebreakers.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (ctx, i) {
                  final text = _icebreakers[i];
                  return GestureDetector(
                    onTap: () => _sendMessage(text),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: Colors.white.withOpacity(0.06),
                        border: Border.all(color: Colors.white.withOpacity(0.12)),
                      ),
                      child: Center(
                        child: Text(
                          text,
                          style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Chat Messages Stream
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator(color: Colors.purpleAccent))
                  : _messages.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.chat_bubble_outline_rounded, size: 48, color: Colors.white.withOpacity(0.2)),
                              const SizedBox(height: 10),
                              Text(
                                'Start the conversation with ${widget.hostUsername}!\nTap any icebreaker above or type below.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12.5),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.all(16),
                          itemCount: _messages.length,
                          itemBuilder: (ctx, i) {
                            final msg = _messages[i];
                            return _buildMessageBubble(msg, accentColor);
                          },
                        ),
            ),

            // Quick Flower & Rose Ticker Strip
            Container(
              height: 38,
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF0F0B1E),
                border: Border(top: BorderSide(color: Colors.white.withOpacity(0.05))),
              ),
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                children: [
                  GestureDetector(
                    onTap: () => _showGiftBottomSheet(context, accentColor),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: const LinearGradient(colors: [Color(0xFFEC4899), Color(0xFF8B5CF6)]),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('🎁', style: TextStyle(fontSize: 13)),
                          SizedBox(width: 4),
                          Text('Gifts', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                  ...kChatGifts.take(5).map((gift) {
                    return GestureDetector(
                      onTap: () {
                        _sendGift(gift);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: gift.gradient.first,
                            duration: const Duration(seconds: 2),
                            content: Row(
                              children: [
                                Text(gift.emoji, style: const TextStyle(fontSize: 20)),
                                const SizedBox(width: 8),
                                Text('Sent ${gift.name} to ${widget.hostUsername}! 💖'),
                              ],
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.white.withOpacity(0.12)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(gift.emoji, style: const TextStyle(fontSize: 14)),
                            const SizedBox(width: 4),
                            Text(gift.name, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ],
              ),
            ),

            // Message Input Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF130E26),
                border: Border(top: BorderSide(color: Colors.white.withOpacity(0.08))),
              ),
              child: Row(
                children: [
                  // Romantic Gift Button
                  GestureDetector(
                    onTap: () => _showGiftBottomSheet(context, accentColor),
                    child: Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFFEC4899), Color(0xFFF43F5E)],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.pinkAccent.withOpacity(0.35),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Text('🎁', style: TextStyle(fontSize: 16)),
                    ),
                  ),
                  const SizedBox(width: 8),

                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        color: Colors.white.withOpacity(0.07),
                        border: Border.all(color: Colors.white.withOpacity(0.1)),
                      ),
                      child: TextField(
                        controller: _textController,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: 'Type your message...',
                          hintStyle: TextStyle(color: Colors.white.withOpacity(0.35), fontSize: 13),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          border: InputBorder.none,
                        ),
                        onSubmitted: _sendMessage,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => _sendMessage(_textController.text),
                    child: Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [accentColor, accentColor.withOpacity(0.75)],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: accentColor.withOpacity(0.4),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          )
                        ],
                      ),
                      child: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(DirectChatMessage msg, Color accentColor) {
    if (msg.messageType == 'gift' || msg.text.startsWith('[GIFT]:')) {
      return _buildGiftBubble(msg, accentColor);
    }

    final timeStr = '${msg.timestamp.hour.toString().padLeft(2, '0')}:${msg.timestamp.minute.toString().padLeft(2, '0')}';

    return Align(
      alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(msg.isMe ? 18 : 4),
            bottomRight: Radius.circular(msg.isMe ? 4 : 18),
          ),
          gradient: msg.isMe
              ? LinearGradient(colors: [accentColor, accentColor.withOpacity(0.85)])
              : null,
          color: msg.isMe ? null : const Color(0xFF1E1738),
          border: msg.isMe ? null : Border.all(color: Colors.white.withOpacity(0.08)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 6,
              offset: const Offset(0, 2),
            )
          ],
        ),
        child: Column(
          crossAxisAlignment: msg.isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              msg.text,
              style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.3),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  timeStr,
                  style: TextStyle(
                    color: msg.isMe ? Colors.white70 : Colors.white38,
                    fontSize: 10,
                  ),
                ),
                if (msg.isMe) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.done_all_rounded, size: 13, color: Colors.white70),
                ]
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGiftBubble(DirectChatMessage msg, Color accentColor) {
    String giftName = 'Special Gift';
    String emoji = '🎁';
    String tagline = 'Sent with love & warmth';
    int coins = 10;
    List<Color> gradient = [const Color(0xFFEC4899), const Color(0xFF8B5CF6)];

    try {
      if (msg.text.startsWith('[GIFT]:')) {
        final jsonPart = msg.text.substring('[GIFT]:'.length);
        final map = jsonDecode(jsonPart);
        giftName = map['giftName'] ?? giftName;
        emoji = map['emoji'] ?? emoji;
        tagline = map['tagline'] ?? tagline;
        coins = map['coins'] is int ? map['coins'] : int.tryParse(map['coins'].toString()) ?? coins;
      }
      final matched = kChatGifts.firstWhere((g) => g.emoji == emoji || g.name == giftName, orElse: () => kChatGifts[0]);
      gradient = matched.gradient;
    } catch (_) {}

    final timeStr = '${msg.timestamp.hour.toString().padLeft(2, '0')}:${msg.timestamp.minute.toString().padLeft(2, '0')}';

    return Align(
      alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(msg.isMe ? 20 : 4),
            bottomRight: Radius.circular(msg.isMe ? 4 : 20),
          ),
          gradient: LinearGradient(
            colors: [
              gradient[0].withOpacity(0.85),
              gradient[1].withOpacity(0.95),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: Colors.white.withOpacity(0.25), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: gradient[0].withOpacity(0.4),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Sender pill
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.card_giftcard_rounded, size: 11, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(
                        msg.isMe ? 'You sent a Gift' : '${widget.hostUsername} sent a Gift',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Text(
                  '🪙 $coins',
                  style: const TextStyle(color: Colors.amberAccent, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Large visual representation (Flower, Rose, Gift)
            Center(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.white.withOpacity(0.2),
                      blurRadius: 16,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Text(
                  emoji,
                  style: const TextStyle(fontSize: 44),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Gift Name & Tagline
            Center(
              child: Text(
                giftName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.2,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Center(
              child: Text(
                tagline,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.85),
                  fontSize: 11.5,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Timestamp and checkmark
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  timeStr,
                  style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 10),
                ),
                if (msg.isMe) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.done_all_rounded, size: 13, color: Colors.white),
                ]
              ],
            ),
          ],
        ),
      ),
    );
  }
}
