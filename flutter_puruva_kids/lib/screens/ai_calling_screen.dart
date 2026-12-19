import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../features/chat/kids_chat_list_screen.dart';
import 'package:flutter/services.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../services/ai_call_service.dart';
import '../services/godot_bridge_service.dart';
import '../services/kids_sheet_coordinator.dart';
import '../services/ringtone_service.dart';
import '../widgets/dynamic_voice_waveform.dart';
import '../widgets/call_summary_sheet.dart';
import '../widgets/kids_quiz_bottom_sheet.dart';
import '../widgets/dynamic_interactive_bottom_sheet.dart';
import '../widgets/animated_lip_sync_character.dart';
import '../widgets/mystery_box_sheet.dart';
import '../widgets/star_jar_celebration_overlay.dart';

class AiCallingScreen extends StatefulWidget {
  final String token;
  final String liveKitUrl;
  final String roomName;
  final Map<String, dynamic> persona;
  final String language;
  final String gender;

  final String? callId;

  const AiCallingScreen({
    super.key,
    this.callId,
    required this.token,
    required this.liveKitUrl,
    required this.roomName,
    required this.persona,
    required this.language,
    required this.gender,
  });

  @override
  State<AiCallingScreen> createState() => _AiCallingScreenState();
}

class _AiCallingScreenState extends State<AiCallingScreen> with SingleTickerProviderStateMixin {
  Room? _room;
  EventsListener<RoomEvent>? _listener;
  StreamSubscription<Map<String, dynamic>>? _godotEventSub;

  bool _isConnected = false;
  bool _isConnecting = true;
  bool _isMuted = false;
  bool _isSpeakerOn = true;
  bool _isAiSpeaking = false;
  final ValueNotifier<double> _audioLevelNotifier = ValueNotifier<double>(0.0);
  DateTime _lastAudioUpdate = DateTime.fromMillisecondsSinceEpoch(0);
  String _liveSubtitle = '';
  String _statusText = 'Ringing...';

