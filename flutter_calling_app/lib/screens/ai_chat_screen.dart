import 'package:flutter/material.dart';
import '../games/game_registry.dart';
import '../services/api_client.dart';
import 'ai_talk_screen.dart';

class AiChatMessage {
  final String id;
  final String role; // 'user' or 'assistant'
  final String content;
  final DateTime timestamp;
  final Map<String, dynamic>? mcpAction;

  AiChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.timestamp,
    this.mcpAction,
  });
}

class AiChatScreen extends StatefulWidget {
  final String personaId;
  final String personaName;
  final String personaSubtitle;
  final IconData personaIcon;
  final Color personaColor;

  const AiChatScreen({
    super.key,
    this.personaId = 'persona_role_companion',
    this.personaName = 'Pruva AI Companion',
    this.personaSubtitle = 'Adaptive Voice & Text Companion',
    this.personaIcon = Icons.auto_awesome_rounded,
    this.personaColor = const Color(0xff6366f1),
  });

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final List<AiChatMessage> _messages = [];
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isSending = false;

  final List<String> _quickPrompts = [
    'Namaste! Kaise ho aap? 😊',
    'Refer and earn program kya hai? 🎁',
    'Koi accha sa Hindi song batao 🎵',
    'Ek choti si motivational story sunao 📖',
  ];

  @override
  void initState() {
    super.initState();
    // Add initial persona greeting
    _messages.add(
      AiChatMessage(
        id: 'initial_msg',
        role: 'assistant',
        content: 'Namaste! Main ${widget.personaName} hoon. Call ke baad bhi aap yahan mujhse text chat kar sakte hain. Aaj main aapki kya madad kar sakti hoon?',
        timestamp: DateTime.now(),
      ),
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage(String text) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty || _isSending) return;

    final userMsg = AiChatMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      role: 'user',
      content: cleanText,
      timestamp: DateTime.now(),
    );

    setState(() {
      _messages.add(userMsg);
      _isSending = true;
    });
    _textController.clear();
    _scrollToBottom();

    try {
      final res = await ApiClient.post('/api/ai/text-chat', {
        'personaId': widget.personaId,
        'message': cleanText,
        'userId': ApiClient.user?['id'],
      });

      final reply = res['reply']?.toString() ?? 'Main aapki baat samajh rahi hoon! Call history se wapas call bhi kar sakte hain.';
      final rawMcp = res['mcp_action'];
      final mcpAction = rawMcp is Map ? Map<String, dynamic>.from(rawMcp) : null;
      if (mounted) {
        setState(() {
          _messages.add(
            AiChatMessage(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              role: 'assistant',
              content: reply,
              timestamp: DateTime.now(),
              mcpAction: mcpAction,
            ),
          );
          _isSending = false;
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(
            AiChatMessage(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              role: 'assistant',
              content: 'Aapka message mil gaya! Thodi der me wapas baat karte hain.',
              timestamp: DateTime.now(),
            ),
          );
          _isSending = false;
        });
        _scrollToBottom();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xff080712),
      appBar: AppBar(
        backgroundColor: const Color(0xff120e24),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.personaColor.withOpacity(0.2),
                border: Border.all(color: widget.personaColor.withOpacity(0.5)),
              ),
              child: Icon(widget.personaIcon, color: widget.personaColor, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.personaName,
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xff10b981)),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Online • AI Companion',
                        style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xff10b981).withOpacity(0.2),
                border: Border.all(color: const Color(0xff10b981).withOpacity(0.5)),
              ),
              child: const Icon(Icons.phone_in_talk_rounded, color: Color(0xff34d399), size: 18),
            ),
            tooltip: 'Call AI Persona',
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const AiTalkScreen()));
            },
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Messages List
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                itemCount: _messages.length,
                itemBuilder: (context, index) {
                  final msg = _messages[index];
                  final isUser = msg.role == 'user';
                  final timeStr = '${msg.timestamp.hour.toString().padLeft(2, '0')}:${msg.timestamp.minute.toString().padLeft(2, '0')}';

                  return Align(
                    alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      decoration: BoxDecoration(
                        color: isUser
                            ? const Color(0xff6366f1)
                            : const Color(0xff1e1a38),
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(16),
                          topRight: const Radius.circular(16),
                          bottomLeft: Radius.circular(isUser ? 16 : 4),
                          bottomRight: Radius.circular(isUser ? 4 : 16),
                        ),
                        border: Border.all(
                          color: isUser
                              ? const Color(0xff818cf8).withOpacity(0.5)
                              : Colors.white.withOpacity(0.08),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 6,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            msg.content,
                            style: TextStyle(
                              color: isUser ? Colors.white : const Color(0xfff1f5f9),
                              fontSize: 14.5,
                              height: 1.35,
                            ),
                          ),
                          if (!isUser && msg.mcpAction?['type'] == 'game_invite' && msg.mcpAction?['game'] is Map) ...[
                            const SizedBox(height: 10),
                            Builder(
                              builder: (ctx) {
                                final gameMap = Map<String, dynamic>.from(msg.mcpAction!['game'] as Map);
                                final gameId = gameMap['id']?.toString() ?? '';
                                final gameTitle = gameMap['title']?.toString() ?? 'Play Game';
                                final match = GameRegistry.allGames.where((g) => g.id == gameId).toList();
                                if (match.isEmpty) return const SizedBox.shrink();
                                return ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.push(
                                      ctx,
                                      MaterialPageRoute(builder: (_) => match.first.buildGameScreen(ctx)),
                                    );
                                  },
                                  icon: const Icon(Icons.sports_esports_rounded, size: 16),
                                  label: Text('Play $gameTitle'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: widget.personaColor,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                );
                              },
                            ),
                          ],
                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.bottomRight,
                            child: Text(
                              timeStr,
                              style: TextStyle(
                                color: isUser ? Colors.white70 : Colors.white38,
                                fontSize: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            // Typing Indicator
            if (_isSending)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xff1e1a38),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(strokeWidth: 2, color: widget.personaColor),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${widget.personaName} is typing...',
                            style: const TextStyle(color: Colors.white60, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

            // Quick Prompt Suggestions
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: _quickPrompts.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final prompt = _quickPrompts[idx];
                  return GestureDetector(
                    onTap: () => _sendMessage(prompt),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withOpacity(0.12)),
                      ),
                      child: Center(
                        child: Text(
                          prompt,
                          style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),

            // Input Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xff120e24),
                border: Border(top: BorderSide(color: Colors.white.withOpacity(0.08))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xff1e1a38),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.white.withOpacity(0.12)),
                      ),
                      child: TextField(
                        controller: _textController,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        decoration: const InputDecoration(
                          hintText: 'Type your message here...',
                          hintStyle: TextStyle(color: Colors.white38, fontSize: 13.5),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 11),
                        ),
                        onSubmitted: _sendMessage,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => _sendMessage(_textController.text),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xff6366f1), Color(0xff8b5cf6)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xff6366f1).withOpacity(0.4),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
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
}
