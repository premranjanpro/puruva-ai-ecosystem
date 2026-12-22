import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../adventures/jungle_mystery/jungle_3d_view.dart';
import '../services/agent_skill_bridge.dart';
import '../services/api_client.dart';
import '../services/godot_bridge_service.dart';

/// Unified 3D Adventure Screen hosting the interactive Three.js Jungle Mystery
/// world on both Web (HtmlElementView) and Mobile (WebViewWidget), wired to:
///   - Per-kid Save & Resume (SharedPreferences + backend star persistence)
///   - LiveKit DataChannel / AgentSkillBridge (when in a live voice call)
///   - Direct Puruva AI Brain (/api/ai/text-chat) + FlutterTts voice companion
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
  final FlutterTts _tts = FlutterTts();
  final SpeechToText _speech = SpeechToText();
  final TextEditingController _askController = TextEditingController();

  int _starsEarned = 0;
  int _questStage = 1;
  bool _sceneReady = false;
  bool _voiceEnabled = true;
  bool _askingAi = false;
  bool _listening = false;

  String get _userId => ApiClient.user?['id']?.toString() ?? 'guest';
  String get _childName => ApiClient.user?['name']?.toString() ?? 'Champ';
  String get _progressKey =>
      'adventure_progress_${widget.adventureId}_${_userId}_v1';

  @override
  void initState() {
    super.initState();
    _bridge.setExternal3DActive(true);
    _initTts();
  }

  Future<void> _initTts() async {
    try {
      await _tts.setLanguage('hi-IN');
      await _tts.setSpeechRate(0.42);
      await _tts.setPitch(1.12);
    } catch (e) {
      debugPrint('[AdventureScreen] TTS init skipped: $e');
    }
  }

  Future<void> _speakLocal(String text) async {
    // Avoid double voice if a LiveKit voice call agent is already active.
    if (!_voiceEnabled || _agentBridge.isReady || text.trim().isEmpty) return;
    try {
      await _tts.stop();
      await _tts.speak(text);
    } catch (e) {
      debugPrint('[AdventureScreen] TTS speak error: $e');
    }
  }

  @override
  void dispose() {
    _bridge.setExternal3DActive(false);
    _tts.stop();
    _speech.stop();
    _askController.dispose();
    super.dispose();
  }

  Future<void> _toggleVoiceAsk() async {
    if (_listening) {
      await _speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    try {
      final available = await _speech.initialize();
      if (!available) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Mic not available — type your question below!')),
          );
        }
        return;
      }
      if (mounted) setState(() => _listening = true);
      await _speech.listen(
        localeId: 'en_IN',
        listenFor: const Duration(seconds: 7),
        onResult: (res) {
          if (mounted) _askController.text = res.recognizedWords;
          if (res.finalResult && res.recognizedWords.trim().isNotEmpty) {
            if (mounted) setState(() => _listening = false);
            _askPuruvaAI(res.recognizedWords);
          }
        },
      );
    } catch (e) {
      debugPrint('[AdventureScreen] Mic listen error: $e');
      if (mounted) setState(() => _listening = false);
    }
  }

  Future<void> _restoreSavedProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_progressKey);
      if (raw == null || raw.isEmpty) {
        _speakLocal('Namaste $_childName! Chalo Jungle Mystery mein Baby Elephant dhundhein!');
        return;
      }
      final saved = jsonDecode(raw);
      if (saved is Map<String, dynamic>) {
        final stage = (saved['quest_stage'] as num?)?.toInt() ?? 1;
        final stars = (saved['stars_earned'] as num?)?.toInt() ?? 0;
        if (mounted) {
          setState(() {
            _questStage = stage;
            _starsEarned = stars;
          });
        }
        await _bridge.sendAction({
          'type': 'restore_progress',
          ...saved,
        });
        if (stage > 1 && stage <= 10) {
          _speakLocal('Welcome back $_childName! Quest $stage se continue karte hain!');
        }
      }
    } catch (e) {
      debugPrint('[AdventureScreen] Restore progress error: $e');
    }
  }

  Future<void> _saveProgressLocally(Map<String, dynamic> event) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = <String, dynamic>{
        'quest_stage': (event['quest_stage'] as num?)?.toInt() ?? _questStage,
        'stars_earned': (event['stars_earned'] as num?)?.toInt() ?? _starsEarned,
        'butterflies_caught': (event['butterflies_caught'] as num?)?.toInt() ?? 0,
        if (event['avatar_gender'] != null) 'avatar_gender': event['avatar_gender'],
        if (event['gems_collected'] is List) 'gems_collected': event['gems_collected'],
        if (event['stickers'] is List) 'stickers': event['stickers'],
        if (event['player_x'] != null) 'player_x': event['player_x'],
        if (event['player_z'] != null) 'player_z': event['player_z'],
      };
      await prefs.setString(_progressKey, jsonEncode(payload));
    } catch (e) {
      debugPrint('[AdventureScreen] Save progress error: $e');
    }
  }

  void _on3DEvent(Map<String, dynamic> event) {
    final evt = (event['event'] ?? event['type'] ?? '').toString();

    if (evt == 'adventure_ready') {
      if (mounted) setState(() => _sceneReady = true);
      _restoreSavedProgress();
    } else if (evt == 'progress_saved') {
      final stage = (event['quest_stage'] as num?)?.toInt();
      final totalStars = (event['stars_earned'] as num?)?.toInt();
      if (mounted) {
        setState(() {
          if (stage != null) _questStage = stage;
          if (totalStars != null) _starsEarned = totalStars;
        });
      }
      _saveProgressLocally(event);
    } else if (evt == 'quest_puzzle_requested' || evt == 'puzzle_answered') {
      _callDedicatedAdventureAgent(evt, event);
    }

    // Forward to LiveKit room DataChannel + optional parent callback + AgentSkillBridge
    _bridge.emitExternalEvent(event);
    widget.onGodotEvent?.call(event);
    if (_agentBridge.isReady) {
      _forwardEventToAgent(event);
    } else {
      _handleLocalVoiceReaction(evt, event);
    }

    if (evt == 'object_interacted' || evt == 'npc_approached' || evt == 'puzzle_completed') {
      final stars = (event['reward_stars'] as num?)?.toInt() ?? 3;
      final id = (event['puzzle_id'] ?? event['object_id'] ?? event['npc_id'] ?? 'quest').toString();
      _persistAdventureStars(stars, id);
    } else if (evt == 'adventure_completed') {
      final bonus = (event['reward_stars'] as num?)?.toInt() ?? 10;
      _persistAdventureStars(bonus, 'jungle_mystery_complete');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF16A34A),
            content: Text('🎉 Jungle Mystery Complete! $_starsEarned ⭐ Earned!'),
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

  void _handleLocalVoiceReaction(String evt, Map<String, dynamic> event) {
    if (evt == 'object_interacted') {
      final obj = (event['object_id'] ?? '').toString();
      if (obj == 'footprints') {
        _speakLocal('Shabash $_childName! Ye Baby Elephant ke footprints hain! Ab left mein Magic Mango Tree par chalo!');
      } else if (obj == 'butterfly') {
        _speakLocal('Wah! Glowing butterfly pakad li! Ek bonus star mila!');
      } else if (obj == 'spotted_deer') {
        _speakLocal('Aww! Spotted Deer tumhara dost ban gaya! Deer Buddy sticker mila!');
      } else if (obj == 'hidden_gem') {
        _speakLocal('Chamakta hua Jungle Gem mil gaya! Do bonus stars mile!');
      } else if (obj == 'elephant_care') {
        _speakLocal('Baby Elephant bahut khush ho gaya! Aur ek star mila!');
      }
    } else if (evt == 'story_choice') {
      final choice = (event['choice'] ?? '').toString();
      _speakLocal('Wah, mast choice! $choice! Chalo dekhte hain aage kya hota hai!');
    } else if (evt == 'npc_approached') {
      _speakLocal('Coco Monkey khush ho gaya! Ab Pink River Sign par Lotus count karein!');
    } else if (evt == 'puzzle_completed') {
      final pid = (event['puzzle_id'] ?? '').toString();
      if (pid == 'mango_math') {
        _speakLocal('Bilkul sahi! Paanch aam! Ab Spotted Deer se milo!');
      } else if (pid == 'river_lotus') {
        _speakLocal('Shabash! Chaar lotus! Ab Rainbow Bridge fix karte hain!');
      } else if (pid == 'rainbow_bridge') {
        _speakLocal('Awesome! Rainbow Bridge ban gaya! Ab 3D Jungle Drums bajao!');
      } else if (pid == 'jungle_drums') {
        _speakLocal('Kya beat bajayi! Tum Drum Master ho! Ab Campfire Story par chalo!');
      } else if (pid == 'campfire_story') {
        _speakLocal('Kitni pyari campfire story thi! Ab Crystal Cave ki Golden Chest kholo!');
      } else if (pid == 'cave_chest') {
        _speakLocal('Golden Chest khul gayi! Cave ke paas Baby Elephant ko rescue karo!');
      }
    } else if (evt == 'adventure_completed') {
      _speakLocal('Hooray $_childName! Tumne Baby Elephant ko bacha liya! Tum Jungle Hero ho!');
    }
  }

  Future<void> _askPuruvaAI(String userPrompt) async {
    final clean = userPrompt.trim();
    if (clean.isEmpty || _askingAi) return;
    _askController.clear();

    // Voice Magic Spell easter eggs!
    final lower = clean.toLowerCase();
    if (lower.contains('chamko') ||
        lower.contains('open sesame') ||
        lower.contains('khul ja') ||
        lower.contains('magic') ||
        lower.contains('dance')) {
      const spellReply = '🪄 Abracadabra! Magic Sparkles! Tumhara jaadu chal gaya Champ!';
      await _bridge.sendAction({'type': 'puruva_spell', 'text': spellReply});
      await _speakLocal(spellReply);
      return;
    }

    setState(() => _askingAi = true);

    try {
      final contextPrompt =
          '[3D Adventure: Jungle Mystery | Quest ${_questStage > 10 ? 10 : _questStage}/10 | Child: $_childName] '
          'Keep reply super short (1-2 fun Hinglish sentences for a kid). Child asks: $clean';

      final res = await ApiClient.post('/api/ai/text-chat', {
        'personaId': 'puruva_adventure',
        'message': contextPrompt,
        'userId': ApiClient.user?['id'],
      });

      final reply = (res['reply'] ?? '').toString().trim();
      final finalReply = reply.isNotEmpty
          ? reply
          : 'Chalo $_childName, yellow glowing ring ki taraf chalo — wahan clue hai!';

      await _bridge.sendAction({'type': 'puruva_speak', 'text': finalReply});
      await _speakLocal(finalReply);
    } catch (e) {
      debugPrint('[AdventureScreen] AI ask error: $e');
      const fallback = 'Yellow glowing circle ke paas jao, wahan naya clue milega!';
      await _bridge.sendAction({'type': 'puruva_speak', 'text': fallback});
      await _speakLocal(fallback);
    } finally {
      if (mounted) setState(() => _askingAi = false);
    }
  }

  Future<void> _callDedicatedAdventureAgent(
      String evt, Map<String, dynamic> event) async {
    try {
      final res = await ApiClient.post('/api/ai/adventure-turn', {
        'event': evt,
        'user_id': _userId,
        'child_name': _childName,
        'age': ApiClient.user?['age'] ?? 7,
        'adventure_id': widget.adventureId,
        'quest_stage': (event['quest_stage'] as num?)?.toInt() ?? _questStage,
        if (event['puzzle_id'] != null) 'puzzle_id': event['puzzle_id'],
        if (event['selected_option'] != null)
          'selected_option': event['selected_option'],
        if (event['is_correct'] != null) 'is_correct': event['is_correct'],
        if (event['attempt_count'] != null)
          'attempt_count': event['attempt_count'],
        if (event['clue'] != null) 'clue': event['clue'],
        if (event['fact'] != null) 'fact': event['fact'],
        if (event['correct_answer'] != null)
          'correct_answer': event['correct_answer'],
        if (event['reward_stars'] != null)
          'reward_stars': event['reward_stars'],
      });

      final speech = (res['speech'] ?? '').toString().trim();
      final mcp = res['mcp_action'];
      if (mcp is Map) {
        await _bridge.sendAction(Map<String, dynamic>.from(mcp));
      }
      if (speech.isNotEmpty) {
        await _speakLocal(speech);
      }
      if (evt == 'puzzle_answered' && res['is_correct'] == true) {
        final reward = (event['reward_stars'] as num?)?.toInt() ?? 3;
        _persistAdventureStars(
            reward, (event['puzzle_id'] ?? 'api_puzzle').toString());
      }
    } catch (e) {
      debugPrint('[AdventureScreen] AdventureAgent error: $e');
      await _bridge.sendAction({
        'type': 'show_hint',
        'text': 'Network check karein — Study Material load karne mein issue aaya!',
      });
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
                      'quest_stage': _questStage,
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
                              ? 'Quest ${_questStage > (widget.adventureId == 'learning_city_01' ? 6 : 10) ? (widget.adventureId == 'learning_city_01' ? 6 : 10) : _questStage}/${widget.adventureId == 'learning_city_01' ? 6 : 10} • AI Buddy Active'
                              : 'Loading 3D World...',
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
                  IconButton(
                    onPressed: () {
                      setState(() => _voiceEnabled = !_voiceEnabled);
                      if (!_voiceEnabled) _tts.stop();
                    },
                    icon: Icon(
                      _voiceEnabled ? Icons.volume_up : Icons.volume_off,
                      color: _voiceEnabled ? const Color(0xFF4ADE80) : Colors.white54,
                      size: 21,
                    ),
                    tooltip: _voiceEnabled ? 'Mute Voice' : 'Enable Voice',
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
              child: Jungle3dView(
                adventureId: widget.adventureId,
                onEvent: _on3DEvent,
              ),
            ),

            // Ask Puruva AI Companion Bar
            Container(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
              decoration: const BoxDecoration(
                color: Color(0xFF0F2D1D),
                border: Border(
                  top: BorderSide(color: Color(0xFF1E4D33), width: 1),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _quickChip('💡 Hint do', 'Mujhe abhi kya karna chahiye? Short hint do.'),
                        const SizedBox(width: 6),
                        _quickChip('🐘 Elephant Fact', 'Baby Elephant ke baare mein ek mazedaar fact batao!'),
                        const SizedBox(width: 6),
                        _quickChip('🐒 Coco Clue', 'Coco Monkey kya madad karega?'),
                        const SizedBox(width: 6),
                        _quickChip('🎉 Celebrate', 'Hum bahut accha khel rahe hain, cheer karo!'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      IconButton(
                        onPressed: _askingAi ? null : _toggleVoiceAsk,
                        icon: Icon(
                          _listening ? Icons.mic : Icons.mic_none_rounded,
                          color: _listening ? const Color(0xFFF43F5E) : const Color(0xFF4ADE80),
                        ),
                        tooltip: _listening ? 'Listening...' : 'Speak to Puruva',
                      ),
                      Expanded(
                        child: TextField(
                          controller: _askController,
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                          textInputAction: TextInputAction.send,
                          onSubmitted: _askPuruvaAI,
                          decoration: InputDecoration(
                            hintText: _listening
                                ? 'Listening... Bol kar poochho!'
                                : 'Ask Puruva AI anything in Jungle...',
                            hintStyle: const TextStyle(color: Colors.white54, fontSize: 12),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            filled: true,
                            fillColor: const Color(0xFF163D28),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _askingAi
                            ? null
                            : () => _askPuruvaAI(_askController.text),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF22C55E),
                          foregroundColor: Colors.black,
                          shape: const CircleBorder(),
                          padding: const EdgeInsets.all(10),
                        ),
                        child: _askingAi
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.black),
                              )
                            : const Icon(Icons.send_rounded, size: 18),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickChip(String label, String prompt) {
    return ActionChip(
      label: Text(
        label,
        style: const TextStyle(
            color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
      ),
      backgroundColor: const Color(0xFF1E4D33),
      side: const BorderSide(color: Color(0xFF34D399), width: 0.8),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      onPressed: _askingAi ? null : () => _askPuruvaAI(prompt),
    );
  }
}
