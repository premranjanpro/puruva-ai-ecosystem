import 'dart:async';

import 'package:flutter/material.dart';

import '../services/godot_bridge_service.dart';
import '../services/agent_skill_bridge.dart';

/// GodotAdventureScreen — launches Godot 4.3 as a full-screen Android Activity.
///
/// Architecture (Activity-based):
///   Flutter PLAY button → this screen
///     → GodotBridgeService.launchAdventure(id)
///       → MethodChannel → GodotHostPlugin.startActivity(GodotAdventureActivity)
///         → Godot runs full-screen in its own Activity (implements GodotHost)
///           → Godot scene plays
///   User presses Back → GodotAdventureActivity.finish() → Flutter resumes
///
/// Events from Godot (puzzle_completed, adventure_completed) come through
/// EventChannel → GodotBridgeService.godotEvents stream.
class GodotAdventureScreen extends StatefulWidget {
  final String adventureId;
  final String adventureTitle;
  final String? callId;
  final void Function(Map<String, dynamic>)? onGodotEvent;

  const GodotAdventureScreen({
    super.key,
    required this.adventureId,
    required this.adventureTitle,
    this.callId,
    this.onGodotEvent,
  });

  @override
  State<GodotAdventureScreen> createState() => _GodotAdventureScreenState();
}

class _GodotAdventureScreenState extends State<GodotAdventureScreen>
    with WidgetsBindingObserver {
  final _bridge = GodotBridgeService.instance;
  final _agentBridge = AgentSkillBridge.instance;

  StreamSubscription<Map<String, dynamic>>? _eventSub;

  bool _launching = true;  // true while showing launch animation
  bool _launched  = false; // true after Godot Activity was started
  int  _starsEarned = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _subscribeToGodotEvents();
    _launchGodot();
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// When user presses Back in Godot Activity, app resumes → pop Flutter screen.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _launched) {
      if (mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _launchGodot() async {
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;

    bool success = false;
    try {
      success = await _bridge.launchAdventure(widget.adventureId);
    } catch (e) {
      debugPrint('[AdventureScreen] Godot launch error: $e');
      success = false;
    }
    if (mounted) {
      setState(() {
        _launching = false;
        _launched  = success;
      });
      if (!success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('3D Godot engine is not bundled on this build yet. Returning to Adventures!')),
        );
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) Navigator.of(context).pop();
      }
    }
  }

  void _subscribeToGodotEvents() {
    _eventSub = _bridge.godotEvents.listen(
      (event) {
        _handleGodotEvent(event);
        widget.onGodotEvent?.call(event);
        if (_agentBridge.isReady) _forwardEventToAgent(event);
      },
      onError: (err) => debugPrint('[AdventureScreen] Event error: $err'),
    );
  }

  Future<void> _forwardEventToAgent(Map<String, dynamic> event) async {
    try {
      final response = await _agentBridge.sendGodotEvent(event);
      if (response == null) return;
      final action = response['action'];
      if (action is Map<String, dynamic>) await _bridge.sendAction(action);
    } catch (e) {
      debugPrint('[AdventureScreen] Agent relay error: $e');
    }
  }

  void _handleGodotEvent(Map<String, dynamic> event) {
    final evt = event['event'] as String? ?? '';
    switch (evt) {
      case 'puzzle_completed':
        final stars = (event['reward_stars'] as int?) ?? 10;
        setState(() => _starsEarned += stars);
        break;
      case 'adventure_completed':
        if (mounted) {
          Navigator.of(context).pop({
            'completed': true,
            'adventure_id': widget.adventureId,
            'stars': _starsEarned,
            'badge': event['badge'],
          });
        }
        break;
      case 'return_to_flutter':
        if (mounted) Navigator.of(context).pop();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = _adventureTheme(widget.adventureId);
    return Scaffold(
      backgroundColor: Colors.black,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: theme.gradientColors,
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              // Back button
              Positioned(
                top: 8, left: 8,
                child: IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white70),
                ),
              ),
              // Center content
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(theme.emoji, style: const TextStyle(fontSize: 80)),
                    const SizedBox(height: 24),
                    Text(
                      widget.adventureTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _launching
                          ? 'Adventure load ho raha hai... 🚀'
                          : _launched
                              ? 'Godot screen par aa raha hai!'
                              : '❌ Launch failed — wapas jao',
                      style: const TextStyle(color: Colors.white70, fontSize: 15),
                    ),
                    const SizedBox(height: 32),
                    if (_launching)
                      SizedBox(
                        width: 48, height: 48,
                        child: CircularProgressIndicator(
                          color: theme.accentColor, strokeWidth: 3,
                        ),
                      ),
                    if (_starsEarned > 0) ...[
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.black38,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('⭐', style: TextStyle(fontSize: 22)),
                            const SizedBox(width: 8),
                            Text(
                              '$_starsEarned Stars!',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 18,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  _AdventureTheme _adventureTheme(String id) {
    switch (id) {
      case 'jungle_mystery_01':
        return _AdventureTheme(
          gradientColors: const [Color(0xFF0d3b0d), Color(0xFF1a5c1a)],
          emoji: '🌿', accentColor: const Color(0xFF4CAF50),
        );
      case 'space_adventure_01':
        return _AdventureTheme(
          gradientColors: const [Color(0xFF030318), Color(0xFF0a0a3d)],
          emoji: '🚀', accentColor: const Color(0xFF7C4DFF),
        );
      case 'zoo_adventure_01':
        return _AdventureTheme(
          gradientColors: const [Color(0xFF2d1b00), Color(0xFF5c3a00)],
          emoji: '🦁', accentColor: const Color(0xFFFF9800),
        );
      case 'science_world_01':
        return _AdventureTheme(
          gradientColors: const [Color(0xFF00131a), Color(0xFF00303d)],
          emoji: '🔬', accentColor: const Color(0xFF00BCD4),
        );
      case 'museum_adventure_01':
        return _AdventureTheme(
          gradientColors: const [Color(0xFF1a1000), Color(0xFF3d2800)],
          emoji: '🦕', accentColor: const Color(0xFFFFEB3B),
        );
      case 'water_park_01':
        return _AdventureTheme(
          gradientColors: const [Color(0xFF001433), Color(0xFF00264d)],
          emoji: '🌊', accentColor: const Color(0xFF2196F3),
        );
      case 'india_adventure_01':
        return _AdventureTheme(
          gradientColors: const [Color(0xFF1a0000), Color(0xFF3d0000)],
          emoji: '🇮🇳', accentColor: const Color(0xFFFF5722),
        );
      default:
        return _AdventureTheme(
          gradientColors: const [Color(0xFF1a1a2e), Color(0xFF16213e)],
          emoji: '🎮', accentColor: const Color(0xFF9C27B0),
        );
    }
  }
}

class _AdventureTheme {
  final List<Color> gradientColors;
  final String emoji;
  final Color accentColor;
  const _AdventureTheme({
    required this.gradientColors,
    required this.emoji,
    required this.accentColor,
  });
}
