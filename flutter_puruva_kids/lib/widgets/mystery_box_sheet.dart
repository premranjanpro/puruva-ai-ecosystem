import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_client.dart';
import '../services/kids_sheet_coordinator.dart';
import '../services/mystery_box_service.dart';

/// Decoupled Mystery Box Bottom Sheet:
/// 1. Tap to open box -> 2. Answer via Tap OR Typing -> 3. Celebrate & Persist Stars.
class MysteryBoxSheet extends StatefulWidget {
  final void Function(int starsEarned)? onRewardEarned;
  final Map<String, dynamic>? initialBox;

  const MysteryBoxSheet({super.key, this.onRewardEarned, this.initialBox});

  static Future<void> show(
    BuildContext context, {
    void Function(int starsEarned)? onRewardEarned,
    Map<String, dynamic>? initialBox,
  }) {
    return KidsSheetCoordinator.instance.show(
      context: context,
      sheetId: 'mystery_box',
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MysteryBoxSheet(
        onRewardEarned: onRewardEarned,
        initialBox: initialBox,
      ),
    );
  }

  @override
  State<MysteryBoxSheet> createState() => _MysteryBoxSheetState();
}

class _MysteryBoxSheetState extends State<MysteryBoxSheet> {
  final _service = MysteryBoxService.instance;
  final _answerController = TextEditingController();

  late MysteryChallenge _challenge;
  int? _dbBoxId;
  String _badgeEmoji = '🎁';
  String _rarity = 'common';
  String? _rewardBadgeTitle;
  String _surpriseMessage = '';
  String? _imageUrl;
  String _animationTheme = 'gold_sparkle';
  bool _hasQuest = true;
  bool _boxOpened = false;
  int _hintLevel = 0;
  bool _solved = false;
  String _feedback = '';

  @override
  void initState() {
    super.initState();
    _challenge = _service.nextChallenge();
    if (widget.initialBox != null && widget.initialBox!.isNotEmpty) {
      _applyBoxMap(widget.initialBox!, updateState: false);
    } else {
      _loadDbBox();
    }
  }

  void _applyBoxMap(Map<String, dynamic> m, {bool updateState = true}) {
    final rawId = m['id'];
    final dbId = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '');
    final title = (m['title'] ?? 'Mystery Box').toString();
    final q = (m['questQuestion'] ?? '').toString().trim();
    final ans = (m['questAnswer'] ?? '').toString().trim();
    List<String> opts = const [];
    if (m['questOptions'] is List) {
      opts = (m['questOptions'] as List).map((e) => e.toString()).toList();
    } else if (m['questOptionsJson'] != null) {
      try {
        final parsed = jsonDecode(m['questOptionsJson'].toString());
        if (parsed is List) {
          opts = parsed.map((e) => e.toString()).toList();
        }
      } catch (_) {}
    }
    final rawStars = m['rewardStars'];
    final stars = rawStars is int
        ? rawStars
        : (int.tryParse(rawStars?.toString() ?? '') ?? 5);

    void applyFields() {
      _dbBoxId = dbId;
      _badgeEmoji = (m['badgeEmoji'] ?? '🎁').toString();
      _rarity = (m['rarity'] ?? 'common').toString().toLowerCase();
      final badgeTitle = m['rewardBadgeTitle']?.toString().trim();
      _rewardBadgeTitle =
          (badgeTitle != null && badgeTitle.isNotEmpty) ? badgeTitle : null;
      _surpriseMessage = (m['surpriseMessage'] ?? '').toString();
      final img = m['imageUrl']?.toString().trim();
      _imageUrl = (img != null && img.isNotEmpty) ? img : null;
      _animationTheme =
          (m['animationTheme'] ?? 'gold_sparkle').toString().toLowerCase();
      _hasQuest = q.isNotEmpty && (opts.isNotEmpty || ans.isNotEmpty);
      _challenge = MysteryChallenge(
        id: dbId != null ? 'db_$dbId' : _challenge.id,
        title: title,
        question: q.isNotEmpty ? q : title,
        options: opts,
        acceptedAnswers: ans.isNotEmpty ? [ans.toLowerCase()] : const [],
        hint: ans.isNotEmpty
            ? 'Think about: ${ans[0].toUpperCase()}...'
            : 'Tap your best choice!',
        rewardStars: stars,
        worldTag: 'mystery',
      );
    }

