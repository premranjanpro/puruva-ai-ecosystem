import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class FriendQuizBuilderSheet extends StatefulWidget {
  final String apiBaseUrl;
  final String userId;
  final void Function(Map<String, dynamic> quizSet) onSendQuiz;

  const FriendQuizBuilderSheet({
    super.key,
    required this.apiBaseUrl,
    required this.userId,
    required this.onSendQuiz,
  });

  @override
  State<FriendQuizBuilderSheet> createState() => _FriendQuizBuilderSheetState();
}

class _FriendQuizBuilderSheetState extends State<FriendQuizBuilderSheet> {
  final List<TextEditingController> _qCtrls = [];
  final List<TextEditingController> _aCtrls = [];
  List<Map<String, dynamic>> _savedQuizzes = [];
  bool _saving = false;

  static const _defaults = [
    ('My favourite color?', 'Blue'),
    ('My favourite place?', 'Goa'),
    ('My favourite food?', 'Pizza'),
    ('My favourite game/cartoon?', 'Cricket'),
    ('My best friend name?', 'Aarav'),
  ];

  @override
  void initState() {
    super.initState();
    for (final (q, a) in _defaults) {
      _qCtrls.add(TextEditingController(text: q));
      _aCtrls.add(TextEditingController(text: a));
    }
    _loadSaved();
  }

  @override
  void dispose() {
    for (final c in _qCtrls) {
      c.dispose();
    }
    for (final c in _aCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadSaved() async {
    try {
      final res = await http.get(
        Uri.parse(
          '${widget.apiBaseUrl}/api/kids/chat/friend-quiz?userId=${Uri.encodeComponent(widget.userId)}',
        ),
      );
      if (res.statusCode == 200 && mounted) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final list = (data['quizzes'] as List?) ?? [];
        setState(() {
          _savedQuizzes =
              list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _saveAndSend() async {
    setState(() => _saving = true);
    final questions = List.generate(
      5,
      (i) => {
        'question': _qCtrls[i].text.trim(),
        'answer': _aCtrls[i].text.trim(),
      },
    );
    try {
      final res = await http.post(
        Uri.parse('${widget.apiBaseUrl}/api/kids/chat/friend-quiz'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'ownerUserId': widget.userId,
          'title': 'How Well Do You Know Me?',
          'questions': questions,
        }),
      );
      if (res.statusCode == 200 && mounted) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        Navigator.pop(context);
        widget.onSendQuiz({
          'id': data['id'],
          'title': data['title'] ?? 'How Well Do You Know Me?',
          'questions': questions,
        });
        return;
      }
    } catch (_) {}

    if (mounted) {
      setState(() => _saving = false);
      Navigator.pop(context);
      widget.onSendQuiz({
        'id': 0,
        'title': 'How Well Do You Know Me?',
        'questions': questions,
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF161B22),
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '❓ 5-Question Friendship Quiz',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Ek baar banao aur multiple friends ko bhejo!',
              style: TextStyle(color: Color(0xFF8B949E), fontSize: 12.5),
            ),
            if (_savedQuizzes.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _savedQuizzes.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final q = _savedQuizzes[i];
                    return ActionChip(
                      backgroundColor: const Color(0xFF21262D),
                      label: Text(
                        '📤 Reuse #${q['id']}',
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                      onPressed: () {
                        final raw = q['questionsJson']?.toString() ?? '[]';
                        final parsed = (jsonDecode(raw) as List?) ?? [];
                        Navigator.pop(context);
                        widget.onSendQuiz({
                          'id': q['id'],
                          'title': q['title'] ?? 'How Well Do You Know Me?',
                          'questions': parsed,
                        });
                      },
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 12),
            for (int i = 0; i < 5; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _qCtrls[i],
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        decoration: InputDecoration(
                          labelText: 'Q${i + 1}',
                          labelStyle: const TextStyle(color: Color(0xFF58A6FF)),
                          filled: true,
                          fillColor: const Color(0xFF0D1117),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _aCtrls[i],
                        style: const TextStyle(color: Color(0xFF80ED99), fontSize: 13),
                        decoration: InputDecoration(
                          labelText: 'My Answer',
                          labelStyle: const TextStyle(color: Color(0xFF80ED99)),
                          filled: true,
                          fillColor: const Color(0xFF0D1117),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4F46E5),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: _saving ? null : _saveAndSend,
                icon: const Icon(Icons.send_rounded),
                label: Text(_saving ? 'Saving...' : 'Save & Send to Friend'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FriendQuizBubble extends StatefulWidget {
  final Map<String, dynamic> quiz;
  final void Function(int score, int total) onSubmitted;

  const FriendQuizBubble({
    super.key,
    required this.quiz,
    required this.onSubmitted,
  });

  @override
  State<FriendQuizBubble> createState() => _FriendQuizBubbleState();
}

class _FriendQuizBubbleState extends State<FriendQuizBubble> {
  final List<TextEditingController> _ansCtrls = [];
  int? _score;

  List<Map<String, dynamic>> get _questions {
    final raw = (widget.quiz['questions'] as List?) ?? [];
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  @override
  void initState() {
    super.initState();
    for (int i = 0; i < _questions.length; i++) {
      _ansCtrls.add(TextEditingController());
    }
  }

  @override
  void dispose() {
    for (final c in _ansCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final qs = _questions;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1B4B),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF6366F1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '❓ ${widget.quiz['title'] ?? 'How Well Do You Know Me?'}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 8),
          for (int i = 0; i < qs.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${i + 1}. ${qs[i]['question'] ?? ''}',
                    style: const TextStyle(color: Color(0xFFE0E7FF), fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: _ansCtrls[i],
                    enabled: _score == null,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'Apna jawab likho...',
                      hintStyle: const TextStyle(color: Color(0xFF8B949E)),
                      filled: true,
                      fillColor: const Color(0xFF0F172A),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (_score == null)
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                int s = 0;
                for (int i = 0; i < qs.length; i++) {
                  final expected = (qs[i]['answer'] ?? '').toString().trim().toLowerCase();
                  final got = _ansCtrls[i].text.trim().toLowerCase();
                  if (expected.isNotEmpty && expected == got) s++;
                }
                setState(() => _score = s);
                widget.onSubmitted(s, qs.length);
              },
              child: const Text('Submit Answers ✅'),
            )
          else
            Text(
              '🎉 Score: $_score / ${qs.length} — Best Friends!',
              style: const TextStyle(
                color: Color(0xFFFFD166),
                fontWeight: FontWeight.w800,
                fontSize: 14.5,
              ),
            ),
        ],
      ),
    );
  }
}
