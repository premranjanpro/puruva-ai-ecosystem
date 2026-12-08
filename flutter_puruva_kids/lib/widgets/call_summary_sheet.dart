import 'package:flutter/material.dart';
import '../services/api_client.dart';

/// Post-call summary and interactive 5-star rating bottom sheet.
/// Submits rating and feedback directly to backend for admin analytics.
class CallSummarySheet extends StatefulWidget {
  final String callId;
  final String title;
  final String subtitle;
  final int durationSeconds;
  final bool isAiCall;
  final String? personaId;
  final String? takeaways;
  final VoidCallback? onCallAgain;
  final Map<String, dynamic>? learningReport;

  const CallSummarySheet({
    super.key,
    required this.callId,
    required this.title,
    required this.subtitle,
    required this.durationSeconds,
    this.isAiCall = true,
    this.personaId,
    this.takeaways,
    this.onCallAgain,
    this.learningReport,
  });

  static Future<void> show(
    BuildContext context, {
    required String callId,
    required String title,
    required String subtitle,
    required int durationSeconds,
    bool isAiCall = true,
    String? personaId,
    String? takeaways,
    VoidCallback? onCallAgain,
    Map<String, dynamic>? learningReport,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CallSummarySheet(
        callId: callId,
        title: title,
        subtitle: subtitle,
        durationSeconds: durationSeconds,
        isAiCall: isAiCall,
        personaId: personaId,
        takeaways: takeaways,
        onCallAgain: onCallAgain,
        learningReport: learningReport,
      ),
    );
  }

  @override
  State<CallSummarySheet> createState() => _CallSummarySheetState();
}

class _CallSummarySheetState extends State<CallSummarySheet> {
  int _rating = 5;
  final TextEditingController _feedbackController = TextEditingController();
  bool _isSubmitting = false;
  bool _isSubmitted = false;

  String _formatDuration(int secs) {
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s Mins';
  }

  Future<void> _submitRating() async {
    if (_isSubmitting || _isSubmitted) return;
    setState(() => _isSubmitting = true);

    try {
      if (widget.isAiCall) {
        // Save to AI Call Rating endpoint
        await ApiClient.post('/api/ai/calls/${widget.callId}/rate', {
          'Rating': _rating,
          'PersonaId': widget.personaId ?? 'ai',
          'Takeaways': widget.takeaways ?? '',
          'Feedback': _feedbackController.text.trim(),
        });
      } else {
        // Legacy host call rating
        await ApiClient.post('/api/calls/${widget.callId}/rating', {
          'RatingCommunication': _rating,
          'RatingPoliteness': _rating,
          'RatingExpertise': _rating,
          'RatingAudioClarity': _rating,
          'RatingOverall': _rating,
          'Comment': _feedbackController.text.trim(),
        });
      }

      setState(() {
        _isSubmitting = false;
        _isSubmitted = true;
      });

      await Future.delayed(const Duration(milliseconds: 600));
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      print('[CallSummarySheet] Failed to submit rating: $e');
      setState(() => _isSubmitting = false);
      if (mounted) {
        Navigator.pop(context);
      }
    }
  }

  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(24, 20, 24, 28 + bottomInset),
      decoration: const BoxDecoration(
        color: Color(0xff121124),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 30,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),

