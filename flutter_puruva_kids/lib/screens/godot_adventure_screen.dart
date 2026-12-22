import 'dart:async';

import 'package:flutter/material.dart';

import '../services/agent_skill_bridge.dart';
import '../services/api_client.dart';
import '../services/godot_bridge_service.dart';
import '../adventures/jungle_mystery/jungle_3d_view.dart';

/// Unified 3D Adventure Screen hosting the interactive Three.js Jungle Mystery
/// world on both Web (HtmlElementView) and Mobile (WebViewWidget), wired to
/// LiveKit AI voice & DataChannel via [GodotBridgeService].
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

class _GodotAdventureScreenState extends State<GodotAdventureScreen> {
  final _bridge = GodotBridgeService.instance;
  final _agentBridge = AgentSkillBridge.instance;

  int _starsEarned = 0;
  bool _sceneReady = false;

  @override
  void initState() {
    super.initState();
    _bridge.setExternal3DActive(true);
  }

  @override
  void dispose() {
    _bridge.setExternal3DActive(false);
    super.dispose();
  }

  void _on3DEvent(Map<String, dynamic> event) {
    final evt = (event['event'] ?? event['type'] ?? '').toString();
    if (evt == 'adventure_ready' && mounted) {
      setState(() => _sceneReady = true);
    }

    // Forward to LiveKit room DataChannel + optional parent callback + AgentSkillBridge
    _bridge.emitExternalEvent(event);
    widget.onGodotEvent?.call(event);
    if (_agentBridge.isReady) {
      _forwardEventToAgent(event);
    }

    if (evt == 'puzzle_completed') {
      final stars = (event['reward_stars'] as num?)?.toInt() ?? 10;
      if (mounted) setState(() => _starsEarned += stars);
      _persistAdventureStars(stars, event['quest_id']?.toString() ?? 'quest');
    } else if (evt == 'adventure_completed') {
      final bonus = (event['reward_stars'] as num?)?.toInt() ?? 10;
      if (mounted) setState(() => _starsEarned += bonus);
      _persistAdventureStars(bonus, 'jungle_mystery_complete');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF16A34A),
            content: Text('🎉 Jungle Mystery Complete! +$_starsEarned ⭐'),
          ),
        );
      }
    } else if (evt == 'return_to_flutter') {
      if (mounted) {
        Navigator.of(context).pop({
          'completed': true,
          'adventure_id': widget.adventureId,
          'stars': _starsEarned,
        });
      }
    }
  }

  Future<void> _forwardEventToAgent(Map<String, dynamic> event) async {
    try {
      final response = await _agentBridge.sendGodotEvent(event);
      if (response == null) return;
      final action = response['action'];
      if (action is Map<String, dynamic>) {
        await _bridge.sendAction(action);
      }
    } catch (e) {
      debugPrint('[AdventureScreen] Agent relay error: $e');
    }
  }

  Future<void> _persistAdventureStars(int stars, String milestone) async {
    try {
      await ApiClient.post('/api/kids/chat/persist', {
        'role': 'assistant',
        'content': '3D Jungle Mystery milestone: $milestone (+$stars ⭐)',
        'reward_stars': stars,
        'source_type': 'adventure_3d',
        'source_id': widget.adventureId,
      });
    } catch (e) {
      debugPrint('[AdventureScreen] Star persist skipped: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A1F14),
      body: SafeArea(
        child: Column(
          children: [
            // Compact Top Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: const BoxDecoration(
                color: Color(0xFF0F2D1D),
                border: Border(
                  bottom: BorderSide(color: Color(0xFF1E4D33), width: 1),
                ),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop({
                      'adventure_id': widget.adventureId,
                      'stars': _starsEarned,
                    }),
                    icon: const Icon(Icons.arrow_back_ios_new,
                        color: Colors.white, size: 20),
                    tooltip: 'Back',
                  ),
                  const Text('🌿', style: TextStyle(fontSize: 22)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.adventureTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          _sceneReady
                              ? '3D World Ready • AI Buddy Connected'
                              : 'Loading 3D Jungle...',
                          style: TextStyle(
                            color: _sceneReady
                                ? const Color(0xFF4ADE80)
                                : Colors.white60,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E4D33),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFFACC15)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('⭐', style: TextStyle(fontSize: 15)),
                        const SizedBox(width: 4),
                        Text(
                          '$_starsEarned',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Full-screen Unified 3D World
            Expanded(
              child: Jungle3dView(onEvent: _on3DEvent),
            ),
          ],
        ),
      ),
    );
  }
}
