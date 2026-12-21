import 'package:flutter/material.dart';

/// Shared compact top HUD bar for all 2-player online race/duel games.
class MultiplayerScoreBar extends StatelessWidget {
  final String gameTitle;
  final int myScore;
  final int opponentScore;
  final String opponentName;
  final int secondsLeft;
  final VoidCallback? onExit;

  const MultiplayerScoreBar({
    super.key,
    required this.gameTitle,
    required this.myScore,
    required this.opponentScore,
    this.opponentName = 'Buddy',
    required this.secondsLeft,
    this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    final isLeading = myScore >= opponentScore;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withOpacity(0.92),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          if (onExit != null)
            IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white70, size: 20),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: onExit,
            ),
          const SizedBox(width: 8),
          _scorePill('You', myScore, isLeading ? const Color(0xFF10B981) : const Color(0xFF3B82F6)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: secondsLeft <= 10 ? const Color(0xFFDC2626) : const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '⏱ ${secondsLeft}s',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
          const Spacer(),
          _scorePill(opponentName, opponentScore, const Color(0xFFF59E0B)),
        ],
      ),
    );
  }

  Widget _scorePill(String name, int score, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(name, style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
          const SizedBox(width: 5),
          Text('⭐$score', style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}
