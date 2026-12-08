import 'package:flutter/material.dart';
import '../services/kids_sheet_coordinator.dart';

class InCallChatMessage {
  final String id;
  final String sender;
  final bool isMe;
  final String? text;
  final String? greetingEmoji;
  final String? greetingLabel;
  final bool isQuestion;
  final String? questionText;
  final List<String>? questionOptions;
  final Map<int, List<String>>? votes; // optionIndex -> list of voter names
  final DateTime timestamp;

  InCallChatMessage({
    required this.id,
    required this.sender,
    required this.isMe,
    this.text,
    this.greetingEmoji,
    this.greetingLabel,
    this.isQuestion = false,
    this.questionText,
    this.questionOptions,
    this.votes,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  InCallChatMessage copyWithVote(int optionIndex, String voterName) {
    final updatedVotes = Map<int, List<String>>.from(votes ?? {});
    // Remove previous vote from this voter if any
    for (final key in updatedVotes.keys) {
      updatedVotes[key] = List<String>.from(updatedVotes[key]!)..remove(voterName);
    }
    updatedVotes.putIfAbsent(optionIndex, () => []);
    updatedVotes[optionIndex] = List<String>.from(updatedVotes[optionIndex]!)..add(voterName);

    return InCallChatMessage(
      id: id,
      sender: sender,
      isMe: isMe,
      text: text,
      greetingEmoji: greetingEmoji,
      greetingLabel: greetingLabel,
      isQuestion: isQuestion,
      questionText: questionText,
      questionOptions: questionOptions,
      votes: updatedVotes,
      timestamp: timestamp,
    );
  }
}

class InCallChatSheet extends StatefulWidget {
  final String currentUserName;
  final String partnerName;
  final List<InCallChatMessage> messages;
  final Function(String text) onSendText;
  final Function(String emoji, String label) onSendGreeting;
  final Function(String question, List<String> options) onSendQuestion;
  final Function(String questionId, int optionIndex) onVoteQuestion;

  const InCallChatSheet({
    super.key,
    required this.currentUserName,
    required this.partnerName,
    required this.messages,
    required this.onSendText,
    required this.onSendGreeting,
    required this.onSendQuestion,
    required this.onVoteQuestion,
  });

  static void show(
    BuildContext context, {
    required String currentUserName,
    required String partnerName,
    required List<InCallChatMessage> messages,
    required Function(String text) onSendText,
    required Function(String emoji, String label) onSendGreeting,
    required Function(String question, List<String> options) onSendQuestion,
    required Function(String questionId, int optionIndex) onVoteQuestion,
  }) {
    KidsSheetCoordinator.instance.show(
      context: context,
      sheetId: 'in_call_chat',
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => InCallChatSheet(
        currentUserName: currentUserName,
        partnerName: partnerName,
        messages: messages,
        onSendText: onSendText,
        onSendGreeting: onSendGreeting,
        onSendQuestion: onSendQuestion,
        onVoteQuestion: onVoteQuestion,
      ),
    );
  }

  @override
  State<InCallChatSheet> createState() => _InCallChatSheetState();
}

class _InCallChatSheetState extends State<InCallChatSheet> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<Map<String, String>> _quickGreetings = const [
    {'emoji': '👋', 'label': 'Hello!'},
    {'emoji': '❤️', 'label': 'Sending Love'},
    {'emoji': '☕', 'label': 'Chai time?'},
    {'emoji': '🎉', 'label': 'Cheers!'},
    {'emoji': '🌟', 'label': 'Awesome!'},
    {'emoji': '😂', 'label': 'Haha!'},
    {'emoji': '🍕', 'label': 'Treat time?'},
  ];

  final List<Map<String, dynamic>> _presetQuestions = const [
    {
      'question': 'What should we plan next?',
      'options': ['Cab ride trip 🚗', 'Chai & Snacks ☕', 'Keep chatting 📞', 'Meet up later 🤝'],
    },
    {
      'question': 'Chai or Coffee right now?',
      'options': ['Kadak Masala Chai ☕', 'Hot Black Coffee ☕', 'Cold Coffee / Shake 🥤', 'Just Water 💧'],
    },
    {
      'question': 'How is your mood today?',
      'options': ['Super Energetic ⚡', 'Relaxed & Peaceful 🌿', 'Busy working 💻', 'Need weekend ASAP 😴'],
    },
  ];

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
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _handleSendText() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    _textController.clear();
    widget.onSendText(text);
    _scrollToBottom();
  }