    if (updateState) {
      setState(applyFields);
    } else {
      applyFields();
    }
  }

  Future<void> _loadDbBox() async {
    final uid = ApiClient.user?['id']?.toString() ?? '';
    if (uid.isEmpty) return;
    try {
      final res = await ApiClient.get(
        '/api/kids/mystery-boxes/next?userId=${Uri.encodeComponent(uid)}',
      );
      if (!mounted || res is! Map || res['available'] != true) return;
      final box = res['box'];
      if (box is! Map) return;
      _applyBoxMap(Map<String, dynamic>.from(box));
    } catch (_) {
      // Keep local MysteryBoxService fallback challenge silently.
    }
  }

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  Future<void> _submitAnswer(String answer) async {
    if (_solved) return;
    final isCorrect = !_hasQuest || _service.evaluateAnswer(_challenge, answer);
    if (isCorrect) {
      HapticFeedback.heavyImpact();
      final uid = ApiClient.user?['id']?.toString() ?? '';
      setState(() {
        _solved = true;
        _feedback = _surpriseMessage.isNotEmpty
            ? _surpriseMessage
            : 'Woohoo! +${_challenge.rewardStars} Stars earned!';
      });
      widget.onRewardEarned?.call(_challenge.rewardStars);
      // Persist reward + timeline event in background so celebration never blocks on network
      if (_dbBoxId != null && uid.isNotEmpty) {
        ApiClient.post('/api/kids/mystery-boxes/claim', {
          'userId': uid,
          'mysteryBoxId': _dbBoxId,
        }).timeout(const Duration(seconds: 4)).catchError((_) => <String, dynamic>{});
      } else {
        _service.awardStars(_challenge).timeout(const Duration(seconds: 4)).catchError((_) => false);
      }
      if (uid.isNotEmpty) {
        ApiClient.post('/api/kids/chat/messages', {
          'userId': uid,
          'peerId': 'puruva_ai',
          'sender': 'kid',
          'msgType': 'mystery_box',
          'content': '$_badgeEmoji ${_challenge.title} (+${_challenge.rewardStars} ⭐)',
          'starsDelta': _challenge.rewardStars,
          'source': 'voice',
          'agentTask': 'mystery_box_reward',
          'toolName': 'mystery_box_sheet',
          'payloadJson': jsonEncode({
            'id': _dbBoxId ?? _challenge.id,
            'title': _challenge.title,
            'badgeEmoji': _badgeEmoji,
            'rarity': _rarity,
            'rewardBadgeTitle': _rewardBadgeTitle,
            'animationTheme': _animationTheme,
            'imageUrl': _imageUrl,
            'question': _challenge.question,
            'surpriseMessage': _surpriseMessage.isNotEmpty ? _surpriseMessage : answer,
            'rewardStars': _challenge.rewardStars,
          }),
        }).catchError((_) => <String, dynamic>{});
      }
    } else {
      HapticFeedback.lightImpact();
      setState(() {
        _feedback = 'Nice try, champ! Check the hint or try another answer.';
      });
    }
  }

  void _nextBox() {
    setState(() {
      _dbBoxId = null;
      _badgeEmoji = '🎁';
      _rarity = 'common';
      _rewardBadgeTitle = null;
      _surpriseMessage = '';
      _imageUrl = null;
      _hasQuest = true;
      _challenge = _service.nextChallenge(excludeId: _challenge.id);
      _boxOpened = true;
      _hintLevel = 0;
      _solved = false;
      _feedback = '';
      _answerController.clear();
    });
    _loadDbBox();
  }

  Color get _rarityAccent {
    switch (_rarity) {
      case 'legendary':
        return const Color(0xfff59e0b);
      case 'epic':
        return const Color(0xffc084fc);
      case 'rare':
        return const Color(0xff38bdf8);
      default:
        return const Color(0xffa78bfa);
    }
  }

  String get _rarityBadgeLabel {
    switch (_rarity) {
      case 'legendary':
        return '👑 LEGENDARY';
      case 'epic':
        return '🌟 EPIC';
      case 'rare':
        return '💎 RARE';
      default:
        return '✨ MYSTERY';
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottomInset),
      decoration: const BoxDecoration(
        color: Color(0xff13102a),
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: Color(0x44f59e0b), width: 1.5)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            if (!_boxOpened) ...[
              Text(_badgeEmoji, style: const TextStyle(fontSize: 64)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _rarityAccent.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _rarityAccent.withOpacity(0.7)),
                ),
                child: Text(
                  _rarityBadgeLabel,
                  style: TextStyle(color: _rarityAccent, fontSize: 11, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _challenge.title,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                _hasQuest
                    ? 'Tap to open and solve the surprise quest to win +${_challenge.rewardStars} ⭐!'
                    : 'Tap to reveal your surprise reward (+${_challenge.rewardStars} ⭐)!',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 13.5),
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  setState(() => _boxOpened = true);
                },
                icon: const Icon(Icons.card_giftcard_rounded),
                label: const Text('Open Mystery Box'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _rarityAccent,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ] else if (_solved) ...[
              Text('$_badgeEmoji 🎉 +${_challenge.rewardStars} ⭐', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: Color(0xfffbbf24))),
              if (_rewardBadgeTitle != null) ...[
                const SizedBox(height: 8),
                Chip(
                  backgroundColor: const Color(0x33f59e0b),
                  side: const BorderSide(color: Color(0xfff59e0b)),
                  label: Text('🏅 Badge Unlocked: $_rewardBadgeTitle', style: const TextStyle(color: Color(0xfffde68a), fontWeight: FontWeight.w700)),
                ),
              ],
              if (_imageUrl != null) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(_imageUrl!, height: 96, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                _feedback,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xff34d399), fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Your stars have been saved to your learning jar!',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.white70),
                    child: const Text('Done'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _nextBox,
                    icon: const Icon(Icons.auto_awesome_rounded),
                    label: const Text('Next Mystery Box'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xff6366f1),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ] else ...[
              if (!_hasQuest) ...[
                Text(
                  _challenge.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xfffbbf24), fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => _submitAnswer(_challenge.title),
                  icon: const Icon(Icons.auto_awesome),
                  label: Text('Reveal Surprise (+${_challenge.rewardStars} ⭐)'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xff10b981),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ] else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      _challenge.title,
                      style: const TextStyle(color: Color(0xfffbbf24), fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => setState(() => _hintLevel = (_hintLevel + 1) % 3),
                    icon: const Icon(Icons.lightbulb_outline_rounded, size: 16, color: Color(0xff38bdf8)),
                    label: Text(
                      _hintLevel == 0 ? 'Hint' : 'Hint ($_hintLevel/2)',
                      style: const TextStyle(color: Color(0xff38bdf8)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _challenge.question,
                style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w600),
              ),
              if (_hintLevel > 0) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0x2238bdf8),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '💡 ${_challenge.hintForLevel(_hintLevel)}',
                    style: const TextStyle(color: Color(0xff7dd3fc), fontSize: 13),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _challenge.options.map((opt) {
                  return ActionChip(
                    label: Text(opt, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                    backgroundColor: const Color(0xff231d4a),
                    side: const BorderSide(color: Color(0x558b5cf6)),
                    onPressed: () => _submitAnswer(opt),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _answerController,
                      style: const TextStyle(color: Colors.white),
                      onSubmitted: _submitAnswer,
                      decoration: InputDecoration(
                        hintText: 'Or type your answer...',
                        hintStyle: const TextStyle(color: Colors.white38),
                        filled: true,
                        fillColor: const Color(0xff1e193d),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () => _submitAnswer(_answerController.text),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xff10b981),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Submit'),
                  ),
                ],
              ),
              if (_feedback.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(_feedback, style: const TextStyle(color: Color(0xfffbbf24), fontSize: 13)),
              ],
              ],
            ],
          ],
        ),
      ),
    );
  }
}