  Timer? _callTimer;
  final ValueNotifier<int> _callDurationNotifier = ValueNotifier<int>(0);
  Map<String, dynamic>? _lastLearningReport;
  Map<String, dynamic>? _activeCharacter;
  final StarCelebrationController _celebrationController = StarCelebrationController();
  String _characterEmotion = 'neutral';
  String _selectedCategory = 'Category';
  final StreamController<Map<String, dynamic>> _quizResultController = StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _interactiveSheetUpdateController = StreamController<Map<String, dynamic>>.broadcast();
  bool _isInteractiveSheetOpen = false;
  String? _activeInteractiveSheetId;

  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.22).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    // Play realistic outgoing phone ringing sound (Tring... Tring...)
    RingtoneService().playRingback();

    _connectToLiveKit();
  }

  Future<void> _connectToLiveKit() async {
    try {
      setState(() {
        _isConnecting = true;
        _statusText = 'Ringing...';
      });

      // Ensure runtime microphone permission is granted
      try {
        final micPerm = await Permission.microphone.request();
        print('[LiveKit] Microphone permission: $micPerm');
      } catch (e) {
        print('[LiveKit] Microphone permission check warning: $e');
      }

      final room = Room(
        roomOptions: const RoomOptions(
          adaptiveStream: true,
          dynacast: true,
          defaultAudioCaptureOptions: AudioCaptureOptions(
            echoCancellation: true,
            noiseSuppression: true,
            autoGainControl: true,
          ),
        ),
      );

      _listener = room.createListener();
      _setUpRoomListeners();

      print('[LiveKit] Connecting to: ${widget.liveKitUrl}');
      await room.connect(widget.liveKitUrl, widget.token);

      // Stop any active ringtones immediately so WebRTC retains exclusive VoIP communication audio focus
      await RingtoneService().stop();

      // Hardware speakerphone routing
      await Hardware.instance.setSpeakerphoneOn(_isSpeakerOn);

      // Enable local microphone with full acoustic echo cancellation
      await room.localParticipant?.setMicrophoneEnabled(
        true,
        audioCaptureOptions: const AudioCaptureOptions(
          echoCancellation: true,
          noiseSuppression: true,
          autoGainControl: true,
          stopAudioCaptureOnMute: true,
        ),
      );

      try {
        HapticFeedback.heavyImpact();
      } catch (_) {}

      if (!mounted) return;
      // Keep CPU awake & WebRTC audio active even if screen turns off
      try {
        WakelockPlus.enable();
      } catch (_) {}

      setState(() {
        _room = room;
        _isConnected = true;
        _isConnecting = false;
        _statusText = 'Connected • Speak anytime';
      });

      _startTimer();
      _bindGodotToLiveKit();
    } catch (e) {
      print('[LiveKit] Connection failed: $e');
      await RingtoneService().stop();
      if (!mounted) return;
      setState(() {
        _isConnecting = false;
        _statusText = 'Connection failed: $e';
      });
    }
  }

  bool _isEndingCall = false;

  void _setUpRoomListeners() {
    final listener = _listener;
    if (listener == null) return;

    listener
      ..on<RoomDisconnectedEvent>((event) {
        if (!mounted) return;
        setState(() {
          _isConnected = false;
          _statusText = 'Call ended.';
        });
        _disconnectCall();
      })
      ..on<ParticipantConnectedEvent>((event) {
        if (!mounted) return;
        setState(() {
          _statusText = '${event.participant.identity} joined.';
        });
      })
      ..on<ActiveSpeakersChangedEvent>((event) {
        if (!mounted) return;
        final remoteSpeaking = event.speakers.any((s) => s.identity != _room?.localParticipant?.identity);
        double maxLevel = 0.0;
        for (final s in event.speakers) {
          if (s.audioLevel > maxLevel) {
            maxLevel = s.audioLevel;
          }
        }
        final now = DateTime.now();
        if (now.difference(_lastAudioUpdate).inMilliseconds >= 75 || (maxLevel == 0.0 && _audioLevelNotifier.value != 0.0)) {
          _lastAudioUpdate = now;
          _audioLevelNotifier.value = maxLevel;
        }
        final nextStatus = remoteSpeaking
            ? 'AI is speaking...'
            : (_isConnected ? 'Listening to you...' : _statusText);
        if (_isAiSpeaking != remoteSpeaking || _statusText != nextStatus) {
          setState(() {
            _isAiSpeaking = remoteSpeaking;
            _statusText = nextStatus;
          });
        }
      })
      ..on<DataReceivedEvent>((event) {
        if (!mounted) return;
        try {
          final raw = utf8.decode(event.data);
          final data = jsonDecode(raw);
          if (data is Map) {
            final type = data['type']?.toString();
            if (type == 'caption' || type == 'live_caption') {
              final text = data['text']?.toString() ?? '';
              if (text.isNotEmpty) {
                setState(() {
                  _liveSubtitle = text;
                });
              }
            } else if (type == 'character_info') {
              setState(() {
                _activeCharacter = Map<String, dynamic>.from(data);
              });
              print('[LiveKit] Active character updated: ${_activeCharacter?['name']}');
            } else if (type == 'celebration_reward') {
              final earned = (data['stars_earned'] is num) ? (data['stars_earned'] as num).toInt() : 1;
              final total = (data['total_stars'] is num) ? (data['total_stars'] as num).toInt() : (_celebrationController.totalStars + earned);
              final emo = data['emotion']?.toString() ?? 'celebrating';
              setState(() {
                _characterEmotion = emo;
              });
              _celebrationController.triggerReward(starsEarned: earned, newTotal: total);
              Future.delayed(const Duration(milliseconds: 3200), () {
                if (mounted && _characterEmotion == 'celebrating') {
                  setState(() => _characterEmotion = 'neutral');
                }
              });
            } else if (type == 'character_emotion') {
              final emo = data['emotion']?.toString() ?? 'neutral';
              setState(() {
                _characterEmotion = emo;
              });
            } else if (type == 'open_mystery_box') {
              final cid = data['correlation_id']?.toString() ?? '';
              if (mounted) {
                MysteryBoxSheet.show(
                  context,
                  onRewardEarned: (stars) {
                    _celebrationController.triggerReward(starsEarned: stars, newTotal: stars);
                  },
                );
              }
              _room?.localParticipant?.publishData(
                utf8.encode(jsonEncode({'type': 'action_ack', 'correlation_id': cid, 'action': 'open_mystery_box', 'status': 'ok'})),
                reliable: true,
              );
            } else if (type == 'godot_command' || type == 'enter_world' || type == 'puruva_action' || type == 'highlight_object') {
              final cmd = Map<String, dynamic>.from(data);
              final cid = cmd['correlation_id']?.toString() ?? '';
              if (type == 'enter_world') {
                final rawWorld = cmd['world']?.toString() ?? 'zoo';
                final resolvedId = GodotBridgeService.instance.resolveAdventureId(rawWorld);
                if (resolvedId == null) {
                  _room?.localParticipant?.publishData(
                    utf8.encode(jsonEncode({'type': 'action_ack', 'correlation_id': cid, 'action': type, 'world': rawWorld, 'status': 'error', 'reason': 'unsupported_world'})),
                    reliable: true,
                  );
                } else {
                  GodotBridgeService.instance.launchAdventure(resolvedId).then((launched) {
                    _room?.localParticipant?.publishData(
                      utf8.encode(jsonEncode({'type': 'action_ack', 'correlation_id': cid, 'action': type, 'world': rawWorld, 'adventure_id': resolvedId, 'status': launched ? 'ok' : 'error'})),
                      reliable: true,
                    );
                  });
                }
              } else {
                GodotBridgeService.instance.isGodotRunning().then((running) {
                  if (!running) {
                    _room?.localParticipant?.publishData(
                      utf8.encode(jsonEncode({'type': 'action_ack', 'correlation_id': cid, 'action': type, 'status': 'error', 'reason': 'godot_not_running'})),
                      reliable: true,
                    );
                  } else {
                    GodotBridgeService.instance.sendAction(cmd);
                  }
                });
              }
            } else if (type == 'call_ended') {
              // Real disconnect commanded by user to AI agent
              print('[LiveKit] Received call_ended signal from AI Agent. Disconnecting call.');
              _disconnectCall();
            } else if (type == 'interactive_sheet') {
              final action = data['action']?.toString() ?? 'open';
              if (action == 'open') {
                final sheetId = data['sheet_id']?.toString() ?? '';
                if (_isInteractiveSheetOpen && _activeInteractiveSheetId == sheetId && sheetId.isNotEmpty) {
                  _interactiveSheetUpdateController.add(Map<String, dynamic>.from(data));
                  return;
                }
                _isInteractiveSheetOpen = true;
                _activeInteractiveSheetId = sheetId;
                DynamicInteractiveBottomSheet.show(
                  context,
                  sheetData: Map<String, dynamic>.from(data),
                  updateStream: _interactiveSheetUpdateController.stream,
                  onOptionSelected: (optId, optText) {
                    try {
                      final payload = jsonEncode({
                        'type': 'interactive_ui_response',
                        'sheet_id': data['sheet_id'],
                        'component': data['component'],
                        'selected_option_id': optId,
                        'selected_option_text': optText,
                      });
                      _room?.localParticipant?.publishData(utf8.encode(payload), reliable: true);
                    } catch (_) {}
                  },
                  onDismissed: () {
                    _isInteractiveSheetOpen = false;
                    _activeInteractiveSheetId = null;
                    try {
                      final payload = jsonEncode({
                        'type': 'interactive_ui_dismissed',
                        'sheet_id': data['sheet_id'],
                        'component': data['component'],
                      });
                      _room?.localParticipant?.publishData(utf8.encode(payload), reliable: true);
                    } catch (_) {}
                  },
                ).then((_) {
                  _isInteractiveSheetOpen = false;
                  _activeInteractiveSheetId = null;
                });
              } else if (action == 'update') {
                _interactiveSheetUpdateController.add(Map<String, dynamic>.from(data));
              } else if (action == 'close') {
                if (_isInteractiveSheetOpen && mounted && Navigator.canPop(context)) {
                  _isInteractiveSheetOpen = false;
                  _activeInteractiveSheetId = null;
                  Navigator.pop(context);
                }
              }
            } else if (type == 'quiz_question') {
              KidsQuizBottomSheet.show(
                context,
                questionData: Map<String, dynamic>.from(data),
                resultStream: _quizResultController.stream,
                onOptionSelected: (optIdx, optText) {
                  try {
                    final payload = jsonEncode({
                      'type': 'quiz_answer',
                      'option_index': optIdx,
                      'option_text': optText,
                    });
                    _room?.localParticipant?.publishData(utf8.encode(payload), reliable: true);
                  } catch (_) {}
                },
              );
            } else if (type == 'quiz_result') {
              _quizResultController.add(Map<String, dynamic>.from(data));
            } else if (type == 'kids_learning_report') {
              _lastLearningReport = Map<String, dynamic>.from(data);
            }
          }
        } catch (_) {}
      })
      ..on<TrackSubscribedEvent>((event) {
        if (!mounted) return;
        if (event.track is AudioTrack) {
          setState(() {
            _statusText = 'AI Voice stream active.';
          });
        }
      });
  }

  void _startTimer() {
    _callTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      _callDurationNotifier.value++;
    });
  }

  String _formatDuration(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _toggleMute() async {
    final room = _room;
    if (room == null) return;
    final newMuteState = !_isMuted;
    await room.localParticipant?.setMicrophoneEnabled(!newMuteState);
    setState(() => _isMuted = newMuteState);
  }

  Future<void> _toggleSpeaker() async {
    final nextState = !_isSpeakerOn;
    try {
      await Hardware.instance.setSpeakerphoneOn(nextState);
    } catch (_) {}
    setState(() => _isSpeakerOn = nextState);
  }

  Future<void> _disconnectCall() async {
    if (_isEndingCall) return;
    _isEndingCall = true;
    _callTimer?.cancel();
    try {
      WakelockPlus.disable();
    } catch (_) {}
    await RingtoneService().stop();
    await RingtoneService().playDisconnectBeep();
    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}

    final duration = _callDurationNotifier.value;
    final callId = widget.callId ?? '';
    if (callId.isNotEmpty) {
      AiCallService.endAiCall(callId, duration);
    }
    try {
      await _room?.disconnect();
    } catch (_) {}
    if (mounted) {
      Navigator.pop(context);
      // Show Post-Call Summary & 5-Star Rating Bottom Sheet
      CallSummarySheet.show(
        context,
        callId: callId,
        title: (widget.persona['name'] as String?) ?? 'AI Assistant',
        subtitle: '${widget.language.toUpperCase()} • ${widget.gender.toUpperCase()}',
        durationSeconds: duration,
        isAiCall: true,
        personaId: widget.persona['id']?.toString(),
        learningReport: _lastLearningReport,
      );
    }
  }

  void _showCategorySelector(BuildContext context) {
    HapticFeedback.mediumImpact();
    KidsSheetCoordinator.instance.show(
      context: context,
      sheetId: 'category_selector',
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final categories = [
          {
            'id': 'topic_abcd',
            'title': 'ABCD',
            'shortTitle': 'ABCD',
            'subtitle': 'English Phonics, Alphabet & A to Z Cards',
            'emoji': '🔤',
            'colors': [const Color(0xff06b6d4), const Color(0xff3b82f6)],
          },
          {
            'id': 'topic_hindi',
            'title': 'Hindi (हिंदी)',
            'shortTitle': 'Hindi',
            'subtitle': 'Varnamala (क, ख, ग) & Shabdh Reading',
            'emoji': '📖',
            'colors': [const Color(0xfff97316), const Color(0xfff59e0b)],
          },
          {
            'id': 'topic_maths',
            'title': 'Maths (गणित)',
            'shortTitle': 'Maths',
            'subtitle': 'Counting 1 to 100 & Multiplication Tables',
            'emoji': '🔢',
            'colors': [const Color(0xff10b981), const Color(0xff14b8a6)],
          },
          {
            'id': 'topic_story',
            'title': 'Story (कहानियां)',
            'shortTitle': 'Story',
            'subtitle': 'Panchatantra, Akbar Birbal & Moral Stories',
            'emoji': '📚',
            'colors': [const Color(0xff8b5cf6), const Color(0xffec4899)],
          },
          {
            'id': 'topic_rhymes',
            'title': 'Rhymes (बालगीत)',
            'shortTitle': 'Rhymes',
            'subtitle': 'Chanda Mama, Lakdi Ki Kathi & Poems',
            'emoji': '🎶',
            'colors': [const Color(0xfff43f5e), const Color(0xffe11d48)],
          },
          {
            'id': 'topic_habits',
            'title': 'Good Habits (अच्छी आदतें)',
            'shortTitle': 'Habits',
            'subtitle': 'Brush Teeth, Handwash & Daily Manners',
            'emoji': '⭐',
            'colors': [const Color(0xff6366f1), const Color(0xffa855f7)],
          },
        ];

        return Container(
          decoration: const BoxDecoration(
            color: Color(0xff131127),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: Color(0x33ffffff), width: 1)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xff8b5cf6).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text('🎯', style: TextStyle(fontSize: 20)),
                    ),
                    const SizedBox(width: 12),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Choose Learning Category',
                          style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'डायरेक्ट किसी भी विषय पर स्विच करें',
                          style: TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    itemCount: categories.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final cat = categories[index];
                      final isSelected = _selectedCategory.toLowerCase() == (cat['shortTitle'] as String).toLowerCase();
                      final colors = cat['colors'] as List<Color>;

                      return InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          Navigator.pop(ctx);
                          _switchCategory(cat['id'] as String, cat['shortTitle'] as String, cat['title'] as String);
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                colors[0].withOpacity(isSelected ? 0.35 : 0.12),
                                colors[1].withOpacity(isSelected ? 0.35 : 0.06),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected ? colors[0] : colors[0].withOpacity(0.25),
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(colors: colors),
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: colors[0].withOpacity(0.35),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: Text(cat['emoji'] as String, style: const TextStyle(fontSize: 20)),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cat['title'] as String,
                                      style: TextStyle(
                                        color: isSelected ? Colors.white : Colors.white.withOpacity(0.95),
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      cat['subtitle'] as String,
                                      style: TextStyle(
                                        color: Colors.white.withOpacity(0.6),
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isSelected)
                                const Icon(Icons.check_circle, color: Color(0xff10b981), size: 22)
                              else
                                Icon(Icons.arrow_forward_ios, color: Colors.white.withOpacity(0.3), size: 14),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  void _switchCategory(String catId, String shortTitle, String fullTitle) {
    setState(() {
      _selectedCategory = shortTitle;
    });

    try {
      final payload = jsonEncode({
        'type': 'interactive_ui_response',
        'component': 'category_picker',
        'selected_option_id': catId,
        'selected_option_text': fullTitle,
      });
      _room?.localParticipant?.publishData(utf8.encode(payload), reliable: true);
      print('[CategorySwitch] Published category switch: $catId ($fullTitle)');
    } catch (e) {
      print('[CategorySwitch] Error publishing category switch: $e');
    }

    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xff1f1d36),
        duration: const Duration(seconds: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0x448b5cf6)),
        ),
        content: Row(
          children: [
            const Text('🚀', style: TextStyle(fontSize: 16)),
            const SizedBox(width: 8),
            Text(
              'Switched to $fullTitle',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  void _bindGodotToLiveKit() {
    _godotEventSub?.cancel();
    _godotEventSub = GodotBridgeService.instance.godotEvents.listen((event) {
      final room = _room;
      if (room == null || !_isConnected) return;
      try {
        final payload = jsonEncode({'type': 'godot_event', ...event});
        room.localParticipant?.publishData(utf8.encode(payload), reliable: true);
      } catch (e) {
        debugPrint('[LiveKit] Failed to forward Godot event: $e');
      }
    });
  }

  @override
  void dispose() {
    _godotEventSub?.cancel();
    _callTimer?.cancel();
    try {
      WakelockPlus.disable();
    } catch (_) {}
    _pulseController.dispose();
    _celebrationController.dispose();
    _quizResultController.close();
    RingtoneService().stop();
    _room?.disconnect();
    _listener?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final persona = widget.persona;
    final isKidsPersona = (persona['id']?.toString() ?? '').toLowerCase().contains('kids') ||
        (persona['role']?.toString() ?? '').toLowerCase().contains('kids') ||
        (persona['name']?.toString() ?? '').toLowerCase().contains('kids');

    final color = _activeCharacter != null && _activeCharacter!['theme_color'] != null
        ? Color(int.parse(_activeCharacter!['theme_color'].toString().replaceAll('#', '0xff')))
        : ((persona['color'] as Color?) ?? const Color(0xff7c3aed));

    final personaName = _activeCharacter != null
        ? (_activeCharacter!['display_name']?.toString() ?? _activeCharacter!['name']?.toString() ?? 'AI Learning Buddy')
        : ((persona['name'] as String?) ?? 'AI Assistant');

    final personaSubtitle = _activeCharacter != null
        ? (_activeCharacter!['title']?.toString() ?? 'Aapki Pyari Puruva AI 🌸')
        : ((persona['subtitle'] as String?) ?? '');

    final iconData = (persona['icon'] as IconData?) ?? Icons.auto_awesome;

    return Scaffold(
      backgroundColor: const Color(0xff06050e),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              top: 14,
              right: 92,
              child: GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => KidsChatListScreen(
                      apiBaseUrl: ApiClient.baseUrl,
                      userId: ApiClient.user?['id']?.toString() ?? 'guest',
                    ),
                  ),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4F46E5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 14),
                      SizedBox(width: 4),
                      Text('Chat', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
            ),
            Column(
              children: [
                // Top Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white.withOpacity(0.1)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _isConnected ? const Color(0xff10b981) : Colors.amber,
                              ),
                            ),
                            const SizedBox(width: 8),
                            ValueListenableBuilder<int>(
                              valueListenable: _callDurationNotifier,
                              builder: (context, seconds, _) => Text(
                                _formatDuration(seconds),
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isKidsPersona) ...[
                            AnimatedBuilder(
                              animation: _celebrationController,
                              builder: (context, _) {
                                return StarJarWidget(
                                  starCount: _celebrationController.totalStars,
                                );
                              },
                            ),
                            const SizedBox(width: 8),
                          ],
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: color.withOpacity(0.3)),
                            ),
                            child: Text(
                              '${widget.language.toUpperCase()} • ${widget.gender.toUpperCase()}',
                              style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                          if (isKidsPersona) ...[
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () => _showCategorySelector(context),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xff8b5cf6), Color(0xffec4899)],
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x448b5cf6),
                                      blurRadius: 8,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text('🎯', style: TextStyle(fontSize: 11)),
                                    const SizedBox(width: 4),
                                    Text(
                                      _selectedCategory,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    const Icon(Icons.arrow_drop_down, color: Colors.white, size: 14),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                const Spacer(),

                // Animated Visualizer & Lip-Syncing Avatar Centerpiece
                Center(
                  child: isKidsPersona
                      ? ValueListenableBuilder<double>(
                          valueListenable: _audioLevelNotifier,
                          builder: (context, audioLevel, _) => AnimatedLipSyncCharacter(
                            isAiSpeaking: _isAiSpeaking,
                            audioLevel: audioLevel,
                            character: _activeCharacter,
                            themeColor: color,
                            size: 190,
                            emotion: _characterEmotion,
                          ),
                        )
                      : Stack(
                          alignment: Alignment.center,
                          children: [
                            // Outer Pulsing Wave
                            AnimatedBuilder(
                              animation: _pulseAnimation,
                              builder: (context, child) {
                                final scale = _isAiSpeaking ? _pulseAnimation.value * 1.15 : _pulseAnimation.value;
                                return Transform.scale(
                                  scale: scale,
                                  child: Container(
                                    width: 220,
                                    height: 220,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: RadialGradient(
                                        colors: [
                                          color.withOpacity(_isAiSpeaking ? 0.45 : 0.18),
                                          color.withOpacity(0.0),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),

                            // Middle Glowing Ring
                        Container(
                          width: 170,
                          height: 170,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _isAiSpeaking ? color : color.withOpacity(0.35),
                              width: _isAiSpeaking ? 3.5 : 2.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: color.withOpacity(_isAiSpeaking ? 0.6 : 0.2),
                                blurRadius: _isAiSpeaking ? 40 : 20,
                                spreadRadius: _isAiSpeaking ? 6 : 2,
                              ),
                            ],
                          ),
                        ),

                        // Core Avatar Circle
                        CircleAvatar(
                          radius: 68,
                          backgroundColor: const Color(0xff161329),
                          backgroundImage: _activeCharacter != null
                              ? () {
                                  final url = _activeCharacter!['avatar_url']?.toString() ?? '';
                                  final asset = _activeCharacter!['avatar_asset']?.toString() ?? '';
                                  if (asset.isNotEmpty) {
                                    return AssetImage(asset) as ImageProvider;
                                  } else if (url.startsWith('http://') || url.startsWith('https://')) {
                                    return NetworkImage(url) as ImageProvider;
                                  } else if (url.isNotEmpty) {
                                    return AssetImage(url) as ImageProvider;
                                  }
                                  return null;
                                }()
                              : null,
                          child: _activeCharacter == null
                              ? Icon(
                                  iconData,
                                  size: 64,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      ],
                    ),
            ),

            const SizedBox(height: 28),

            // Persona Name & Subtitle
            Text(
              personaName,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              personaSubtitle,
              style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 14),
            ),

            const SizedBox(height: 18),

            // Live Call Status Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withOpacity(0.08)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_isAiSpeaking)
                    const Icon(Icons.graphic_eq_rounded, color: Colors.pinkAccent, size: 18)
                  else if (_isConnecting)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white70),
                    )
                  else
                    const Icon(Icons.mic_rounded, color: Color(0xff10b981), size: 18),
                  const SizedBox(width: 8),
                  Text(
                    _statusText,
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Live Amplitude-Reactive Soundwave (60 FPS RepaintBoundary)
            ValueListenableBuilder<double>(
              valueListenable: _audioLevelNotifier,
              builder: (context, audioLevel, _) => DynamicVoiceWaveform(
                audioLevel: audioLevel,
                isSpeaking: _isAiSpeaking,
                primaryColor: color,
                height: 42,
                barCount: 9,
              ),
            ),

            // Live Closed Caption / Subtitle Card
            if (_liveSubtitle.isNotEmpty) ...[
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withOpacity(0.1)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.subtitles_rounded, color: Colors.cyanAccent, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _liveSubtitle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            height: 1.35,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            const Spacer(),

            // Bottom Action Controls (Mute, End Call, Speaker)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 30),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Mute / Unmute Button
                  _buildControlButton(
                    icon: _isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                    isActive: _isMuted,
                    activeColor: Colors.amber,
                    tooltip: _isMuted ? 'Unmute' : 'Mute',
                    onTap: _toggleMute,
                  ),

                  // End Call Button (Prominent Red)
                  GestureDetector(
                    onTap: _disconnectCall,
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xffef4444),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xffef4444).withOpacity(0.5),
                            blurRadius: 25,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.call_end_rounded,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                  ),

                  // Speaker / Earpiece Button
                  _buildControlButton(
                    icon: _isSpeakerOn ? Icons.volume_up_rounded : Icons.phone_in_talk_rounded,
                    isActive: _isSpeakerOn,
                    activeColor: const Color(0xff7c3aed),
                    tooltip: _isSpeakerOn ? 'Speaker (Loud)' : 'Earpiece (Ear)',
                    onTap: _toggleSpeaker,
                  ),
                ],
              ),
            ),
          ],
        ),
        // Floating Confetti & Flying Stars Celebration Overlay
        StarCelebrationOverlay(controller: _celebrationController),
      ],
    ),
  ),
);
}

  Widget _buildControlButton({
    required IconData icon,
    required bool isActive,
    required Color activeColor,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive ? activeColor.withOpacity(0.22) : Colors.white.withOpacity(0.08),
              border: Border.all(
                color: isActive ? activeColor : Colors.white.withOpacity(0.12),
                width: 1.5,
              ),
            ),
            child: Icon(
              icon,
              color: isActive ? activeColor : Colors.white,
              size: 26,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          tooltip,
          style: const TextStyle(color: Colors.white54, fontSize: 11),
        ),
      ],
    );
  }
}
