import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../game_registry.dart';

class HeartbeatSyncGame extends BaseGame {
  @override
  String get id => 'heartbeat_sync';

  @override
  String get title => 'Heartbeat Sync Rhythm';

  @override
  String get subtitle => 'Sync love heartbeats in rhythm to unlock deep romantic harmony!';

  @override
  String get category => 'Couple Arcade 💓';

  @override
  IconData get icon => Icons.favorite_border_rounded;

  @override
  List<Color> get gradient => [const Color(0xFFFB7185), const Color(0xFFE11D48), const Color(0xFF881337)];

  @override
  Widget buildGameScreen(BuildContext context) => const HeartbeatSyncScreen();
}

class HeartbeatSyncScreen extends StatefulWidget {
  const HeartbeatSyncScreen({super.key});

  @override
  State<HeartbeatSyncScreen> createState() => _HeartbeatSyncScreenState();
}

class _HeartbeatSyncScreenState extends State<HeartbeatSyncScreen> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  int _bpm = 72;
  int _tapCount = 0;
  int _syncScore = 0;
  int _combo = 0;
  String _syncTier = 'Calm Harmony';

  final List<int> _recentTapTimestamps = [];
  Timer? _decayTimer;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 830), // ~72 BPM
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.88, end: 1.25).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _decayTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (_combo > 0 && mounted) {
        setState(() {
          _combo = (_combo - 1).clamp(0, 99);
        });
      }
    });
  }

  @override
  void dispose() {
    _decayTimer?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  void _onHeartTap() {
    final now = DateTime.now().millisecondsSinceEpoch;
    _recentTapTimestamps.add(now);
    if (_recentTapTimestamps.length > 5) {
      _recentTapTimestamps.removeAt(0);
    }

    try {
      HapticFeedback.heavyImpact();
    } catch (_) {}

    // Calculate dynamic BPM based on taps
    int calculatedBpm = 72;
    if (_recentTapTimestamps.length >= 2) {
      final diff = _recentTapTimestamps.last - _recentTapTimestamps[_recentTapTimestamps.length - 2];
      if (diff > 250 && diff < 1500) {
        calculatedBpm = (60000 / diff).round().clamp(60, 140);
      }
    }

    setState(() {
      _bpm = calculatedBpm;
      _tapCount++;
      _combo++;
      _syncScore += (10 + (_combo * 2));

      if (_bpm >= 115) {
        _syncTier = '🔥 PASSIONATE LOVE IGNITED!';
      } else if (_bpm >= 95) {
        _syncTier = '💖 Romantic Rush!';
      } else if (_bpm >= 80) {
        _syncTier = '✨ Sweet Heart Flutter';
      } else {
        _syncTier = '🌿 Peaceful Harmony';
      }

      // Update pulse speed
      final newDurationMs = (60000 / _bpm).round().clamp(400, 1000);
      _pulseController.duration = Duration(milliseconds: newDurationMs);
      if (!_pulseController.isAnimating) {
        _pulseController.repeat(reverse: true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF100511),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Heartbeat Sync', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Top HUD
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildHudBadge('BPM', '$_bpm', Colors.pinkAccent),
                  _buildHudBadge('COMBO', '${_combo}x', Colors.amberAccent),
                  _buildHudBadge('SYNC', '$_syncScore', Colors.cyanAccent),
                ],
              ),
            ),

            const SizedBox(height: 10),
            Text(
              _syncTier,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.pinkAccent, letterSpacing: 0.5),
            ),
            const SizedBox(height: 6),
            const Text(
              'Tap the glowing heart to sync your pulse with your lover!',
              style: TextStyle(fontSize: 12, color: Colors.white54),
            ),

            const Spacer(),

            // Interactive Pulsing Glowing Heart
            Center(
              child: GestureDetector(
                onTap: _onHeartTap,
                child: ScaleTransition(
                  scale: _pulseAnimation,
                  child: Container(
                    width: 170,
                    height: 170,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const RadialGradient(
                        colors: [Color(0xFFF43F5E), Color(0xFF9F1239)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.pinkAccent.withOpacity(0.45),
                          blurRadius: 35,
                          spreadRadius: 8,
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.favorite_rounded,
                        size: 90,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const Spacer(),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Text(
                'Total Heartbeats Synced: $_tapCount',
                style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildHudBadge(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Column(
        children: [
          Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }
}