            // Success Badge Icon
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xff10b981), Color(0xff059669)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xff10b981).withOpacity(0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(Icons.check_rounded, color: Colors.white, size: 34),
            ),
            const SizedBox(height: 14),

            // Call Title & Persona
            Text(
              widget.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.2,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.subtitle,
              style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 13),
            ),
            const SizedBox(height: 18),

            // Stats Pill Row (Duration & Mode)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.timer_rounded, color: Color(0xffa78bfa), size: 18),
                  const SizedBox(width: 8),
                  Text(
                    'Talk Time: ${_formatDuration(widget.durationSeconds)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Container(width: 1, height: 16, color: Colors.white24),
                  const SizedBox(width: 14),
                  const Icon(Icons.graphic_eq_rounded, color: Color(0xff34d399), size: 18),
                  const SizedBox(width: 6),
                  Text(
                    widget.isAiCall ? 'AI Call' : 'Host Call',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.85),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Kids Learning Certificate & Trophy Section
            if (widget.learningReport != null || widget.personaId == 'persona_role_kids_learning') ...[
              _buildKidsCertificateCard(),
              const SizedBox(height: 20),
            ],

            // Interactive 5-Star Rating
            Text(
              'How was your conversation?',
              style: TextStyle(
                color: Colors.white.withOpacity(0.9),
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                final starValue = index + 1;
                final isSelected = starValue <= _rating;
                return GestureDetector(
                  onTap: () => setState(() => _rating = starValue),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(
                      isSelected ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: isSelected ? const Color(0xfff59e0b) : Colors.white24,
                      size: 38,
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 16),

            // Optional Feedback TextField
            TextField(
              controller: _feedbackController,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              maxLines: 2,
              decoration: InputDecoration(
                hintText: widget.isAiCall ? 'Add quick feedback for AI improvement...' : 'Leave a comment for the host...',
                hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
                filled: true,
                fillColor: Colors.white.withOpacity(0.05),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xff7c3aed)),
                ),
              ),
            ),
            const SizedBox(height: 22),

            // Action Buttons
            Row(
              children: [
                if (widget.onCallAgain != null) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        widget.onCallAgain?.call();
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: Colors.white24),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 18),
                      label: const Text('Call Again', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submitRating,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: const Color(0xff7c3aed),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 4,
                    ),
                    child: _isSubmitting
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(
                            _isSubmitted ? 'Submitted!' : 'Submit & Done',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKidsCertificateCard() {
    final rep = widget.learningReport ?? {};
    final stars = rep['stars'] as int? ?? 3;
    final level = rep['level'] as int? ?? 1;
    final levelTitle = rep['level_title']?.toString() ?? 'Junior Explorer 🥈';
    final tier = (rep['curriculum_tier']?.toString() ?? 'primary').toUpperCase();
    final topics = (rep['topics_explored'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final words = (rep['words_learned'] as List?)?.map((e) => e.toString()).toList() ?? [];
    final summary = rep['summary']?.toString() ?? 'Child demonstrated great enthusiasm and active learning skills!';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0x2ef59e0b), Color(0x337c3aed), Color(0x22ec4899)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x66f59e0b), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33f59e0b),
            blurRadius: 16,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Certificate Title Banner
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Text('🏆', style: TextStyle(fontSize: 24)),
              SizedBox(width: 8),
              Text(
                'Champion Learning Certificate',
                style: TextStyle(
                  color: Color(0xfffef08a),
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.3,
                ),
              ),
              SizedBox(width: 8),
              Text('🎉', style: TextStyle(fontSize: 24)),
            ],
          ),
          const SizedBox(height: 10),

          // Level & Stars Ribbon
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Column(
                  children: [
                    const Text('RANK BADGE', style: TextStyle(color: Colors.white38, fontSize: 9.5, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(levelTitle, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
                  ],
                ),
                Container(width: 1, height: 24, color: Colors.white24),
                Column(
                  children: [
                    const Text('STARS EARNED', style: TextStyle(color: Colors.white38, fontSize: 9.5, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text('⭐ $stars Stars', style: const TextStyle(color: Color(0xfffbbf24), fontSize: 13, fontWeight: FontWeight.w900)),
                  ],
                ),
                Container(width: 1, height: 24, color: Colors.white24),
                Column(
                  children: [
                    const Text('CURRICULUM', style: TextStyle(color: Colors.white38, fontSize: 9.5, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(tier, style: const TextStyle(color: Color(0xffc4b5fd), fontSize: 12, fontWeight: FontWeight.bold)),
                  ],
                ),
              ],
            ),
          ),

          if (topics.isNotEmpty || words.isNotEmpty) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Topics & Words Explored:',
                style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ...topics.map((t) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0x337c3aed),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0x557c3aed)),
                      ),
                      child: Text(
                        '📚 $t',
                        style: const TextStyle(color: Color(0xffddd6fe), fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    )),
                ...words.map((w) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0x3310b981),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0x5510b981)),
                      ),
                      child: Text(
                        '✨ $w',
                        style: const TextStyle(color: Color(0xffa7f3d0), fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    )),
              ],
            ),
          ],

          const SizedBox(height: 10),
          // Parental note
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.04),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.psychology_alt_rounded, color: Color(0xff60a5fa), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    summary,
                    style: const TextStyle(color: Colors.white70, fontSize: 11.5, height: 1.3),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
