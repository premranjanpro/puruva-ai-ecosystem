import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../services/godot_bridge_service.dart';
import '../widgets/dynamic_interactive_bottom_sheet.dart';
import 'adventure_map_screen.dart';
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
    this.personaId = 'persona_role_kids_learning',
    this.personaName = 'Puruva AI Kids Companion',
    this.personaSubtitle = 'Friend, Teacher, Storyteller & 3D Explorer',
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
                          if (!isUser && msg.mcpAction != null)
                            _buildMcpActionCard(msg.mcpAction!),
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

  Widget _buildMcpActionCard(Map<String, dynamic> action) {
    final type = (action['type'] ?? '').toString();
    if (type == 'enter_world' || action['world'] != null) {
      final worldName = (action['world'] ?? 'zoo').toString();
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: ElevatedButton.icon(
          onPressed: () {
            GodotBridgeService.instance.sendAction(action);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AdventureMapScreen()),
            );
          },
          icon: const Icon(Icons.explore_rounded, size: 16),
          label: Text(
            type == 'open_mystery_box'
                ? 'Open Mystery Box (${worldName.toUpperCase()})'
                : 'Open 3D ${worldName.toUpperCase()}',
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: widget.personaColor,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      );
    }

    if (type == 'interactive_activity') {
      final title = (action['title'] ?? 'Fun Activity').toString();
      final payload = action['payload'] is Map
          ? Map<String, dynamic>.from(action['payload'] as Map)
          : <String, dynamic>{};
      final question = (payload['question'] ?? payload['title'] ?? payload['prompt'] ?? '').toString();
      final rawOpts = payload['options'];
      final options = rawOpts is List ? rawOpts.map((e) => e.toString()).take(4).toList() : <String>[];

      return Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xff120e24),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: widget.personaColor.withOpacity(0.45)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '✨ $title',
              style: TextStyle(color: widget.personaColor, fontSize: 12, fontWeight: FontWeight.w700),
            ),
            if (question.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(question, style: const TextStyle(color: Colors.white, fontSize: 13)),
            ],
            if (action['tool'] == 'get_kids_drawing_sketch') ...[
              const SizedBox(height: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.personaColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.palette_rounded, size: 16),
                label: const Text('Open Drawing Studio 🎨', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                onPressed: () {
                  DynamicInteractiveBottomSheet.show(
                    context,
                    sheetData: {
                      'component': 'drawing_studio',
                      'title': '🎨 ${payload['title_en'] ?? 'Drawing Studio'}',
                      'subtitle': 'Tap-Fill, Brush Paint, or Blank Canvas!',
                      'sketch_id': payload['id'] ?? 'draw_house',
                      'mode': payload['mode'] ?? 'tap_fill',
                      'regions': payload['regions'] ?? [],
                    },
                    onOptionSelected: (_, msg) => _sendMessage(msg),
                  );
                },
              ),
            ] else if (options.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: options
                    .map((opt) => ActionChip(
                          label: Text(opt, style: const TextStyle(color: Colors.white, fontSize: 12)),
                          backgroundColor: widget.personaColor.withOpacity(0.28),
                          side: BorderSide(color: widget.personaColor.withOpacity(0.55)),
                          onPressed: () => _sendMessage('Mera answer hai: $opt'),
                        ))
                    .toList(),
              ),
            ],
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }
}