  void _showQuestionPicker() {
    KidsSheetCoordinator.instance.show(
      context: context,
      sheetId: 'in_call_question_picker',
      backgroundColor: const Color(0xFF1E1F28),
      isScrollControlled: false,
      builder: (ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFF1E1F28),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Ask Interactive Question',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white70),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Send an interactive poll card to both callers during this call:',
                  style: TextStyle(color: Colors.white60, fontSize: 13),
                ),
                const SizedBox(height: 14),
                ..._presetQuestions.map((q) {
                  return Card(
                    color: const Color(0xFF2A2B38),
                    margin: const EdgeInsets.only(bottom: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderStreamDecoration.borderSide(),
                    ),
                    child: ListTile(
                      title: Text(
                        q['question'] as String,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        (q['options'] as List<String>).join(' • '),
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      trailing: const Icon(Icons.send_rounded, color: Colors.purpleAccent, size: 20),
                      onTap: () {
                        Navigator.pop(ctx);
                        widget.onSendQuestion(
                          q['question'] as String,
                          List<String>.from(q['options'] as List),
                        );
                        _scrollToBottom();
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      height: MediaQuery.of(context).size.height * 0.72,
      margin: EdgeInsets.only(bottom: bottomInset),
      decoration: const BoxDecoration(
        color: Color(0xFF14151F),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 20,
            spreadRadius: 5,
          )
        ],
      ),
      child: Column(
        children: [
          // Header handle & title
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1B28),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(bottom: BorderSide(color: Colors.white.withOpacity(0.08))),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.purpleAccent.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.forum_rounded, color: Colors.purpleAccent, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'In-Call Chat with ${widget.partnerName}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Text(
                        'Voice call remains active in background',
                        style: TextStyle(color: Colors.greenAccent, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.poll_rounded, color: Colors.amberAccent),
                  tooltip: 'Ask interactive question',
                  onPressed: _showQuestionPicker,
                ),
                IconButton(
                  icon: const Icon(Icons.keyboard_arrow_down, color: Colors.white70),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Quick greetings bar
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            color: const Color(0xFF181924),
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _quickGreetings.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final item = _quickGreetings[i];
                return ActionChip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: const Color(0xFF262738),
                  side: BorderSide(color: Colors.white.withOpacity(0.1)),
                  avatar: Text(item['emoji']!, style: const TextStyle(fontSize: 14)),
                  label: Text(
                    item['label']!,
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                  onPressed: () {
                    widget.onSendGreeting(item['emoji']!, item['label']!);
                    _scrollToBottom();
                  },
                );
              },
            ),
          ),

          // Messages & Cards list
          Expanded(
            child: widget.messages.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.chat_bubble_outline, size: 40, color: Colors.white.withOpacity(0.2)),
                        const SizedBox(height: 8),
                        const Text(
                          'Send a greeting, chat message or question\nwhile talking!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white38, fontSize: 13),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(12),
                    itemCount: widget.messages.length,
                    itemBuilder: (ctx, index) {
                      final msg = widget.messages[index];
                      if (msg.isQuestion) {
                        return _buildQuestionCard(msg);
                      } else if (msg.greetingEmoji != null) {
                        return _buildGreetingBubble(msg);
                      } else {
                        return _buildTextBubble(msg);
                      }
                    },
                  ),
          ),

          // Input Bar
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1C28),
              border: Border(top: BorderSide(color: Colors.white.withOpacity(0.08))),
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.help_outline_rounded, color: Colors.amberAccent),
                  tooltip: 'Ask Question',
                  onPressed: _showQuestionPicker,
                ),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF27283A),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white.withOpacity(0.12)),
                    ),
                    child: TextField(
                      controller: _textController,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _handleSendText(),
                      decoration: const InputDecoration(
                        hintText: 'Type in-call message...',
                        hintStyle: TextStyle(color: Colors.white38, fontSize: 13),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF8B5CF6), Color(0xFF6366F1)],
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                    onPressed: _handleSendText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextBubble(InCallChatMessage msg) {
    final isMe = msg.isMe;
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
        decoration: BoxDecoration(
          color: isMe ? const Color(0xFF6366F1) : const Color(0xFF262738),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isMe ? Colors.white.withOpacity(0.2) : Colors.white.withOpacity(0.08),
          ),
        ),
        child: Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (!isMe)
              Text(
                msg.sender,
                style: const TextStyle(
                  color: Colors.amberAccent,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            Text(
              msg.text ?? '',
              style: const TextStyle(color: Colors.white, fontSize: 13.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGreetingBubble(InCallChatMessage msg) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.purple.shade900.withOpacity(0.7), Colors.indigo.shade900.withOpacity(0.7)],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.purpleAccent.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(msg.greetingEmoji ?? '👋', style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
            Text(
              '${msg.sender}: ${msg.greetingLabel}',
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuestionCard(InCallChatMessage msg) {
    final votes = msg.votes ?? {};
    final totalVotes = votes.values.fold<int>(0, (sum, list) => sum + list.length);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      color: const Color(0xFF202230),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF8B5CF6), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.poll_rounded, color: Colors.amberAccent, size: 18),
                const SizedBox(width: 6),
                Text(
                  '${msg.sender} asked:',
                  style: const TextStyle(color: Colors.amberAccent, fontSize: 11, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Text(
                  '$totalVotes votes',
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              msg.questionText ?? '',
              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            ...?msg.questionOptions?.asMap().entries.map((entry) {
              final idx = entry.key;
              final optText = entry.value;
              final optVoters = votes[idx] ?? [];
              final hasVoted = optVoters.contains(widget.currentUserName);
              final pct = totalVotes > 0 ? (optVoters.length / totalVotes) : 0.0;

              return InkWell(
                onTap: () => widget.onVoteQuestion(msg.id, idx),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: hasVoted ? const Color(0xFF3B2D54) : const Color(0xFF2A2B3A),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: hasVoted ? Colors.purpleAccent : Colors.white.withOpacity(0.08),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              optText,
                              style: TextStyle(
                                color: hasVoted ? Colors.purpleAccent.shade100 : Colors.white,
                                fontWeight: hasVoted ? FontWeight.bold : FontWeight.normal,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          if (hasVoted)
                            const Icon(Icons.check_circle_rounded, color: Colors.purpleAccent, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            '${optVoters.length}',
                            style: const TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      if (totalVotes > 0) ...[
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: pct,
                            backgroundColor: Colors.white10,
                            valueColor: AlwaysStoppedAnimation(
                              hasVoted ? Colors.purpleAccent : Colors.indigoAccent,
                            ),
                            minHeight: 4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class BorderStreamDecoration {
  static BorderSide borderSide() => BorderSide(color: Colors.white.withOpacity(0.08));
}
