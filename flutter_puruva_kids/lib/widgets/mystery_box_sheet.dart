import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/kids_sheet_coordinator.dart';
import '../services/mystery_box_service.dart';

/// Decoupled Mystery Box Bottom Sheet:
/// 1. Tap to open box -> 2. Answer via Tap OR Typing -> 3. Celebrate & Persist Stars.
class MysteryBoxSheet extends StatefulWidget {
  final void Function(int starsEarned)? onRewardEarned;

  const MysteryBoxSheet({super.key, this.onRewardEarned});

  static Future<void> show(
    BuildContext context, {
    void Function(int starsEarned)? onRewardEarned,
  }) {
    return KidsSheetCoordinator.instance.show(
      context: context,
      sheetId: 'mystery_box',
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MysteryBoxSheet(onRewardEarned: onRewardEarned),
    );
  }

  @override
  State<MysteryBoxSheet> createState() => _MysteryBoxSheetState();
}

class _MysteryBoxSheetState extends State<MysteryBoxSheet> {
  final _service = MysteryBoxService.instance;
  final _answerController = TextEditingController();

  late MysteryChallenge _challenge;
  bool _boxOpened = false;
  int _hintLevel = 0;
  bool _solved = false;
  String _feedback = '';

  @override
  void initState() {
    super.initState();
    _challenge = _service.nextChallenge();
  }

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  Future<void> _submitAnswer(String answer) async {
    if (_solved) return;
    final isCorrect = _service.evaluateAnswer(_challenge, answer);
    if (isCorrect) {
      HapticFeedback.heavyImpact();
      setState(() {
        _solved = true;
        _feedback = 'Woohoo! +${_challenge.rewardStars} Stars earned!';
      });
      widget.onRewardEarned?.call(_challenge.rewardStars);
      // Persist reward in background so celebration never blocks on network
      _service.awardStars(_challenge).timeout(const Duration(seconds: 4)).catchError((_) => false);
    } else {
      HapticFeedback.lightImpact();
      setState(() {
        _feedback = 'Nice try, champ! Check the hint or try another answer.';
      });
    }
  }

  void _nextBox() {
    setState(() {
      _challenge = _service.nextChallenge(excludeId: _challenge.id);
      _boxOpened = true;
      _hintLevel = 0;
      _solved = false;
      _feedback = '';
      _answerController.clear();
    });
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
              const Text('🎁', style: TextStyle(fontSize: 64)),
              const SizedBox(height: 10),
              const Text(
                'Daily Mystery Box!',
                style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'Tap to open your surprise learning puzzle and win shiny stars!',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 13.5),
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
                  backgroundColor: const Color(0xfff59e0b),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ] else if (_solved) ...[
              const Text('🌟🎉🌟', style: TextStyle(fontSize: 48)),
              const SizedBox(height: 10),
              Text(
                _feedback,
                style: const TextStyle(color: Color(0xff34d399), fontSize: 20, fontWeight: FontWeight.bold),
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _challenge.title,
                    style: const TextStyle(color: Color(0xfffbbf24), fontSize: 16, fontWeight: FontWeight.bold),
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
        ),
      ),
    );
  }
}
