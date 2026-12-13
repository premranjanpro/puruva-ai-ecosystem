import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../services/api_client.dart';
import '../services/ai_call_service.dart';
import '../services/kids_app_control_service.dart';
import '../services/kids_content_sync_service.dart';
import '../services/kids_profile_service.dart';
import '../widgets/kids_profile_modal.dart';
import '../services/ringtone_service.dart';
import '../services/signalr_service.dart';
import '../services/agent_skill_bridge.dart';
import '../widgets/dynamic_voice_waveform.dart';
import '../widgets/kids_quiz_bottom_sheet.dart';
import '../widgets/dynamic_interactive_bottom_sheet.dart';
import '../widgets/rive_animated_buddy.dart';
import '../widgets/star_jar_celebration_overlay.dart';
import '../widgets/call_summary_sheet.dart';
import '../widgets/mystery_box_sheet.dart';
import 'kids_profile_full_screen.dart';
import 'kids_social_lobby_screen.dart';
import 'adventure_map_screen.dart';
import 'splash_screen.dart';

/// Dedicated Puruva AI Kids Interactive Learning Dashboard.
/// Split 40% Left Panel (Animated Lip-Sync AI + Live Call) and 60% Right Panel (Interactive Learning & Karaoke).
class KidsInteractiveDashboardScreen extends StatefulWidget {
  final String? callId;
  final String? preloadedToken;
  final String? preloadedLiveKitUrl;
  final String? preloadedRoomName;

  const KidsInteractiveDashboardScreen({
    super.key,
    this.callId,
    this.preloadedToken,
    this.preloadedLiveKitUrl,
    this.preloadedRoomName,
  });

  @override
  State<KidsInteractiveDashboardScreen> createState() => _KidsInteractiveDashboardScreenState();
}

class _KidsInteractiveDashboardScreenState extends State<KidsInteractiveDashboardScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  // LiveKit Connection State
  Room? _room;
  EventsListener<RoomEvent>? _listener;
  bool _isConnected = false;
  bool _isConnecting = true;
  bool _isMuted = false;
  bool _isSpeakerOn = true;
  bool _isCallControlsExpanded = false;
  bool _isAiPaused = false;
  bool _isAiSpeaking = false;
  bool _isUserSpeaking = false;
  double _currentAudioLevel = 0.0;
  String? _currentCallId;

  // Offline/Online universal Text-to-Speech Engine
  final FlutterTts _flutterTts = FlutterTts();

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  // Call & Presence timers
  Timer? _callTimer;
  Timer? _presenceTimer;
  Timer? _controlsHideTimer;
  bool _showCharacterControls = false;
  int _callDurationSeconds = 0;
  final ValueNotifier<int> _callDurationNotifier = ValueNotifier<int>(0);

  // AI Persona & Emotion
  Map<String, dynamic>? _activeCharacter;
  String _characterEmotion = 'neutral';
  String _currentRiveCharacter = 'assets/characters/little_machine.riv';
  final StarCelebrationController _celebrationController = StarCelebrationController();

  // Speech, Captions & Karaoke State
  String _liveSubtitle = 'Namaste! Main hoon aapki Puruva AI 🌸';
  String _lastKidTranscription = '';
  String _activeSpeakerRole = 'assistant'; // 'assistant' | 'user' | 'idle'
  List<String> _karaokeWords = [];
  int _highlightedWordIndex = 0;
  Timer? _karaokeTimer;

  // Interactive Content State
  Map<String, dynamic>? _activeInteractiveSheetData;
  Map<String, dynamic>? _activeQuizQuestionData;
  final StreamController<Map<String, dynamic>> _quizResultController =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _interactiveSheetUpdateController =
      StreamController<Map<String, dynamic>>.broadcast();

  // Right Panel Navigation Menu
  bool _isMenuOpen = false;
  int _selectedMenuTab = 0; // 0: Activities, 1: Call, 2: Friends, 3: Reports, 4: Profile

  // Selected Learning Category (Default to 'AI Mode' per user instruction)
  String _selectedCategory = 'AI Mode';
  String _currentActivityId = 'ai_mode';

  // Dynamic Random Voice Prompt Starters (Refreshes dynamically with rich kids curiosities)
  List<Map<String, dynamic>> _randomPromptStarters = [];

  void _onKidsContentSynced() {
    if (!mounted) return;
    _refreshRandomPromptStarters();
  }

  void _refreshRandomPromptStarters() {
    final sync = KidsContentSyncService.instance;
    final List<Map<String, dynamic>> syncedList = [];
    for (final item in [...sync.questions, ...sync.puzzles, ...sync.quests, ...sync.stories]) {
      final type = (item['resource_type'] ?? 'question').toString();
      final cat = (item['category'] ?? 'GK').toString();
      final cls = (item['class_level'] ?? 'Class 1').toString();
      final ageMin = item['age_min'] ?? 4;
      final ageMax = item['age_max'] ?? 10;
      syncedList.add({
        'id': item['id'],
        'emoji': item['emoji'] ?? '🌟',
        'title': '${item['title']} ($cat • $cls)',
        'topicKey': type == 'story' ? 'api_story' : 'api_quiz',
        'gradient': type == 'story'
            ? [const Color(0xff10b981), const Color(0xff06b6d4)]
            : (type == 'puzzle' || type == 'quest'
                ? [const Color(0xff8b5cf6), const Color(0xffec4899)]
                : [const Color(0xfff59e0b), const Color(0xffef4444)]),
        'api_resource': item,
        'meta_label': '$cat • $cls • Age $ageMin-$ageMax',
      });
    }

    final list = syncedList.isNotEmpty
        ? syncedList
        : List<Map<String, dynamic>>.from(_masterPromptStarters);
    list.shuffle();
    setState(() {
      _randomPromptStarters = list.take(5).toList();
    });
  }

  // Animation Controllers
  late AnimationController _listeningRippleController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    try {
      // Keep screen always awake on kids interactive dashboard
      WakelockPlus.enable();
    } catch (_) {}
    _currentCallId = widget.callId;

    _listeningRippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();

    _refreshRandomPromptStarters();
    KidsContentSyncService.instance.addListener(_onKidsContentSynced);
    _initProfileAndAgeSync();
    KidsAppControlService.instance.fetchAndApply();
    SignalRService().init();
    SignalRService().onIncomingAdminCall = (data) {
      if (!mounted) return;
      final callId = data['callId']?.toString() ?? '';
      final caller = data['callerUsername']?.toString() ?? 'Puruva Admin';
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: Text('📞 Incoming Call from $caller'),
          content: const Text('Admin is calling you. Accept to connect right here on your dashboard!'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                SignalRService().rejectCall(callId);
              },
              child: const Text('Reject', style: TextStyle(color: Colors.red)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                SignalRService().acceptCall(callId);
              },
              child: const Text('Accept'),
            ),
          ],
        ),
      );
    };
    SignalRService().sendHttpHeartbeat();
    _presenceTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      SignalRService().sendHttpHeartbeat();
      SignalRService().setHostOnline();
    });
    _initTts();
    _updateKaraokeWords(_liveSubtitle);
    _connectToLiveKit();

    // LiveKit AI agent handles voice greeting directly through WebRTC audio channel.
  }

  Future<void> _initTts() async {
    try {
      await _flutterTts.setLanguage("hi-IN");
      await _flutterTts.setSpeechRate(0.38); // Calm, gentle and child-friendly speech pace
      await _flutterTts.setPitch(1.15);
      _flutterTts.setStartHandler(() {
        if (mounted) setState(() => _isAiSpeaking = true);
      });
      _flutterTts.setCompletionHandler(() {
        if (mounted) {
          setState(() {
            _isAiSpeaking = false;
            _highlightedWordIndex = _karaokeWords.isNotEmpty ? _karaokeWords.length - 1 : 0;
          });
        }
      });
      _flutterTts.setErrorHandler((msg) {
        if (mounted) setState(() => _isAiSpeaking = false);
      });
      _flutterTts.setProgressHandler((String text, int start, int end, String word) {
        if (!mounted || _karaokeWords.isEmpty) return;
        final cleanCurrent = word.replaceAll(RegExp(r'[^\w\s]'), '').toLowerCase();
        for (int i = 0; i < _karaokeWords.length; i++) {
          final cleanW = _karaokeWords[i].replaceAll(RegExp(r'[^\w\s]'), '').toLowerCase();
          if (cleanW.isNotEmpty && (cleanW == cleanCurrent || cleanW.startsWith(cleanCurrent))) {
            if (i >= _highlightedWordIndex) {
              setState(() => _highlightedWordIndex = i);
            }
            break;
          }
        }
      });
    } catch (e) {
      debugPrint('[TTS] Init error: $e');
    }
  }

  Future<void> _speakText(String text) async {
    if (text.isEmpty) return;
    setState(() {
      _liveSubtitle = text;
      _updateKaraokeWords(text);
    });

    // In LiveKit Call mode or when connected/connecting, the remote LiveKit AI Agent handles speech!
    // NEVER allow local device Flutter TTS to speak during an AI call session.
    final bool isCallingSession = widget.callId != null || _isConnecting || _isConnected || _room != null;
    if (isCallingSession) {
      try {
        await _flutterTts.stop();
      } catch (_) {}
      return;
    }

    // Fallback: ONLY when running standalone offline without any LiveKit callId
    try {
      await _flutterTts.stop();
      await _flutterTts.speak(text);
    } catch (e) {
      debugPrint('[TTS] Speak error: $e');
    }
  }

  void _updateKaraokeWords(String text) {
    final words = text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    _karaokeTimer?.cancel();
    setState(() {
      _karaokeWords = words;
      _highlightedWordIndex = 0;
    });

    if (words.isNotEmpty) {
      final interval = (words.length > 20) ? 320 : 390;
      _karaokeTimer = Timer.periodic(Duration(milliseconds: interval), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        if (_highlightedWordIndex < _karaokeWords.length - 1) {
          setState(() => _highlightedWordIndex++);
        } else {
          t.cancel();
        }
      });
    }
  }

  Future<void> _connectToLiveKit() async {
    try {
      setState(() {
        _isConnecting = true;
      });

      // Request runtime mic permission
      try {
        await Permission.microphone.request();
      } catch (_) {}

      String token = widget.preloadedToken ?? '';
      String liveKitUrl = widget.preloadedLiveKitUrl ?? '';
      String? callId = widget.callId;

      // If tokens not preloaded, request call start from API BEFORE playing ringback
      if (token.isEmpty || liveKitUrl.isEmpty) {
        final res = await AiCallService.startAiCall(
          personaId: 'persona_role_kids_learning',
          language: KidsProfileService.instance.language,
          gender: 'female',
        );
        token = (res['livekitToken'] ?? res['token'] ?? '').toString();
        liveKitUrl = (res['livekitUrl'] ?? res['liveKitUrl'] ?? res['url'] ?? '').toString();
        callId = res['callId']?.toString() ?? callId;
        _currentCallId = callId;
        if (res['persona'] != null && res['persona'] is Map) {
          _activeCharacter = Map<String, dynamic>.from(res['persona'] as Map);
        }
      }

      if (token.isEmpty || liveKitUrl.isEmpty) {
        throw Exception('LiveKit connection details unavailable');
      }

      RingtoneService().playRingback();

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

      try {
        final hostIp = Uri.parse(ApiClient.baseUrl).host;
        if (hostIp.isNotEmpty &&
            (liveKitUrl.contains('localhost') ||
                liveKitUrl.contains('127.0.0.1') ||
                liveKitUrl.contains('livekit'))) {
          liveKitUrl = liveKitUrl
              .replaceAll('localhost', hostIp)
              .replaceAll('127.0.0.1', hostIp)
              .replaceAll('livekit', hostIp);
        }
      } catch (_) {}

      await room.connect(liveKitUrl, token);
      await RingtoneService().stop();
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
        WakelockPlus.enable();
        HapticFeedback.heavyImpact();
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _room = room;
        _isConnected = true;
        _isConnecting = false;
      });

      _startTimer();
    } catch (e) {
      debugPrint('[Puruva AI] LiveKit connection error: $e');
      await RingtoneService().stop();
      if (!mounted) return;
      final errStr = e.toString();
      final isLowBalance = errStr.contains('LOW_BALANCE') || errStr.toLowerCase().contains('balance');
      final friendlyMsg = isLowBalance
          ? 'Wallet balance kam hai! Kripya recharge karein ya Admin se balance badhwayein.'
          : 'Call connect nahi ho payi. Internet check karke dobara koshish karein.';
      setState(() {
        _isConnecting = false;
        _liveSubtitle = friendlyMsg;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyMsg),
          backgroundColor: isLowBalance ? const Color(0xffdc2626) : const Color(0xffb45309),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  void _setUpRoomListeners() {
    final listener = _listener;
    if (listener == null) return;

    listener
      ..on<RoomDisconnectedEvent>((event) {
        if (!mounted) return;
        setState(() {
          _isConnected = false;
        });
      })
      ..on<ActiveSpeakersChangedEvent>((event) {
        if (!mounted) return;
        final remoteSpeaking = event.speakers.any((s) => s.identity != _room?.localParticipant?.identity);
        final localSpeaking = event.speakers.any((s) => s.identity == _room?.localParticipant?.identity);
        double maxLevel = 0.0;
        for (final s in event.speakers) {
          if (s.audioLevel > maxLevel) maxLevel = s.audioLevel;
        }

        if (remoteSpeaking) {
          try {
            _flutterTts.stop();
          } catch (_) {}
        }

        setState(() {
          _isAiSpeaking = remoteSpeaking;
          _isUserSpeaking = localSpeaking;
          _currentAudioLevel = maxLevel;
          if (remoteSpeaking) {
            _activeSpeakerRole = 'assistant';
          } else if (localSpeaking) {
            _activeSpeakerRole = 'user';
          } else if (_isConnected) {
          }
        });
      })
      ..on<DataReceivedEvent>((event) {
        if (!mounted) return;
        try {
          final raw = utf8.decode(event.data);
          final data = jsonDecode(raw);
          if (data is Map) {
            final type = data['type']?.toString();
            if (type == 'caption') {
              final text = data['text']?.toString() ?? '';
              final role = data['role']?.toString() ?? data['sender']?.toString() ?? 'assistant';
              if (role == 'assistant' && text.isNotEmpty) {
                setState(() {
                  _liveSubtitle = text;
                  _activeSpeakerRole = 'assistant';
                  _updateKaraokeWords(text);
                });
              } else if (role == 'user' && text.isNotEmpty) {
                setState(() {
                  _lastKidTranscription = text;
                  _activeSpeakerRole = 'user';
                });
                _checkAndAutoSelectVoiceOption(text);
              }
            } else if (type == 'user_transcription') {
              final userText = data['text']?.toString() ?? '';
              if (userText.isNotEmpty) {
                setState(() {
                  _lastKidTranscription = userText;
                  _activeSpeakerRole = 'user';
                });
                _checkAndAutoSelectVoiceOption(userText);
              }
            } else if (type == 'transcript') {
              final text = data['text']?.toString() ?? '';
              final isUser = data['role'] == 'user' || data['sender'] == 'user' || data['is_user'] == true;
              if (!isUser && text.isNotEmpty) {
                setState(() {
                  _liveSubtitle = text;
                  _activeSpeakerRole = 'assistant';
                  _updateKaraokeWords(text);
                });
              } else if (text.isNotEmpty) {
                setState(() {
                  _lastKidTranscription = text;
                  _activeSpeakerRole = 'user';
                });
                _checkAndAutoSelectVoiceOption(text);
              }
            } else if (type == 'character_info') {
              setState(() => _activeCharacter = Map<String, dynamic>.from(data));
            } else if (type == 'celebration_reward') {
              final earned = (data['stars_earned'] is num) ? (data['stars_earned'] as num).toInt() : 1;
              final total = (data['total_stars'] is num)
                  ? (data['total_stars'] as num).toInt()
                  : (_celebrationController.totalStars + earned);
              final emo = data['emotion']?.toString() ?? 'celebrating';
              setState(() => _characterEmotion = emo);
              _celebrationController.triggerReward(starsEarned: earned, newTotal: total);
              Future.delayed(const Duration(milliseconds: 3200), () {
                if (mounted && _characterEmotion == 'celebrating') {
                  setState(() => _characterEmotion = 'neutral');
                }
              });
            } else if (type == 'character_emotion') {
              final emo = data['emotion']?.toString() ?? 'neutral';
              setState(() => _characterEmotion = emo);
            } else if (type == 'ai_pause_state') {
              final paused = data['paused'] == true;
              setState(() {
                _isAiPaused = paused;
                if (paused) {
                  _isAiSpeaking = false;
                  _currentAudioLevel = 0.0;
                  _karaokeTimer?.cancel();
                  _liveSubtitle = "Paused — Say 'Hey Puruva' or 'Continue'";
                } else {
                  _liveSubtitle = 'Haan, main sun rahi hoon! Bolo kya karein?';
                }
              });
              if (paused) {
                try { _flutterTts.stop(); } catch (_) {}
              }
            } else if (type == 'open_friend_call') {
              if (mounted) {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const KidsSocialLobbyScreen(initialTab: 1)),
                );
              }
            } else if (type == 'interactive_sheet') {
              final normalized = _normalizeSheetImageUrls(Map<String, dynamic>.from(data));
              final action = normalized['action']?.toString() ?? 'open';
              if (action == 'open') {
                setState(() {
                  _activeInteractiveSheetData = normalized;
                  _activeQuizQuestionData = null;
                  _isMenuOpen = false; // Auto close menu to show activity!
                });
              } else if (action == 'update') {
                _interactiveSheetUpdateController.add(normalized);
              } else if (action == 'close') {
                setState(() => _activeInteractiveSheetData = null);
              }
            } else if (type == 'quiz_question') {
              final normalizedQ = _normalizeSheetImageUrls(Map<String, dynamic>.from(data));
              setState(() {
                _activeQuizQuestionData = normalizedQ;
                _activeInteractiveSheetData = null;
                _isMenuOpen = false; // Auto close menu to show quiz!
              });
            } else if (type == 'quiz_result') {
              _quizResultController.add(Map<String, dynamic>.from(data));
            } else if (type == 'godot_event_port') {
              // Agent SkillLayer server port discovery
              AgentSkillBridge.instance.onPortBroadcast(Map<String, dynamic>.from(data));
            }
          }
        } catch (_) {}
      });
  }

  Map<String, dynamic> _normalizeSheetImageUrls(Map<String, dynamic> src) {
    dynamic walk(dynamic node) {
      if (node is Map) {
        final out = <String, dynamic>{};
        node.forEach((k, v) {
          if ((k == 'image_url' || k == 'poster_url' || k == 'url') && v is String && v.startsWith('/')) {
            out[k.toString()] = '${ApiClient.baseUrl}$v';
          } else {
            out[k.toString()] = walk(v);
          }
        });
        return out;
      } else if (node is List) {
        return node.map((e) {
          if (e is String && e.startsWith('/')) return '${ApiClient.baseUrl}$e';
          return walk(e);
        }).toList();
      }
      return node;
    }
    return Map<String, dynamic>.from(walk(src) as Map);
  }

  void _startTimer() {
    _callTimer?.cancel();
    _presenceTimer?.cancel();
    _callTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      _callDurationSeconds++;
      _callDurationNotifier.value = _callDurationSeconds;
    });
  }

  void _checkAndAutoSelectVoiceOption(String spokenText) {
    if (spokenText.trim().isEmpty) return;
    final cleanSpeech = spokenText.toLowerCase().trim();

    // 1. Check if an active interactive sheet with options is open
    if (_activeInteractiveSheetData != null) {
      final comp = _activeInteractiveSheetData!['component']?.toString() ?? '';
      final rawOptions = _activeInteractiveSheetData!['options'] as List? ?? [];
      if (rawOptions.isNotEmpty) {
        String? matchedOption;
        int matchedIndex = -1;

        for (int i = 0; i < rawOptions.length; i++) {
          final optStr = rawOptions[i].toString();
          final optClean = optStr.toLowerCase();
          final tokens = optClean
              .replaceAll(RegExp(r'[\(\),.!?]'), ' ')
              .split(RegExp(r'\s+'))
              .where((t) => t.length >= 3)
              .toList();

          bool match = cleanSpeech.contains(optClean) || optClean.contains(cleanSpeech);
          if (!match) {
            for (final token in tokens) {
              if (cleanSpeech.contains(token)) {
                match = true;
                break;
              }
            }
          }

          if (!match) {
            if (i == 0 && (cleanSpeech.contains('pehla') || cleanSpeech.contains('first') || cleanSpeech.contains('option a') || cleanSpeech == 'a' || cleanSpeech.contains('number 1') || cleanSpeech.contains('no 1') || cleanSpeech.contains('ek number'))) {
              match = true;
            } else if (i == 1 && (cleanSpeech.contains('dusra') || cleanSpeech.contains('doosra') || cleanSpeech.contains('second') || cleanSpeech.contains('option b') || cleanSpeech == 'b' || cleanSpeech.contains('number 2') || cleanSpeech.contains('no 2') || cleanSpeech.contains('do number'))) {
              match = true;
            } else if (i == 2 && (cleanSpeech.contains('teesra') || cleanSpeech.contains('tisra') || cleanSpeech.contains('third') || cleanSpeech.contains('option c') || cleanSpeech == 'c' || cleanSpeech.contains('number 3') || cleanSpeech.contains('no 3') || cleanSpeech.contains('teen number'))) {
              match = true;
            } else if (i == 3 && (cleanSpeech.contains('chautha') || cleanSpeech.contains('fourth') || cleanSpeech.contains('option d') || cleanSpeech == 'd' || cleanSpeech.contains('number 4') || cleanSpeech.contains('no 4') || cleanSpeech.contains('char number'))) {
              match = true;
            }
          }

          if (match) {
            matchedOption = optStr;
            matchedIndex = i;
            break;
          }
        }

        if (matchedOption != null) {
          _interactiveSheetUpdateController.add({
            'action': 'auto_select_option',
            'component': comp,
            'selected_option': matchedOption,
            'option_index': matchedIndex,
          });

          try {
            final payload = jsonEncode({
              'type': 'interactive_ui_response',
              'sheet_id': _activeInteractiveSheetData!['sheet_id'],
              'component': comp,
              'selected_option_id': matchedOption,
              'selected_option_text': matchedOption,
            });
            _room?.localParticipant?.publishData(utf8.encode(payload), reliable: true);
          } catch (_) {}
          return;
        }
      }
    }

    // 2. Check if a standalone quiz question is active (_activeQuizQuestionData)
    if (_activeQuizQuestionData != null) {
      final rawOptions = _activeQuizQuestionData!['options'] as List? ?? [];
      for (int i = 0; i < rawOptions.length; i++) {
        final opt = rawOptions[i].toString();
        final optClean = opt.toLowerCase();
        if (cleanSpeech.contains(optClean) || optClean.contains(cleanSpeech)) {
          _quizResultController.add({
            'type': 'auto_select_option',
            'selected_index': i,
            'selected_text': opt,
          });
          return;
        }
      }
    }
  }

  String _formatDuration(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String _formatSingleLineText(String text) {
    if (text.isEmpty) return text;
    final clean = text.trim();
    final lines = clean.split(RegExp(r'[\r\n]+')).where((s) => s.trim().isNotEmpty).toList();
    if (lines.length > 1) {
      return lines.last.trim();
    }
    return clean.replaceAll(RegExp(r'[\r\n]+'), ' ');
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

  Widget _buildRoundButton({
    required IconData icon,
    required bool isActive,
    required Color activeColor,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive ? activeColor.withOpacity(0.25) : Colors.white.withOpacity(0.08),
              border: Border.all(
                color: isActive ? activeColor : Colors.white.withOpacity(0.14),
                width: 1.2,
              ),
            ),
            child: Icon(icon, color: isActive ? activeColor : Colors.white, size: 20),
          ),
          const SizedBox(height: 3),
          Text(label, style: const TextStyle(color: Colors.white60, fontSize: 10, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _buildMiniControlButton({
    required IconData icon,
    required bool isActive,
    required Color activeColor,
    required VoidCallback onTap,
    double size = 32,
    double iconSize = 16,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isActive ? activeColor.withOpacity(0.28) : Colors.white.withOpacity(0.09),
          border: Border.all(
            color: isActive ? activeColor : Colors.white.withOpacity(0.18),
            width: 1.2,
          ),
          boxShadow: isActive
              ? [BoxShadow(color: activeColor.withOpacity(0.35), blurRadius: 6, offset: const Offset(0, 1))]
              : null,
        ),
        child: Icon(icon, color: isActive ? activeColor : Colors.white, size: iconSize),
      ),
    );
  }

  Widget _buildMiniCallButton({double size = 38, double iconSize = 19}) {
    return GestureDetector(
      onTap: _isConnected ? () => _disconnectCall(showSummary: true) : _connectToLiveKit,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _isConnected ? const Color(0xffef4444) : const Color(0xff10b981),
          boxShadow: [
            BoxShadow(
              color: (_isConnected ? const Color(0xffef4444) : const Color(0xff10b981)).withOpacity(0.45),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          _isConnected ? Icons.call_end_rounded : Icons.call_rounded,
          color: Colors.white,
          size: iconSize,
        ),
      ),
    );
  }

  Widget _buildFloatingCallControls() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: animation,
            alignment: Alignment.bottomRight,
            child: child,
          ),
        );
      },
      child: !_isCallControlsExpanded
          ? GestureDetector(
              key: const ValueKey('collapsed_call_btn'),
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _isCallControlsExpanded = true);
              },
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xff3b82f6), Color(0xff8b5cf6)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xff8b5cf6).withOpacity(0.55),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                  border: Border.all(color: Colors.white.withOpacity(0.35), width: 1.5),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(
                      Icons.call_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    if (_isMuted)
                      Positioned(
                        top: 3,
                        right: 3,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(
                            color: Colors.amber,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            )
          : Container(
              key: const ValueKey('expanded_call_panel_vertical'),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xf5161233), Color(0xf5281b4d)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Colors.white.withOpacity(0.25), width: 1.2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0xaa000000),
                    blurRadius: 16,
                    offset: Offset(0, 4),
                  ),
                  BoxShadow(
                    color: Color(0x448b5cf6),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 1. Speaker Toggle Button (Top)
                  _buildMiniControlButton(
                    icon: _isSpeakerOn ? Icons.volume_up_rounded : Icons.phone_in_talk_rounded,
                    isActive: _isSpeakerOn,
                    activeColor: const Color(0xff8b5cf6),
                    onTap: _toggleSpeaker,
                    size: 38,
                    iconSize: 19,
                  ),
                  const SizedBox(height: 8),

                  // 2. Mute Button (Middle)
                  _buildMiniControlButton(
                    icon: _isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                    isActive: _isMuted,
                    activeColor: Colors.amber,
                    onTap: _toggleMute,
                    size: 38,
                    iconSize: 19,
                  ),
                  const SizedBox(height: 8),

                  // 3. Call End / Reconnect Button
                  _buildMiniCallButton(size: 38, iconSize: 19),
                  const SizedBox(height: 8),

                  // 4. Collapse / Close Button (Bottom, in place of trigger)
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _isCallControlsExpanded = false);
                    },
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withOpacity(0.14),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        color: Colors.white70,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  void _promptParentMathUnlock(BuildContext context) {
    HapticFeedback.mediumImpact();
    final random = DateTime.now().microsecondsSinceEpoch;
    final isAdd = (random % 2 == 0);
    final n1 = 3 + (random % 7); // 3 to 9
    final n2 = 2 + ((random ~/ 10) % 6); // 2 to 7
    final op = isAdd ? '+' : 'x';
    final int correctAnswer = isAdd ? (n1 + n2) : (n1 * n2);

    final Set<int> optionsSet = {correctAnswer};
    int delta = 1;
    while (optionsSet.length < 4) {
      final fake = (random % 2 == 0) ? (correctAnswer + delta) : (correctAnswer - delta);
      if (fake > 0 && fake != correctAnswer) {
        optionsSet.add(fake);
      }
      delta++;
    }
    final optionsList = optionsSet.toList()..shuffle();

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) {
        return Dialog(
          backgroundColor: const Color(0xff161230),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: const Color(0xff8b5cf6).withOpacity(0.2),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xff8b5cf6), width: 1.5),
                  ),
                  child: const Icon(Icons.lock_rounded, color: Color(0xffa855f7), size: 28),
                ),
                const SizedBox(height: 14),
                const Text(
                  '👨‍👩‍👧 Parental Verification',
                  style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                const Text(
                  'To enter Profile & Parent Settings, please solve:',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xff2a184d), Color(0xff181236)]),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xffa855f7).withOpacity(0.5)),
                  ),
                  child: Text(
                    '$n1  $op  $n2  =  ?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: optionsList.map((opt) {
                    return SizedBox(
                      width: 90,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xff231d47),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          side: const BorderSide(color: Color(0xff3f3575)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: () {
                          if (opt == correctAnswer) {
                            Navigator.pop(dialogCtx);
                            HapticFeedback.heavyImpact();
                            _openFullScreenProfile();
                          } else {
                            HapticFeedback.vibrate();
                            Navigator.pop(dialogCtx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('❌ Incorrect answer! Parental access locked.'),
                                backgroundColor: Color(0xffef4444),
                                duration: Duration(seconds: 2),
                              ),
                            );
                          }
                        },
                        child: Text(
                          opt.toString(),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('Cancel', style: TextStyle(color: Colors.white54, fontSize: 13)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openFullScreenProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => KidsProfileFullScreen(
          totalStars: _celebrationController.totalStars,
          callDurationSeconds: _callDurationSeconds,
          currentRiveAsset: _currentRiveCharacter,
          onRiveAssetChanged: (newAsset) {
            setState(() => _currentRiveCharacter = newAsset);
          },
          onLogout: () async {
            await _disconnectCall(showSummary: false);
            await ApiClient.clearSession();
            if (mounted) {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const SplashScreen()),
                (route) => false,
              );
            }
          },
        ),
      ),
    );
    _pushProfileToAgent();
  }

  Future<void> _disconnectCall({bool showSummary = true}) async {
    _callTimer?.cancel();
    _presenceTimer?.cancel();
    // Do not disable wakelock here; keep dashboard screen always on per user preference!
    await RingtoneService().stop();
    await RingtoneService().playDisconnectBeep();

    final duration = _callDurationSeconds;
    final callId = _currentCallId ?? '';
    if (callId.isNotEmpty) {
      AiCallService.endAiCall(callId, duration);
    }
    try {
      await _room?.disconnect();
    } catch (_) {}

    if (mounted) {
      if (showSummary) {
        CallSummarySheet.show(
          context,
          callId: callId,
          title: 'Puruva AI',
          subtitle: 'Kids Learning Buddy 🌸',
          durationSeconds: duration,
          isAiCall: true,
        );
      }
      setState(() {
        _isConnected = false;
        _isAiSpeaking = false;
        _isUserSpeaking = false;
        _currentAudioLevel = 0.0;
        _characterEmotion = 'neutral';
      });
      _karaokeTimer?.cancel();
      try {
        await _flutterTts.stop();
      } catch (_) {}
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      try {
        WakelockPlus.enable();
      } catch (_) {}
    }
  }

  void _sendTopicPrompt(String topicKey, String topicTitle) {
    HapticFeedback.mediumImpact();
    _startRandomActivity(topicKey, topicTitle);
  }

  void _advanceToNextQuestion() {
    if (!mounted) return;
    setState(() => _characterEmotion = 'neutral');
    _startRandomActivity(_currentActivityId, _selectedCategory);
  }

  Future<void> _initProfileAndAgeSync() async {
    await KidsProfileService.instance.load();
    if (!mounted) return;
    if (!KidsProfileService.instance.hasAge) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await KidsProfileModal.show(context, isFirstTime: true);
        _pushProfileToAgent();
      });
    } else {
      await KidsContentSyncService.instance.syncIfNeeded(age: KidsProfileService.instance.age);
    }
  }

  void _pushProfileToAgent() {
    try {
      final p = KidsProfileService.instance;
      if (!p.hasAge || _room?.localParticipant == null) return;
      final payload = jsonEncode({'type': 'kids_profile_update', ...p.toPayload()});
      _room!.localParticipant!.publishData(utf8.encode(payload), reliable: true);
    } catch (_) {}
  }

  @override
  void dispose() {
    SignalRService().onIncomingAdminCall = null;
    WidgetsBinding.instance.removeObserver(this);
    KidsContentSyncService.instance.removeListener(_onKidsContentSynced);
    _callTimer?.cancel();
    _presenceTimer?.cancel();
    _controlsHideTimer?.cancel();
    _karaokeTimer?.cancel();
    _callDurationNotifier.dispose();
    _listeningRippleController.dispose();
    _celebrationController.dispose();
    _quizResultController.close();
    _interactiveSheetUpdateController.close();
    try {
      _flutterTts.stop();
    } catch (_) {}
    RingtoneService().stop();
    try {
      WakelockPlus.disable();
    } catch (_) {}
    final callId = _currentCallId ?? '';
    if (callId.isNotEmpty) {
      AiCallService.endAiCall(callId, _callDurationSeconds);
    }
    _room?.disconnect();
    _listener?.dispose();
    super.dispose();
  }

  void _showControlsTemporarily() {
    _controlsHideTimer?.cancel();
    setState(() => _showCharacterControls = true);
    _controlsHideTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) {
        setState(() => _showCharacterControls = false);
      }
    });
  }

  void _toggleAiPause() {
    HapticFeedback.mediumImpact();
    final nextPaused = !_isAiPaused;
    setState(() {
      _isAiPaused = nextPaused;
      if (nextPaused) {
        _isAiSpeaking = false;
        _currentAudioLevel = 0.0;
        _karaokeTimer?.cancel();
        _liveSubtitle = "Paused — Double-tap or say 'Hey Puruva'";
      } else {
        _liveSubtitle = 'Haan, main sun rahi hoon! Bolo kya karein?';
      }
    });
    if (nextPaused) {
      try { _flutterTts.stop(); } catch (_) {}
    }
    try {
      final pkt = jsonEncode({'type': 'ai_pause_control', 'paused': nextPaused});
      _room?.localParticipant?.publishData(utf8.encode(pkt), reliable: true);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _disconnectCall(showSummary: false);
        if (context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        backgroundColor: const Color(0xff060511),
        drawer: _buildNormalKidsDrawer(),
        body: SafeArea(
          child: Stack(
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWideScreen = constraints.maxWidth >= 650;
                  if (isWideScreen) {
                    // Dual-Pane Horizontal Split: 40% AI Card Left & 60% Interactive Right
                    return Row(
                      children: [
                        Expanded(
                          flex: 40, // Exactly 40% width
                          child: _buildLeftPanel(),
                        ),
                        Container(width: 1.5, color: Colors.white.withOpacity(0.08)),
                        Expanded(
                          flex: 60, // Exactly 60% width
                          child: _buildRightPanel(),
                        ),
                      ],
                    );
                  } else {
                    // Mobile Portrait: Strictly Fixed 45% Top AI Character & 55% Bottom Clean Sheet/Home
                    return Column(
                      children: [
                        Expanded(
                          flex: 45,
                          child: _buildLeftPanel(),
                        ),
                        Container(height: 1.5, color: Colors.white.withOpacity(0.08)),
                        Expanded(
                          flex: 55,
                          child: _buildRightPanel(),
                        ),
                      ],
                    );
                  }
                },
              ),
              // Floating Confetti & Flying Stars Celebration Overlay
              StarCelebrationOverlay(controller: _celebrationController),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // LEFT PANEL (43%): Character, Star Jar, Timer
  // ==========================================
  Widget _buildLeftPanel() {
    final themeColor = _activeCharacter != null && _activeCharacter!['theme_color'] != null
        ? Color(int.parse(_activeCharacter!['theme_color'].toString().replaceAll('#', '0xff')))
        : const Color(0xffec4899);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxHeight < 340;
        // Balanced size so Puruva + speech text + centered Mic pill fit above 45% fold without clipping
        final avatarSize = isCompact ? 148.0 : 162.0;

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xff0e0b24),
                Color(0xff070614),
              ],
            ),
          ),
          child: Stack(
            children: [
              SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Top Bar on AI Panel: Top-Left Menu (☰) + Star Jar + Call Timer & Status
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Normal Top-Left Hamburger Menu Button (opens standard left Drawer)
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                _scaffoldKey.currentState?.openDrawer();
                              },
                              child: Container(
                                padding: const EdgeInsets.all(7),
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.10),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.white.withOpacity(0.16)),
                                ),
                                child: const Icon(Icons.menu_rounded, color: Colors.white, size: 19),
                              ),
                            ),
                            AnimatedBuilder(
                              animation: _celebrationController,
                              builder: (context, _) => StarJarWidget(starCount: _celebrationController.totalStars),
                            ),
                          ],
                        ),
                        // Call Timer & Pause/Connection status
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: _isAiPaused ? const Color(0x33f59e0b) : Colors.white.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: _isAiPaused ? const Color(0xfff59e0b) : Colors.white.withOpacity(0.12)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _isAiPaused ? Colors.amber : (_isConnected ? const Color(0xff10b981) : Colors.amber),
                                ),
                              ),
                              const SizedBox(width: 5),
                              ValueListenableBuilder<int>(
                                valueListenable: _callDurationNotifier,
                                builder: (_, secs, __) => Text(
                                  _isAiPaused ? 'PAUSED' : _formatDuration(secs),
                                  style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 2),

                    // Center AI Animated Character (only when connected) OR Start Talking Button (when disconnected)
                    RepaintBoundary(
                      child: _isConnected
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                // Left Sound Bar (Dynamic Audio Waveform)
                                DynamicVoiceWaveform(
                                  audioLevel: _currentAudioLevel,
                                  isSpeaking: _isAiSpeaking || _isUserSpeaking,
                                  primaryColor: _isAiSpeaking ? themeColor : const Color(0xff10b981),
                                  height: 52,
                                  barCount: 3,
                                ),
                                const SizedBox(width: 6),

                                // Center Interactive AI Animated Character:
                                // Single tap = show Pause/Mute/Disconnect/Speaker for 5s
                                // Double tap = toggle Pause / Resume immediately!
                                GestureDetector(
                                  onTap: _showControlsTemporarily,
                                  onDoubleTap: _toggleAiPause,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Opacity(
                                        opacity: _isAiPaused ? 0.65 : 1.0,
                                        child: RiveAnimatedBuddy(
                                          isAiSpeaking: _isAiPaused ? false : _isAiSpeaking,
                                          audioLevel: _isAiPaused ? 0.0 : _currentAudioLevel,
                                          character: _activeCharacter,
                                          themeColor: themeColor,
                                          size: avatarSize,
                                          emotion: _isAiPaused ? 'neutral' : _characterEmotion,
                                          riveAsset: _currentRiveCharacter,
                                        ),
                                      ),
                                      if (_isAiPaused)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: const Color(0xd9110e24),
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(color: Colors.amberAccent),
                                          ),
                                          child: const Text(
                                            '⏸️ PAUSED',
                                            style: TextStyle(color: Colors.amberAccent, fontSize: 11, fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),

                                const SizedBox(width: 6),

                                // Right Sound Bar (Dynamic Audio Waveform)
                                DynamicVoiceWaveform(
                                  audioLevel: _currentAudioLevel,
                                  isSpeaking: _isAiSpeaking || _isUserSpeaking,
                                  primaryColor: _isAiSpeaking ? themeColor : const Color(0xff10b981),
                                  height: 52,
                                  barCount: 3,
                                ),
                              ],
                            )
                          : SizedBox(
                              height: avatarSize,
                              child: Center(
                                child: GestureDetector(
                                  onTap: _connectToLiveKit,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [Color(0xff10b981), Color(0xff059669)],
                                      ),
                                      borderRadius: BorderRadius.circular(28),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xff10b981).withOpacity(0.45),
                                          blurRadius: 18,
                                          spreadRadius: 2,
                                        ),
                                      ],
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.play_arrow_rounded, color: Colors.white, size: 32),
                                        SizedBox(width: 8),
                                        Text(
                                          'Start Puruva AI',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ),

                    // Speech text on TOP, controls on tap (5s auto-hide), and speaking/listening icon CENTERED below
                    _buildCompactRelativeTranscript(themeColor),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCompactRelativeTranscript(Color themeColor) {
    final bool isUserSpeaking = !_isAiSpeaking &&
        (_isUserSpeaking || _activeSpeakerRole == 'user');
    final String displayText;
    if (_isAiPaused) {
      displayText = "⏸️ Paused • Double-tap character or say 'Continue'";
    } else if (_isAiSpeaking) {
      displayText = _liveSubtitle.isNotEmpty
          ? _formatSingleLineText(_liveSubtitle)
          : (_karaokeWords.isNotEmpty ? _karaokeWords.join(' ') : 'Puruva bol rahi hai...');
    } else if (_lastKidTranscription.isNotEmpty) {
      displayText = '“${_formatSingleLineText(_lastKidTranscription)}”';
    } else if (_liveSubtitle.isNotEmpty) {
      displayText = _formatSingleLineText(_liveSubtitle);
    } else if (_isConnecting) {
      displayText = 'Connecting...';
    } else if (isUserSpeaking) {
      displayText = 'Sun rahi hoon...';
    } else {
      displayText = 'Tap character for controls • Double-tap to pause';
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4, left: 10, right: 10, bottom: 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 1. Speech Text ON TOP OR 5-sec Auto-Hide Control Pill Bar (Pause, Mute, Disconnect, Speaker)
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: _showCharacterControls
                ? Container(
                    key: const ValueKey('char_ctrl_bar'),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xf0181436),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildOverlayActionChip(
                          icon: _isAiPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                          label: _isAiPaused ? 'Resume' : 'Pause',
                          color: Colors.amber,
                          onTap: () {
                            _toggleAiPause();
                            _showControlsTemporarily();
                          },
                        ),
                        const SizedBox(width: 6),
                        _buildOverlayActionChip(
                          icon: _isMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                          label: _isMuted ? 'Unmute' : 'Mute',
                          color: _isMuted ? Colors.amber : const Color(0xff38bdf8),
                          onTap: () {
                            _toggleMute();
                            _showControlsTemporarily();
                          },
                        ),
                        const SizedBox(width: 6),
                        _buildOverlayActionChip(
                          icon: _isSpeakerOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                          label: 'Speaker',
                          color: _isSpeakerOn ? const Color(0xff10b981) : Colors.grey,
                          onTap: () {
                            _toggleSpeaker();
                            _showControlsTemporarily();
                          },
                        ),
                        const SizedBox(width: 6),
                        _buildOverlayActionChip(
                          icon: Icons.call_end_rounded,
                          label: 'End',
                          color: const Color(0xffef4444),
                          onTap: () {
                            setState(() => _showCharacterControls = false);
                            if (_isConnected) {
                              _disconnectCall(showSummary: true);
                            } else {
                              _connectToLiveKit();
                            }
                          },
                        ),
                      ],
                    ),
                  )
                : Padding(
                    key: const ValueKey('speech_text_top'),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    child: Text(
                      displayText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _isAiPaused
                            ? Colors.amberAccent
                            : (_isAiSpeaking ? Colors.white : (isUserSpeaking ? const Color(0xff6ee7b7) : Colors.white70)),
                        fontSize: 12,
                        fontWeight: (_isAiSpeaking || isUserSpeaking) ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
          ),

          const SizedBox(height: 4),

          // 2. Speaking / Listening Mic Icon CENTERED BELOW
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: (_isAiPaused
                        ? Colors.amber
                        : (_isAiSpeaking ? themeColor : (isUserSpeaking ? const Color(0xff10b981) : const Color(0xff06b6d4))))
                    .withOpacity(0.18),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: (_isAiPaused
                          ? Colors.amber
                          : (_isAiSpeaking ? themeColor : (isUserSpeaking ? const Color(0xff10b981) : const Color(0xff06b6d4))))
                      .withOpacity(0.5),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_isAiPaused)
                    const Icon(Icons.pause_rounded, size: 15, color: Colors.amberAccent)
                  else if (_isAiSpeaking)
                    Icon(Icons.graphic_eq_rounded, size: 15, color: themeColor)
                  else
                    AnimatedBuilder(
                      animation: _listeningRippleController,
                      builder: (context, _) {
                        final scale = 0.92 + (_listeningRippleController.value * 0.18);
                        return Transform.scale(
                          scale: scale,
                          child: Icon(
                            isUserSpeaking ? Icons.record_voice_over_rounded : Icons.mic_rounded,
                            size: 15,
                            color: isUserSpeaking ? const Color(0xff10b981) : const Color(0xff06b6d4),
                          ),
                        );
                      },
                    ),
                  const SizedBox(width: 5),
                  Text(
                    _isAiPaused ? 'Paused' : (_isAiSpeaking ? 'Speaking' : (isUserSpeaking ? 'Listening' : 'Mic On')),
                    style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverlayActionChip({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withOpacity(0.24),
              shape: BoxShape.circle,
              border: Border.all(color: color.withOpacity(0.85), width: 1.5),
              boxShadow: [
                BoxShadow(color: color.withOpacity(0.28), blurRadius: 8),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 19),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 9.5, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // RIGHT / BOTTOM PANEL (55%): Full Question, Story, or Clean Kids Home
  // ==========================================
  Widget _buildRightPanel() {
    final bool hasOverlay = _isMenuOpen || _activeInteractiveSheetData != null || _activeQuizQuestionData != null;
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xff090718),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasOverlay)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      setState(() {
                        _isMenuOpen = false;
                        _activeInteractiveSheetData = null;
                        _activeQuizQuestionData = null;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xff1e1842),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 13),
                          SizedBox(width: 5),
                          Text('Back', style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              child: Align(
                alignment: Alignment.topCenter,
                child: _buildRightPanelContent(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getHeaderBadgeColor() {
    if (_isMenuOpen) return const Color(0xffa855f7);
    if (_activeQuizQuestionData != null) return const Color(0xfff97316);
    if (_activeInteractiveSheetData != null) return const Color(0xff06b6d4);
    if (_isAiSpeaking) return const Color(0xffec4899);
    if (_selectedCategory == 'AI Mode') return const Color(0xff3b82f6);
    return const Color(0xff10b981);
  }

  String _getHeaderBadgeEmoji() {
    if (_isMenuOpen) return '🧭';
    if (_activeQuizQuestionData != null) return '🎯';
    if (_activeInteractiveSheetData != null) return '✨';
    if (_isAiSpeaking) return '🎶';
    if (_selectedCategory == 'AI Mode') return '🤖';
    return '👂';
  }

  String _getHeaderBadgeTitle() {
    if (_isMenuOpen) return 'Puruva Menu';
    if (_activeQuizQuestionData != null) return 'Live Quiz Arena';
    if (_activeInteractiveSheetData != null) return 'Interactive Activity';
    if (_isAiSpeaking) return 'Puruva AI Speaking';
    if (_selectedCategory == 'AI Mode') return 'AI Mode • Ask Anything';
    return 'Listening to You';
  }

  Widget _buildRightPanelContent() {
    // 1. Menu view if user opened the menu
    if (_isMenuOpen) {
      return _buildMenuWorkspace();
    }

    // 2. Active Quiz Question if sent by AI (Full 55% height fit)
    if (_activeQuizQuestionData != null) {
      return Padding(
        key: const ValueKey('quiz_view'),
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
        child: SingleChildScrollView(
          child: KidsQuizBottomSheet(
            isEmbedded: true,
            questionData: _activeQuizQuestionData!,
            resultStream: _quizResultController.stream,
            onDismissed: () {
              setState(() {
                _activeQuizQuestionData = null;
                _selectedCategory = 'AI Mode';
                _currentActivityId = 'ai_mode';
              });
            },
            onOptionSelected: (optIdx, optText) {
              try {
                final payload = jsonEncode({
                  'type': 'quiz_answer',
                  'option_index': optIdx,
                  'option_text': optText,
                });
                _room?.localParticipant?.publishData(utf8.encode(payload), reliable: true);
              } catch (_) {}

              // Instant local feedback & celebration for young learners
              final curr = _activeQuizQuestionData;
              if (curr != null) {
                final correctIdx = curr['correct_index'] as int? ?? 0;
                final isRight = optIdx == correctIdx;
                final earned = isRight ? (curr['stars'] as int? ?? 2) : 1;
                
                Future.delayed(const Duration(milliseconds: 250), () {
                  if (!mounted) return;
                  _quizResultController.add({
                    'type': 'quiz_result',
                    'is_correct': isRight,
                    'correct_index': correctIdx,
                    'stars': earned,
                    'explanation': curr['explanation'] ?? (isRight ? 'Shabash! Bilkul sahi! 🌟' : 'Accha prayas! Agli baar pakka sahi hoga! 💪'),
                  });
                  if (isRight) {
                    _celebrationController.triggerReward(
                      starsEarned: earned,
                      newTotal: _celebrationController.totalStars + earned,
                    );
                    setState(() => _characterEmotion = 'celebrating');
                  }

                  // Non-stop learning: auto-advance to next question so app never dead-ends!
                  Future.delayed(const Duration(milliseconds: 2200), () {
                    if (!mounted) return;
                    _advanceToNextQuestion();
                  });
                });
              }
            },
          ),
        ),
      );
    }

    // 3. Active Interactive Sheet if sent by AI (Full 55% height fit)
    if (_activeInteractiveSheetData != null) {
      final sheetKeyStr = '${_activeInteractiveSheetData!['sheet_id']}_${_activeInteractiveSheetData!['image_url']}_${_activeInteractiveSheetData!['question']}_${_activeInteractiveSheetData!['title']}';
      return Padding(
        key: ValueKey('sheet_view_$sheetKeyStr'),
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
        child: SingleChildScrollView(
          child: DynamicInteractiveBottomSheet(
            key: ValueKey(sheetKeyStr),
            isEmbedded: true,
            sheetData: _activeInteractiveSheetData!,
            updateStream: _interactiveSheetUpdateController.stream,
            onDismissed: () {
              setState(() {
                _activeInteractiveSheetData = null;
                _selectedCategory = 'AI Mode';
                _currentActivityId = 'ai_mode';
              });
            },
            onOptionSelected: (optId, optText) {
              try {
                final payload = jsonEncode({
                  'type': 'interactive_ui_response',
                  'sheet_id': _activeInteractiveSheetData!['sheet_id'],
                  'component': _activeInteractiveSheetData!['component'],
                  'selected_option_id': optId,
                  'selected_option_text': optText,
                });
                _room?.localParticipant?.publishData(utf8.encode(payload), reliable: true);
              } catch (_) {}

              if (optId == 'hread_listen' || optId == 'eread_listen') {
                final d = _activeInteractiveSheetData?['dialogue'] as String? ?? optText;
                _speakText(d);
                return;
              }

              if (optId == 'eread_next' || optId == 'hread_next') {
                _celebrationController.triggerReward(
                  starsEarned: 2,
                  newTotal: _celebrationController.totalStars + 2,
                );
                setState(() => _characterEmotion = 'celebrating');
                Future.delayed(const Duration(milliseconds: 800), () {
                  if (!mounted) return;
                  _advanceToNextQuestion();
                });
                return;
              }
            },
          ),
        ),
      );
    }

    // 4. Default: User Listening & Inline Karaoke View (Never kicks out of active activity!)
    return _buildUserListeningView();
  }

  // ==========================================
  // ==========================================
  // STATE 1 & 2: User Listening & Inline Karaoke View
  // ==========================================
  Widget _buildNormalKidsDrawer() {
    final childName = KidsProfileService.instance.name.isNotEmpty
        ? KidsProfileService.instance.name
        : (ApiClient.user?['name']?.toString() ?? 'Puruva Explorer');
    final ageLabel = KidsProfileService.instance.hasAge ? ' • Age ${KidsProfileService.instance.age}' : '';
    final subActivities = [
      {'id': 'topic_story', 'emoji': '📚', 'title': '10-Scene Moral Stories'},
      {'id': 'topic_abcd', 'emoji': '🔤', 'title': 'English Phonics (A–Z)'},
      {'id': 'topic_hindi', 'emoji': '📖', 'title': 'Hindi Varnamala (अ–ज्ञ)'},
      {'id': 'topic_maths', 'emoji': '🔢', 'title': 'Maths Magic & Counting'},
      {'id': 'topic_animals', 'emoji': '🦁', 'title': 'Animals, Birds & Water World'},
      {'id': 'topic_places', 'emoji': '🏛️', 'title': 'India Favourite Places'},
      {'id': 'topic_games', 'emoji': '🎮', 'title': 'Brain Games & Puzzles'},
      {'id': 'topic_painting', 'emoji': '🎨', 'title': 'Painting & Drawing Canvas'},
      {'id': 'topic_music', 'emoji': '🎹', 'title': 'Rainbow Magic Piano'},
      {'id': 'topic_rhymes', 'emoji': '🎶', 'title': 'Sweet Kids Rhymes'},
      {'id': 'topic_habits', 'emoji': '⭐', 'title': 'Good Habits & Manners'},
      {'id': 'topic_videos', 'emoji': '🎬', 'title': 'Animated Story Theatre'},
    ];

    return Drawer(
      backgroundColor: const Color(0xff0e0b20),
      width: 286,
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xff311b69), Color(0xff181236)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border(bottom: BorderSide(color: Colors.white12)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(colors: [Color(0xff8b5cf6), Color(0xffec4899)]),
                      border: Border.all(color: Colors.white30, width: 2),
                    ),
                    child: const Center(child: Text('🌟', style: TextStyle(fontSize: 22))),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          childName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '⭐ ${_celebrationController.totalStars} Stars$ageLabel',
                          style: const TextStyle(color: Color(0xfffbbf24), fontSize: 11.5, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  ListTile(
                    leading: const Text('🌴', style: TextStyle(fontSize: 20)),
                    title: const Text('Puruva Adventure World (3D)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
                    subtitle: const Text('Jungle, Zoo, Space & More', style: TextStyle(color: Color(0xff86efac), fontSize: 11)),
                    trailing: const Icon(Icons.chevron_right_rounded, color: Colors.white38),
                    onTap: () {
                      Navigator.pop(context);
                      _openAdventureMap();
                    },
                  ),
                  ListTile(
                    leading: const Text('🎁', style: TextStyle(fontSize: 20)),
                    title: const Text("Today's Mystery Box", style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
                    subtitle: const Text('Unlock bonus surprise rewards', style: TextStyle(color: Colors.white54, fontSize: 11)),
                    onTap: () {
                      Navigator.pop(context);
                      _openMysteryBox();
                    },
                  ),
                  ListTile(
                    leading: const Text('👥', style: TextStyle(fontSize: 20)),
                    title: const Text('Friends & Online Play', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
                    subtitle: const Text('Audio/Video call & 2-player games', style: TextStyle(color: Colors.white54, fontSize: 11)),
                    onTap: () {
                      Navigator.pop(context);
                      _openSocialLobby();
                    },
                  ),
                  const Divider(color: Colors.white12),
                  Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      initiallyExpanded: true,
                      leading: const Text('🎯', style: TextStyle(fontSize: 20)),
                      title: const Text('Learning Activities', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13.5)),
                      subtitle: const Text('Opens right below Puruva (55%)', style: TextStyle(color: Color(0xffc084fc), fontSize: 10.5)),
                      iconColor: Colors.white70,
                      collapsedIconColor: Colors.white54,
                      children: subActivities.map((act) {
                        return ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.only(left: 26, right: 16),
                          leading: Text(act['emoji']!, style: const TextStyle(fontSize: 16)),
                          title: Text(act['title']!, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
                          trailing: const Icon(Icons.play_arrow_rounded, color: Color(0xffa78bfa), size: 18),
                          onTap: () {
                            Navigator.pop(context);
                            setState(() => _isMenuOpen = false);
                            _startRandomActivity(act['id']!, act['title']!);
                          },
                        );
                      }).toList(),
                    ),
                  ),
                  const Divider(color: Colors.white12),
                  ListTile(
                    leading: const Icon(Icons.bar_chart_rounded, color: Color(0xfff59e0b)),
                    title: const Text('Learning Reports', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                    onTap: () {
                      Navigator.pop(context);
                      setState(() {
                        _selectedMenuTab = 3;
                        _isMenuOpen = true;
                        _activeInteractiveSheetData = null;
                        _activeQuizQuestionData = null;
                      });
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.tune_rounded, color: Color(0xff38bdf8)),
                    title: const Text('Voice & App Settings', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                    onTap: () {
                      Navigator.pop(context);
                      setState(() {
                        _selectedMenuTab = 1;
                        _isMenuOpen = true;
                        _activeInteractiveSheetData = null;
                        _activeQuizQuestionData = null;
                      });
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.lock_person_rounded, color: Color(0xffa78bfa)),
                    title: const Text('Child Profile & Parent Lock', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                    onTap: () {
                      Navigator.pop(context);
                      _promptParentMathUnlock(context);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserListeningView() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isVeryCompact = constraints.maxHeight < 310;

        return Container(
          key: const ValueKey('listening_view'),
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: isVeryCompact ? 8 : 10,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Inviting Kids Home Quick Cards when App Loads
              Row(
                children: [
                  Expanded(
                    child: _buildHomeQuickCard(
                      emoji: '🌴',
                      label: '3D World',
                      colors: const [Color(0xff065f46), Color(0xff0f766e)],
                      borderColor: const Color(0xff34d399),
                      onTap: _openAdventureMap,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildHomeQuickCard(
                      emoji: '🎁',
                      label: 'Mystery Box',
                      colors: const [Color(0xff78350f), Color(0xffb45309)],
                      borderColor: const Color(0xfffbbf24),
                      onTap: _openMysteryBox,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildHomeQuickCard(
                      emoji: '📖',
                      label: '10-Scene Story',
                      colors: const [Color(0xff3b0764), Color(0xff6d28d9)],
                      borderColor: const Color(0xffc084fc),
                      onTap: () => _startRandomActivity('topic_story', 'Moral Stories'),
                    ),
                  ),
                ],
              ),
              SizedBox(height: isVeryCompact ? 8.0 : 12.0),

              // Clean Section Bar + Well-Proportioned "Naye Sawaal" Button
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xff14112c),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '✨ Aaj Kya Seekhein?',
                      style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800),
                    ),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          _refreshRandomPromptStarters();
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xff7c3aed), Color(0xff6366f1)]),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.refresh_rounded, size: 13, color: Colors.white),
                              SizedBox(width: 4),
                              Text(
                                'Naye Sawaal',
                                style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: isVeryCompact ? 6.0 : 8.0),

              Expanded(
                child: ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  itemCount: _randomPromptStarters.length,
                  itemBuilder: (context, index) {
                    final prompt = _randomPromptStarters[index];
                    return _buildPromptChip(prompt);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHomeQuickCard({
    required String emoji,
    required String label,
    required List<Color> colors,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor.withOpacity(0.65), width: 1.2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPromptChip(Map<String, dynamic> prompt) {
    final emoji = prompt['emoji'] as String? ?? '💡';
    final title = prompt['title'] as String? ?? '';
    final gradient = (prompt['gradient'] as List<Color>?) ?? [const Color(0xff8b5cf6), const Color(0xffec4899)];

    return GestureDetector(
      onTap: () => _onPromptStartersTapped(prompt),
      child: Container(
        margin: const EdgeInsets.only(bottom: 9),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xff141226),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: gradient.first.withOpacity(0.35)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: gradient),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(emoji, style: const TextStyle(fontSize: 16)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white38, size: 13),
          ],
        ),
      ),
    );
  }

  Widget _buildSyncedNotificationPill(Map<String, dynamic> notif) {
    final emoji = (notif['emoji'] ?? '🔔').toString();
    final title = (notif['title'] ?? '').toString();
    final body = (notif['body'] ?? '').toString();
    final actionType = (notif['action_type'] ?? 'open_dashboard').toString();
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        if (actionType == 'open_mystery_box') {
          _openMysteryBox();
        } else if (actionType == 'open_adventure') {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => AdventureMapScreen(callId: _currentCallId)),
          );
        } else {
          _speakText('$title. $body');
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0x22fbbf24),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0x55fbbf24)),
        ),
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 14)),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                '$title — $body',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Color(0xfffde68a), fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xfffbbf24), size: 16),
          ],
        ),
      ),
    );
  }

  void _onPromptStartersTapped(Map<String, dynamic> prompt) {
    HapticFeedback.mediumImpact();
    final apiRes = prompt['api_resource'] as Map<String, dynamic>?;
    if (apiRes != null) {
      final type = (apiRes['resource_type'] ?? 'question').toString();
      final cat = (apiRes['category'] ?? 'GK').toString();
      final cls = (apiRes['class_level'] ?? 'Class 1').toString();
      final ageMin = apiRes['age_min'] ?? 4;
      final ageMax = apiRes['age_max'] ?? 10;
      final badge = '$cat • $cls • Age $ageMin-$ageMax';

      if (type == 'story') {
        final storyText = (apiRes['story_content'] ?? apiRes['prompt_text'] ?? '').toString();
        final moral = (apiRes['moral_text'] ?? '').toString();
        List<Map<String, dynamic>> storyScreens = [];
        try {
          final rawScreens = apiRes['screens_json'];
          if (rawScreens is List) {
            storyScreens = rawScreens.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          } else if (rawScreens is String && rawScreens.trim().startsWith('[')) {
            final parsed = jsonDecode(rawScreens) as List;
            storyScreens = parsed.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          }
        } catch (_) {}
        final firstLine = storyScreens.isNotEmpty
            ? (storyScreens[0]['text']?.toString() ?? storyText)
            : storyText;
        setState(() {
          _activeQuizQuestionData = null;
          _activeInteractiveSheetData = {
            'sheet_id': 'story_${apiRes['id']}',
            'component': 'story',
            'title': (apiRes['title'] ?? 'Story').toString(),
            'badge': badge.toUpperCase(),
            'story': {
              'title': (apiRes['title'] ?? '').toString(),
              'body': storyText,
              'text': firstLine,
              'moral': moral,
              'image_url': (apiRes['image_url'] ?? '').toString(),
              'screens': storyScreens,
            },
            'dialogue': firstLine,
          };
          _liveSubtitle = firstLine;
          _updateKaraokeWords(firstLine);
        });
        _speakText(firstLine);
        return;
      }

      // Handle Admin-managed Image Puzzles (4-Slide Order Puzzle & Photo Slice Jigsaw)
      if (type == 'puzzle') {
        Map<String, dynamic> puzCfg = {};
        try {
          final rawCfg = apiRes['puzzle_config_json'];
          if (rawCfg is Map) {
            puzCfg = Map<String, dynamic>.from(rawCfg);
          } else if (rawCfg is String && rawCfg.trim().startsWith('{')) {
            puzCfg = Map<String, dynamic>.from(jsonDecode(rawCfg) as Map);
          }
        } catch (_) {}
        final mode = puzCfg['mode']?.toString() ?? '';
        final rawSlides = (puzCfg['slides'] as List?) ?? [];
        if (mode == 'slide_order' && rawSlides.length >= 2) {
          final slides = rawSlides.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          final shuffled = List<Map<String, dynamic>>.from(slides);
          if (shuffled.length > 1) {
            shuffled.shuffle();
            bool alreadySorted = true;
            for (int i = 0; i < shuffled.length; i++) {
              if ((shuffled[i]['order'] as num?)?.toInt() != i + 1) {
                alreadySorted = false;
                break;
              }
            }
            if (alreadySorted) {
              final tmp = shuffled[0];
              shuffled[0] = shuffled[1];
              shuffled[1] = tmp;
            }
          }
          final promptText = (apiRes['prompt_text'] ?? apiRes['title'] ?? '').toString();
          setState(() {
            _activeQuizQuestionData = null;
            _activeInteractiveSheetData = {
              'sheet_id': 'slide_puzzle_${apiRes['id']}',
              'component': 'slide_order_puzzle',
              'title': (apiRes['title'] ?? '4-Slide Order Puzzle').toString(),
              'subtitle': promptText,
              'badge': 'SLIDE PUZZLE 🧩',
              'slide_puzzle': {
                'id': apiRes['id'],
                'title': (apiRes['title'] ?? '').toString(),
                'hint': (apiRes['hint_text'] ?? '').toString(),
                'explanation': (apiRes['explanation'] ?? 'Shabash! Bilkul sahi order!').toString(),
                'reward_stars': (apiRes['reward_stars'] as num?)?.toInt() ?? 5,
                'slides': shuffled,
                'is_solved': false,
              },
            };
            _liveSubtitle = promptText;
            _updateKaraokeWords(promptText);
          });
          _speakText(promptText);
          return;
        }
        if (mode == 'jigsaw_grid' && (apiRes['image_url']?.toString().isNotEmpty ?? false)) {
          final rows = (puzCfg['rows'] as num?)?.toInt() ?? 2;
          final cols = (puzCfg['cols'] as num?)?.toInt() ?? 2;
          final tiles = <Map<String, dynamic>>[];
          for (int r = 0; r < rows; r++) {
            for (int c = 0; c < cols; c++) {
              final id = r * cols + c;
              tiles.add({'id': id, 'correct_pos': id, 'current_pos': id, 'row': r, 'col': c, 'total_rows': rows, 'total_cols': cols});
            }
          }
          tiles.shuffle();
          if (tiles.length > 1 && tiles[0]['id'] == 0) {
            final t = tiles[0];
            tiles[0] = tiles[1];
            tiles[1] = t;
          }
          final promptText = (apiRes['prompt_text'] ?? apiRes['title'] ?? '').toString();
          setState(() {
            _activeQuizQuestionData = null;
            _activeInteractiveSheetData = {
              'sheet_id': 'jigsaw_${apiRes['id']}',
              'component': 'jigsaw_puzzle',
              'title': (apiRes['title'] ?? 'Photo Jigsaw').toString(),
              'subtitle': promptText,
              'badge': 'JIGSAW PUZZLE 🧩',
              'puzzle': {
                'id': apiRes['id'],
                'name_hindi': (apiRes['title'] ?? 'Puzzle').toString(),
                'name_english': (apiRes['category'] ?? 'Puzzle').toString(),
                'spelling': '',
                'image_url': apiRes['image_url'].toString(),
                'fact': (apiRes['explanation'] ?? 'Shabash!').toString(),
                'rows': rows,
                'cols': cols,
                'tiles': tiles,
                'is_solved': false,
              },
            };
            _liveSubtitle = promptText;
            _updateKaraokeWords(promptText);
          });
          _speakText(promptText);
          return;
        }
      }

      final opts = KidsContentSyncService.parseJsonStringList(apiRes['options_json']);
      final optImgs = KidsContentSyncService.parseJsonStringList(apiRes['option_images_json']);
      final questionText = (apiRes['prompt_text'] ?? apiRes['title'] ?? '').toString();
      final exp = (apiRes['explanation'] ?? apiRes['hint_text'] ?? 'Shabash!').toString();
      setState(() {
        _activeInteractiveSheetData = null;
        _activeQuizQuestionData = {
          'id': apiRes['id'],
          'title': (apiRes['title'] ?? '').toString(),
          'question': questionText,
          'options': opts.isNotEmpty ? opts : ['Yes', 'No'],
          'option_images': optImgs.map((u) => u.startsWith('/') ? '${ApiClient.baseUrl}$u' : u).toList(),
          'correct_index': (apiRes['correct_index'] as num?)?.toInt() ?? 0,
          'explanation': exp,
          'stars': (apiRes['reward_stars'] as num?)?.toInt() ?? 3,
          'badge': badge,
          'image_url': (() {
            final u = (apiRes['image_url'] ?? '').toString();
            return u.startsWith('/') ? '${ApiClient.baseUrl}$u' : u;
          })(),
        };
        _liveSubtitle = questionText;
        _updateKaraokeWords(questionText);
      });
      _speakText(questionText);
      return;
    }

    final topicKey = prompt['topicKey'] as String? ?? 'topic_curiosity';
    final title = prompt['title'] as String? ?? '';
    final explanation = prompt['explanation'] as String? ?? '';

    // If it's a specific game/story activity that has an interactive engine, launch it!
    if (topicKey == 'tic_tac_toe' || topicKey == 'memory_match' || topicKey == 'topic_story') {
      _sendTopicPrompt(topicKey, title);
      return;
    }

    // Rich Curiosity Explanation Card (Detailed, visual & child-friendly)
    final sheetId = 'curiosity_${prompt['id'] ?? DateTime.now().millisecondsSinceEpoch}';
    setState(() {
      _selectedCategory = 'AI Mode';
      _currentActivityId = 'ai_mode';
      _activeInteractiveSheetData = {
        'sheet_id': sheetId,
        'component': 'media_card',
        'title': title,
        'subtitle': '💡 ${prompt['short_answer'] ?? ''}',
        'badge': 'PURUVA GYAN 🌟',
        'auto_dismiss_seconds': 0, // Stays open so child can explore comfortably
        'media': {
          'image_url': prompt['image_url'] ?? '',
          'caption': prompt['fun_fact'] ?? '',
          'aspect_ratio': 1.4,
        },
        'quick_facts': [
          prompt['point1'] ?? '',
          prompt['point2'] ?? '',
        ],
      };
      _activeQuizQuestionData = null;
      _liveSubtitle = explanation;
      _updateKaraokeWords(explanation);
    });

    // Speak aloud (via LiveKit remote agent or fallback TTS)
    _speakText(explanation);

    // Send data channel event to LiveKit AI agent so it speaks the detailed explanation over WebRTC
    try {
      final payload = jsonEncode({
        'type': 'topic_request',
        'topic': 'topic_curiosity',
        'title': title,
        'question': title,
        'explanation': explanation,
        'speech': explanation,
      });
      _room?.localParticipant?.publishData(utf8.encode(payload), reliable: true);
    } catch (_) {}
  }

  static final List<Map<String, dynamic>> _masterPromptStarters = [
    {
      'id': 'sky_blue',
      'emoji': '🌌',
      'title': 'Aasman neela kyun hota hai?',
      'topicKey': 'topic_curiosity',
      'short_answer': 'Sooraj ki dhoop me 7 rang hote hain!',
      'explanation': 'Aasman isliye neela hai kyunki sooraj ki dhoop me 7 rang hote hain, aur neela rang hawa me sabse tez bikhar jata hai jaise neela paint! Shaam ko dhalte waqt laal rang dikhta hai.',
      'fun_fact': '💡 Fun Fact: Indradhanush (Rainbow) ke 7 rango me se neela rang hawa me sabse zyada failta hai!',
      'point1': '🌈 Dhoop me 7 rang chhupe hote hain',
      'point2': '🌬️ Hawa ke kan neele rang ko bikhra dete hain',
      'image_url': 'https://images.unsplash.com/photo-1534088568595-a066f410bcda?w=600',
      'gradient': [const Color(0xff06b6d4), const Color(0xff3b82f6)],
    },
    {
      'id': 'sun_night',
      'emoji': '☀️',
      'title': 'Raat ko sooraj kahan chala jata hai?',
      'topicKey': 'topic_curiosity',
      'short_answer': 'Hamari Dharti lattu ki tarah gol ghoomti hai!',
      'explanation': 'Sooraj chacha kahin nahi jaate! Hamari pyari Dharti gol-gol lattu jaise ghoomti hai. Jab hamara hissa peechhe mudta hai, toh raat ho jati hai aur Chandamama duty par aa jaate hain!',
      'fun_fact': '💡 Fun Fact: Jab yahan raat hoti hai, tab America me bache school ja rahe hote hain!',
      'point1': '🌍 Dharti 24 ghante me ek round ghoomti hai',
      'point2': '🌙 Sooraj hamesha chamakta rehta hai',
      'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/f/f6/Full_cycle_of_a_Sunset_on_the_high_plains_of_the_Mojave_Desert.jpg/960px-Full_cycle_of_a_Sunset_on_the_high_plains_of_the_Mojave_Desert.jpg',
      'gradient': [const Color(0xfff59e0b), const Color(0xfff97316)],
    },
    {
      'id': 'fish_water',
      'emoji': '🐟',
      'title': 'Machhli paani ke bahar kyun nahi jee sakti?',
      'topicKey': 'topic_curiosity',
      'short_answer': 'Machhli ke paas Gills (jadoo ki chhalni) hoti hai!',
      'explanation': 'Machhli ke paas hamari tarah naak nahi hoti! Unke paas Gills hote hain jo sirf paani me ghuli oxygen chhaan sakte hain. Jaise hum paani ke andar saans nahi le sakte, waise machhli bahar nahi jee sakti!',
      'fun_fact': '💡 Fun Fact: Dolphin machhli nahi hai, wo saans lene ke liye paani se upar chhalang lagati hai!',
      'point1': '🌊 Machhli gills se paani me saans leti hai',
      'point2': '👑 Isliye kehte hain: Machhli jal ki rani hai!',
      'image_url': 'https://images.unsplash.com/photo-1524704654690-b56c05c78a00?w=600',
      'gradient': [const Color(0xff0ea5e9), const Color(0xff2563eb)],
    },
    {
      'id': 'stars_twinkle',
      'emoji': '⭐',
      'title': 'Taare raat ko timtimate kyun hain?',
      'topicKey': 'topic_curiosity',
      'short_answer': 'Taaron ki roshni hawa ki lehron se aati hai!',
      'explanation': 'Taare aapse bohot bohot door hain! Unki roshni hawa ki alag-alag thandi aur garam lehron se guzar kar aati hai, isliye lagta hai jaise wo aapse aankh-micholi khel rahe hon!',
      'fun_fact': '💡 Fun Fact: Hamara Sooraj bhi ek taara hai, par wo paas hai isliye sabse bada dikhta hai!',
      'point1': '✨ Taare aslee me hamesha chamak rahe hote hain',
      'point2': '🌌 Hawa ki leharein roshni ko jhilmil karti hain',
      'image_url': 'https://images.unsplash.com/photo-1506703719100-a0f3a48c0f86?w=600',
      'gradient': [const Color(0xff8b5cf6), const Color(0xffc084fc)],
    },
    {
      'id': 'rainbow_colors',
      'emoji': '🌈',
      'title': 'Indradhanush (Rainbow) kaise banta hai?',
      'topicKey': 'topic_curiosity',
      'short_answer': 'Baarish ki boondein dhoop ko 7 rangon me baant deti hain!',
      'explanation': 'Jab baarish ke baad dhoop nikalti hai, toh hawa me tairti nanhi boondein chhotu prism ban jati hain! Wo sooraj ki chamak ko 7 sundar rango me faila deti hain: VIBGYOR!',
      'fun_fact': '💡 Fun Fact: Rainbow gol hota hai, par zameen se humein aadha arc dikhta hai!',
      'point1': '🎨 7 rang: Violet, Indigo, Blue, Green, Yellow, Orange, Red',
      'point2': '🌦️ Hamesha sooraj ki ulti disha me banta hai',
      'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5c/Double-alaskan-rainbow.jpg/960px-Double-alaskan-rainbow.jpg',
      'gradient': [const Color(0xffec4899), const Color(0xfff43f5e)],
    },
    {
      'id': 'leaves_green',
      'emoji': '🍃',
      'title': 'Ped ke patte hare kyun hote hain?',
      'topicKey': 'topic_curiosity',
      'short_answer': 'Patto me Chlorophyll naam ka green magic chef hota hai!',
      'explanation': 'Patto ke andar Chlorophyll hota hai jo dhoop, paani aur hawa milakar paudhe ke liye tasty chocolate-shake jaisa khana banata hai! Isi se patte hamesha hare dikhte hain.',
      'fun_fact': '💡 Fun Fact: Patjhad (Autumn) me jab dhoop kam hoti hai, patte peele aur laal ho jate hain!',
      'point1': '🌱 Ped paudhe humein taaza oxygen dete hain',
      'point2': '☀️ Photosynthesis se apna khana khud banate hain',
      'image_url': 'https://images.unsplash.com/photo-1518531933037-91b2f5f229cc?w=600',
      'gradient': [const Color(0xff10b981), const Color(0xff14b8a6)],
    },
    {
      'id': 'sleep_dreams',
      'emoji': '😴',
      'title': 'Hume neend aur sapne kyun aate hain?',
      'topicKey': 'topic_curiosity',
      'short_answer': 'Shareer aur dimaag ki battery recharge karne ke liye!',
      'explanation': 'Din bhar daudne aur khelne ke baad shareer ki battery down ho jati hai! Neend me dimaag recharge hota hai aur hamare liye mast cartoon sapne chalata hai!',
      'fun_fact': '💡 Fun Fact: Sone se bachon ki height badhti hai kyunki neend me Growth Hormone bante hain!',
      'point1': '🔋 8-10 ghante ki neend zaroori hai',
      'point2': '🧠 Sapne dimaag ka private cartoon show hain',
      'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e1/FullMoon2010.jpg/960px-FullMoon2010.jpg',
      'gradient': [const Color(0xff6366f1), const Color(0xff4f46e5)],
    },
    {
      'id': 'ants_line',
      'emoji': '🐜',
      'title': 'Cheentiyan hamesha ek line me kyun chalti hain?',
      'topicKey': 'topic_curiosity',
      'short_answer': 'Ek doosre ke liye meethi khushbu chhodti hain!',
      'explanation': 'Cheentiyan aage chalte huye raste par Pheromones naam ki special khushbu chhodti hain! Peechhe wali cheenti use soonghkar line banakar follow karti hai taaki koi rasta na bhatke!',
      'fun_fact': '💡 Fun Fact: Cheentiyan apne wazan se 50 guna zyada bhaar utha sakti hain!',
      'point1': '👃 Cheentiyan apne antenna se soonghti hain',
      'point2': '🤝 Ek doosre ki madad karke team me kaam karti hain',
      'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/d/db/Red_Ant_-_March_2025.jpg/960px-Red_Ant_-_March_2025.jpg',
      'gradient': [const Color(0xfff97316), const Color(0xffea580c)],
    },
    {
      'id': 'airplane_fly',
      'emoji': '✈️',
      'title': 'Hawai jahaj itna bhaari hokar bhi kaise udta hai?',
      'topicKey': 'topic_curiosity',
      'short_answer': 'Jahaj ke special wings hawa me lift banate hain!',
      'explanation': 'Hawai jahaj ke pankh chidiya ke pankho ki tarah curved hote hain! Jab engines jahaj ko aage daudate hain, toh pankh hawa ko neeche dabate hain aur jahaj aasmaan me ud jata hai!',
      'fun_fact': '💡 Fun Fact: Hawai jahaj aasmaan me 35,000 feet ki unchai par udte hain!',
      'point1': '🛫 Speed aur hawa milkar lift banate hain',
      'point2': '🦅 Chidiya ki tarah stream-lined body hoti hai',
      'image_url': 'https://images.unsplash.com/photo-1436491865332-7a61a109cc05?w=600',
      'gradient': [const Color(0xff0284c7), const Color(0xff0369a1)],
    },
    {
      'id': 'elephant_ears',
      'emoji': '🐘',
      'title': 'Haathi apne bade-bade kaan kyun hilata hai?',
      'topicKey': 'topic_curiosity',
      'short_answer': 'Kaan hila kar shareer ko AC ki tarah thanda rakhta hai!',
      'explanation': 'Haathi ke kaanon me bohot saari khoon ki baareek nasein hoti hain. Jab haathi kaan hilata hai, toh hawa lagne se khoon thanda ho jata hai aur poori body cool rehti hai!',
      'fun_fact': '💡 Fun Fact: Haathi ke kaan ka size lagbhag 2 meter lamba ho sakta hai!',
      'point1': '🌬️ Kaan haathi ke private pankhe (fan) hote hain',
      'point2': '🐘 Jungle ki garmi se bachne ka natural tarika',
      'image_url': 'https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=600',
      'gradient': [const Color(0xff64748b), const Color(0xff475569)],
    },
    {
      'id': 'dinosaurs_extinct',
      'emoji': '🦕',
      'title': 'Dinosaur kahan chale gaye?',
      'topicKey': 'topic_curiosity',
      'short_answer': 'Karodon saal pehle ek bada sa meteorite Dharti se takraya tha!',
      'explanation': 'Lagbhag 6.5 crore saal pehle space se ek vishal ulkapind (meteorite) Dharti par gira. Har taraf dhool cha gayi, dhoop band ho gayi aur dinosaurs dheere-dheere khatam ho gaye.',
      'fun_fact': '💡 Fun Fact: Aaj ki chidiya dinosaurs ke hi vanhaj (relatives) maani jaati hain!',
      'point1': '☄️ Ulkapind takrane se jungle aur mausam badla',
      'point2': '🦴 Unke kankal (fossils) aaj bhi zameen se milte hain',
      'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/9/94/Tyrannosaurus_Rex_Holotype.jpg/960px-Tyrannosaurus_Rex_Holotype.jpg',
      'gradient': [const Color(0xff059669), const Color(0xff047857)],
    },
    {
      'id': 'teeth_brush',
      'emoji': '🪥',
      'title': 'Daant subah-shaam saaf karna kyun zaroori hai?',
      'topicKey': 'topic_curiosity',
      'short_answer': 'Khane ke germs aur cavity ke keedon ko bhagane ke liye!',
      'explanation': 'Jab hum khana khate hain toh meetha aur khana daanton par chipak jata hai. Keede (bacteria) acid banakar daant kharab karte hain. Brush karne se daant moti jaise chamakte hain!',
      'fun_fact': '💡 Fun Fact: Din me do baar 2 minute tak brush karna chahiye!',
      'point1': '🦷 Daant mazboot aur chamkile bante hain',
      'point2': '🦠 Cavity ke keede dushmani chhod kar bhaag jate hain',
      'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c3/Toothbrush_20050716_004.jpg/960px-Toothbrush_20050716_004.jpg',
      'gradient': [const Color(0xff14b8a6), const Color(0xff0d9488)],
    },
    {
      'id': 'play_ttt_prompt',
      'emoji': '🎮',
      'title': 'Chalo Zero-Kaata (Tic-Tac-Toe) khelte hain!',
      'topicKey': 'tic_tac_toe',
      'short_answer': 'Mera move O aur aapka move X!',
      'explanation': 'Chalo Zero-Kaata khelte hain! Aap ho X aur main hoon O. Dekhein kaun 3 marks seedhi line me lagata hai!',
      'fun_fact': '💡 Fun Fact: Zero-Kaata dimaag ko tez aur focused banata hai!',
      'point1': '❌ Aap X se chaal chaloge',
      'point2': '⭕ Puruva O se chaal chalegi',
      'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/32/Tic_tac_toe.svg/960px-Tic_tac_toe.svg.png',
      'gradient': [const Color(0xffec4899), const Color(0xffdb2777)],
    },
    {
      'id': 'sher_chuha_story',
      'emoji': '🦁',
      'title': 'Sher aur Chuhe ki pyari kahani sunao!',
      'topicKey': 'topic_story',
      'short_answer': 'Daya kabhi vyarth nahi jaati!',
      'explanation': 'Ek jungle me shaktishali sher aur chhota chuha the! Jab shikari ne sher ko jaal me phansaya, toh chuhe ne apne daanton se jaal kaat kar sher ki jaan bachayi!',
      'fun_fact': '💡 Moral: Koi bhi chhota ya bada nahi hota, sabki madad karni chahiye!',
      'point1': '🐭 Chhote dost bhi badi madad kar sakte hain',
      'point2': '👑 Sher aur chuhe ki dosti amar ho gayi',
      'image_url': 'https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600',
      'gradient': [const Color(0xff8b5cf6), const Color(0xff7c3aed)],
    },
    {
      'id': 'animal_memory_game',
      'emoji': '🃏',
      'title': 'Animal memory cards game khelte hain!',
      'topicKey': 'memory_match',
      'short_answer': 'Animal pairs dhoondho aur stars jeeto!',
      'explanation': 'Chalo memory match game khelte hain! Screen par animal cards hain, do ek jaise animals milao aur 10 stars jeeto!',
      'fun_fact': '💡 Fun Fact: Memory game khelne se yaaddasht 2x tez hoti hai!',
      'point1': '🃏 Cards ko yaad rakhna hai',
      'point2': '⭐ Har match par 10 stars milte hain',
      'image_url': 'https://images.unsplash.com/photo-1561731216-c3a4d99437d5?w=600',
      'gradient': [const Color(0xfff59e0b), const Color(0xffd97706)],
    },
    {
      'id': 'riddle_fun',
      'emoji': '🧩',
      'title': 'Ek mast paheli poochiye!',
      'topicKey': 'topic_curiosity',
      'short_answer': 'Dimaag ki ghanti bajao!',
      'explanation': 'Ek pyari paheli: Katori pe katora, beta baap se bhi gora! Batao kya? Nariyal (Coconut)! Aur ek aur: Laal gajar khane wala, lambe kaan wala kaun? Khargosh (Rabbit)!',
      'fun_fact': '💡 Fun Fact: Paheliyan bujhne se problem-solving power badhti hai!',
      'point1': '🧠 Sochne par majboor karne wali paheliyan',
      'point2': '🥥 Sahi jawab: Nariyal',
      'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/3/32/Cocos_nucifera_-_K%C3%B6hler%E2%80%93s_Medizinal-Pflanzen-187.jpg/960px-Cocos_nucifera_-_K%C3%B6hler%E2%80%93s_Medizinal-Pflanzen-187.jpg',
      'gradient': [const Color(0xff10b981), const Color(0xff059669)],
    },
  ];

  // ==========================================
  // STATE 3: Full Kid-Friendly Menu Workspace
  // ==========================================
  Widget _buildMenuWorkspace() {
    return Container(
      key: const ValueKey('menu_view'),
      color: const Color(0xff0e0b20),
      child: Column(
        children: [
          // Menu Top Tab Switcher (leaves room on right for Back pill)
          Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 62, 8),
            decoration: BoxDecoration(
              color: const Color(0xff15112f),
              border: Border(bottom: BorderSide(color: Colors.white.withOpacity(0.08))),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildMenuTabButton(0, '🎮 Activities', const Color(0xffec4899)),
                  _buildMenuTabButton(1, '📞 Buddy Call', const Color(0xff3b82f6)),
                  _buildMenuTabButton(2, '👥 Friends', const Color(0xff10b981)),
                  _buildMenuTabButton(3, '📊 Reports', const Color(0xfff59e0b)),
                  _buildMenuTabButton(4, '👤 Profile', const Color(0xff8b5cf6)),
                ],
              ),
            ),
          ),

          // Menu Body Content based on selected tab
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: _buildMenuTabContent(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuTabButton(int index, String label, Color accentColor) {
    final isSelected = _selectedMenuTab == index;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        if (index == 4) {
          _promptParentMathUnlock(context);
        } else {
          setState(() => _selectedMenuTab = index);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        margin: const EdgeInsets.only(right: 8),
        decoration: BoxDecoration(
          color: isSelected ? accentColor.withOpacity(0.22) : Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? accentColor : Colors.white.withOpacity(0.1),
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.white60,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildMenuTabContent() {
    switch (_selectedMenuTab) {
      case 0:
        return _buildActivitiesTab();
      case 1:
        return _buildCallTab();
      case 2:
        return _buildFriendsTab();
      case 3:
        return _buildReportsTab();
      case 4:
        return _buildProfileTab();
      default:
        return _buildActivitiesTab();
    }
  }

  // Tracking last chosen index per category to avoid repetition
  final Map<String, int> _lastUsedCategoryIndex = {};

  void _startRandomActivity(String activityId, String activityTitle) {
    HapticFeedback.mediumImpact();

    // Rich question & learning pools for all 6 categories
    final Map<String, List<Map<String, dynamic>>> activityPools = {
      'topic_abcd': [
        {
          'component': 'english_phonics',
          'title': '🔤 Phonics: A for APPLE',
          'subtitle': 'A for Apple! Listen and repeat after me!',
          'dialogue': 'Repeat after me! A for Apple! A - P - P - L - E, Apple! Can you say Apple?',
          'badge': 'PHONICS & PRONUNCIATION',
          'english_phonics': {
            'word': 'APPLE',
            'phonetic': 'æp.əl',
            'letters': ['A', 'P', 'P', 'L', 'E'],
            'vowel_group': 'Letter A • /æ/',
            'meaning': 'Apple (सेब)',
            'sentence': 'An apple a day keeps the doctor away!',
            'image_url': 'https://images.unsplash.com/photo-1560806887-1e4cd0b6cbd6?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🔤 Phonics: B for BALL',
          'subtitle': 'B for Ball! Ba-ba-ball! Repeat after me!',
          'dialogue': 'Repeat after me! B for Ball! B - A - L - L, Ball! Ba, ba, Ball!',
          'badge': 'PHONICS & PRONUNCIATION',
          'english_phonics': {
            'word': 'BALL',
            'phonetic': 'bɔːl',
            'letters': ['B', 'A', 'L', 'L'],
            'vowel_group': 'Letter B • /b/',
            'meaning': 'Ball (गेंद)',
            'sentence': 'Bounce the colorful red ball high in the air!',
            'image_url': 'https://images.unsplash.com/photo-1575361204480-aadea25e6e68?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🔤 Phonics: C for CAT',
          'subtitle': 'C for Cat! Ka-ka-cat! Say Meow!',
          'dialogue': 'Repeat after me! C for Cat! C - A - T, Cat! Meow, meow, Cat!',
          'badge': 'PHONICS & PRONUNCIATION',
          'english_phonics': {
            'word': 'CAT',
            'phonetic': 'kæt',
            'letters': ['C', 'A', 'T'],
            'vowel_group': 'Letter C • /k/',
            'meaning': 'Cat (बिल्ली)',
            'sentence': 'The cute cat drinks warm milk and purrs softly.',
            'image_url': 'https://images.unsplash.com/photo-1514888286974-6c03e2ca1dba?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🔤 Phonics: D for DOG',
          'subtitle': 'D for Dog! Da-da-dog! Say Woof!',
          'dialogue': 'Repeat after me! D for Dog! D - O - G, Dog! Woof woof, Dog!',
          'badge': 'PHONICS & PRONUNCIATION',
          'english_phonics': {
            'word': 'DOG',
            'phonetic': 'dɒɡ',
            'letters': ['D', 'O', 'G'],
            'vowel_group': 'Letter D • /d/',
            'meaning': 'Dog (कुत्ता)',
            'sentence': 'The playful puppy wags its tail happily!',
            'image_url': 'https://images.unsplash.com/photo-1543466835-00a7907e9de1?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🔤 Phonics: E for ELEPHANT',
          'subtitle': 'E for Elephant! Say Elephant!',
          'dialogue': 'Repeat after me! E for Elephant! E - L - E - P - H - A - N - T, Elephant!',
          'badge': 'PHONICS & PRONUNCIATION',
          'english_phonics': {
            'word': 'ELEPHANT',
            'phonetic': 'ɛl.ɪ.fənt',
            'letters': ['E', 'L', 'E', 'P', 'H', 'A', 'N', 'T'],
            'vowel_group': 'Letter E • /ɛ/',
            'meaning': 'Elephant (हाथी)',
            'sentence': 'The big elephant sprays cool water with its long trunk.',
            'image_url': 'https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🔤 Phonics: M for MANGO',
          'subtitle': 'M for Mango! Ma-ma-mango! King of fruits!',
          'dialogue': 'Repeat after me! M for Mango! M - A - N - G - O, Mango! Yummy sweet mango!',
          'badge': 'PHONICS & PRONUNCIATION',
          'english_phonics': {
            'word': 'MANGO',
            'phonetic': 'mæŋ.ɡoʊ',
            'letters': ['M', 'A', 'N', 'G', 'O'],
            'vowel_group': 'Letter M • /m/',
            'meaning': 'Mango (आम)',
            'sentence': 'Sweet and juicy mango is the delicious king of fruits!',
            'image_url': 'https://images.unsplash.com/photo-1553279768-865429fa0078?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🔤 Phonics: S for SUN',
          'subtitle': 'S for Sun! Sa-sa-sun! Shining bright!',
          'dialogue': 'Repeat after me! S for Sun! S - U - N, Sun! Bright shining Sun!',
          'badge': 'PHONICS & PRONUNCIATION',
          'english_phonics': {
            'word': 'SUN',
            'phonetic': 'sʌn',
            'letters': ['S', 'U', 'N'],
            'vowel_group': 'Letter S • /s/',
            'meaning': 'Sun (सूरज)',
            'sentence': 'The bright morning sun gives warmth and energy to Earth.',
            'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/8/83/The_Sun_in_white_light.jpg/960px-The_Sun_in_white_light.jpg',
          },
        },
      ],
      'topic_hindi': [
        {
          'component': 'hindi_reading',
          'title': '📖 हिंदी उच्चारण: कमल (Ka-Ma-La)',
          'subtitle': 'क से कमल! मेरे साथ बोलो: क + म + ल = कमल',
          'dialogue': 'मेरे साथ बोलो: क... म... ल... कमल! क से कमल हमारा राष्ट्रीय फूल है!',
          'badge': 'HINDI VARNAMALA & PRONUNCIATION',
          'hindi_reading': {
            'word': 'कमल',
            'letters': ['क', 'म', 'ल'],
            'meaning': 'Lotus (कमल का फूल)',
            'level': 'वर्णमाला उच्चारण • Level 1',
            'sentence': 'कमल कीचड़ में खिलकर भी सबसे सुंदर और पवित्र दिखता है।',
            'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/e/ed/Sacred_lotus_Nelumbo_nucifera.jpg/960px-Sacred_lotus_Nelumbo_nucifera.jpg',
          },
        },
        {
          'component': 'hindi_reading',
          'title': '📖 हिंदी उच्चारण: कबूतर (Ka-Boo-Ta-Ra)',
          'subtitle': 'क से कबूतर! मेरे साथ बोलो: क + बू + त + र = कबूतर',
          'dialogue': 'मेरे साथ बोलो: क... बू... त... र... कबूतर! गुटर-गूँ करता कबूतर!',
          'badge': 'HINDI VARNAMALA & PRONUNCIATION',
          'hindi_reading': {
            'word': 'कबूतर',
            'letters': ['क', 'बू', 'त', 'र'],
            'meaning': 'Pigeon (कबूतर पक्षी)',
            'level': 'वर्णमाला उच्चारण • Level 1',
            'sentence': 'नीले आसमान में कबूतर गुटर-गूँ करके दाना चुगता है।',
            'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/1/10/Columba_livia_%28Rock_Dove%2C_wild%29%2C_Duncansby_Head%2C_Caithness%2C_Scotland_1.jpg/960px-Columba_livia_%28Rock_Dove%2C_wild%29%2C_Duncansby_Head%2C_Caithness%2C_Scotland_1.jpg',
          },
        },
        {
          'component': 'hindi_reading',
          'title': '📖 हिंदी उच्चारण: खरगोश (Khar-Gosh)',
          'subtitle': 'ख से खरगोश! मेरे साथ बोलो: ख + र + गो + श = खरगोश',
          'dialogue': 'मेरे साथ बोलो: ख... र... गो... श... खरगोश! प्यारा नन्हा खरगोश!',
          'badge': 'HINDI VARNAMALA & PRONUNCIATION',
          'hindi_reading': {
            'word': 'खरगोश',
            'letters': ['ख', 'र', 'गो', 'श'],
            'meaning': 'Rabbit (प्यारा खरगोश)',
            'level': 'वर्णमाला उच्चारण • Level 1',
            'sentence': 'सफेद खरगोश हरी घास और लाल मीठी गाजर कुतर-कुतर कर खाता है।',
            'image_url': 'https://images.unsplash.com/photo-1585110396000-c9ffd4e4b308?w=600',
          },
        },
        {
          'component': 'hindi_reading',
          'title': '📖 हिंदी उच्चारण: गमला (Gam-La)',
          'subtitle': 'ग से गमला! मेरे साथ बोलो: ग + म + ला = गमला',
          'dialogue': 'मेरे साथ बोलो: ग... म... ला... गमला! गमले में सुंदर पौधे लगाओ!',
          'badge': 'HINDI VARNAMALA & PRONUNCIATION',
          'hindi_reading': {
            'word': 'गमला',
            'letters': ['ग', 'म', 'ला'],
            'meaning': 'Flower Pot (फूलों का गमला)',
            'level': 'वर्णमाला उच्चारण • Level 1',
            'sentence': 'गमले में लगे पौधों को रोज पानी देने से सुंदर फूल खिलते हैं।',
            'image_url': 'https://images.unsplash.com/photo-1485955900006-10f4d324d411?w=600',
          },
        },
        {
          'component': 'hindi_reading',
          'title': '📖 हिंदी उच्चारण: घर (Ghar)',
          'subtitle': 'घ से घर! मेरे साथ बोलो: घ + र = घर',
          'dialogue': 'मेरे साथ बोलो: घ... र... घर! हमारा प्यारा और सुंदर घर!',
          'badge': 'HINDI VARNAMALA & PRONUNCIATION',
          'hindi_reading': {
            'word': 'घर',
            'letters': ['घ', 'र'],
            'meaning': 'Home (प्यारा घर)',
            'level': 'वर्णमाला उच्चारण • Level 1',
            'sentence': 'हमारा घर प्यार और खुशियों से भरा एक प्यारा आशियाना है।',
            'image_url': 'https://images.unsplash.com/photo-1518780664697-55e3ad937233?w=600',
          },
        },
        {
          'component': 'hindi_reading',
          'title': '📖 हिंदी उच्चारण: मछली (Machh-Li)',
          'subtitle': 'म से मछली! मेरे साथ बोलो: म + छ + ली = मछली',
          'dialogue': 'मेरे साथ बोलो: म... छ... ली... मछली! मछली जल की रानी है!',
          'badge': 'HINDI VARNAMALA & PRONUNCIATION',
          'hindi_reading': {
            'word': 'मछली',
            'letters': ['म', 'छ', 'ली'],
            'meaning': 'Fish (जल की रानी मछली)',
            'level': 'वर्णमाला उच्चारण • Level 1',
            'sentence': 'मछली जल की रानी है, जीवन उसका पानी है!',
            'image_url': 'https://images.unsplash.com/photo-1522069169874-c58ec4b76be5?w=600',
          },
        },
        {
          'component': 'hindi_reading',
          'title': '📖 हिंदी उच्चारण: तितली (Tit-Li)',
          'subtitle': 'त से तितली! मेरे साथ बोलो: ति + त + ली = तितली',
          'dialogue': 'मेरे साथ बोलो: ति... त... ली... तितली! रंग-बिरंगी प्यारी तितली!',
          'badge': 'HINDI VARNAMALA & PRONUNCIATION',
          'hindi_reading': {
            'word': 'तितली',
            'letters': ['ति', 'त', 'ली'],
            'meaning': 'Butterfly (रंग-बिरंगी तितली)',
            'level': 'वर्णमाला उच्चारण • Level 1',
            'sentence': 'तितली फूलों पर मंडराती है और अपने पंखों से सबको खुश करती है।',
            'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/73/Monarch_Butterfly_Danaus_plexippus_Male_2664px.jpg/960px-Monarch_Butterfly_Danaus_plexippus_Male_2664px.jpg',
          },
        },
        {
          'component': 'hindi_reading',
          'title': '📖 हिंदी उच्चारण: आम (Aam)',
          'subtitle': 'आ से आम! मेरे साथ बोलो: आ + म = आम',
          'dialogue': 'मेरे साथ बोलो: आ... म... आम! फलों का राजा मीठा-मीठा आम!',
          'badge': 'HINDI VARNAMALA & PRONUNCIATION',
          'hindi_reading': {
            'word': 'आम',
            'letters': ['आ', 'म'],
            'meaning': 'Mango (फलों का राजा आम)',
            'level': 'वर्णमाला उच्चारण • Level 1',
            'sentence': 'पीला और रसीला आम गर्मियों में सबका मनपसंद फल होता है।',
            'image_url': 'https://images.unsplash.com/photo-1553279768-865429fa0078?w=600',
          },
        },
      ],
      'topic_maths': [
        {
          'category': '🔢 Maths Magic',
          'question': '⭐ Count the shiny stars: ⭐ ⭐ ⭐',
          'options': ['3 Stars ⭐', '2 Stars ⭐', '4 Stars ⭐', '5 Stars ⭐'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'One, two, three! There are exactly 3 bright stars!',
          'explanation': 'Great counting! Exactly three bright stars! ⭐',
        },
        {
          'category': '🔢 Maths Magic',
          'question': '🍎 If you have 2 apples and Puruva gives you 2 more: 2 + 2 = ?',
          'options': ['4 Apples 🍎', '3 Apples 🍎', '5 Apples 🍎', '6 Apples 🍎'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'Two plus two equals four! You have four delicious apples!',
          'explanation': '2 + 2 = 4! Bilkul sahi jawab! 🍎',
        },
        {
          'category': '🔢 Maths Magic',
          'question': '🎈 Count the colorful balloons: 🎈 🎈 🎈 🎈 🎈',
          'options': ['5 Balloons 🎈', '4 Balloons 🎈', '6 Balloons 🎈', '3 Balloons 🎈'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': '1, 2, 3, 4, 5! Five floating party balloons!',
          'explanation': 'Five colorful balloons! High-five! 🖐️',
        },
        {
          'category': '🔢 Maths Magic',
          'question': '🔢 Which magical number comes after 7?',
          'options': ['8 🎱', '6 🎲', '9 🎯', '5 🖐️'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'Seven, then eight! Eight comes right after seven!',
          'explanation': 'Number 8 comes after 7! 🎱',
        },
        {
          'category': '🔢 Maths Magic',
          'question': '🍪 You had 5 cookies and ate 1: 5 - 1 = ?',
          'options': ['4 Cookies 🍪', '3 Cookies 🍪', '2 Cookies 🍪', '5 Cookies 🍪'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'Five minus one is four! Four yummy cookies left!',
          'explanation': '5 minus 1 equals 4 cookies! 🍪',
        },
        {
          'category': '🔢 Maths Magic',
          'question': '🔺 How many corners does a Triangle have?',
          'options': ['3 Corners 🔺', '4 Corners ⬛', '5 Corners ⬟', '0 Corners ⚪'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'A triangle has three sharp corners! One, two, three!',
          'explanation': 'A triangle always has 3 corners and 3 sides! 🔺',
        },
      ],
      'topic_story': [
        {
          'component': 'story',
          'title': '🦅 The Thirsty Crow (प्यासा कौवा)',
          'badge': 'PANCHATANTRA MORAL STORY',
          'dialogue': 'चलो आज प्यासे कौवे की प्रसिद्ध कहानी सुनते हैं!',
          'story': {
            'title': '🦅 The Thirsty Crow (प्यासा कौवा)',
            'text': 'एक बार की बात है, एक कौवा बहुत प्यासा था। वह जंगल और शहर में पानी ढूंढ रहा था। तभी उसे एक बगीचे में एक मटका दिखाई दिया। मटके में थोड़ा सा पानी था, लेकिन उसकी चोंच नीचे तक नहीं पहुँच सकी। कौवे ने पास पड़े छोटे-छोटे कंकड़ देखे और एक-एक करके मटके में डालने लगा। धीरे-धीरे पानी ऊपर आ गया। कौवे ने खुशी-खुशी पानी पिया और अपनी प्यास बुझाई!',
            'moral': 'जहाँ चाह, वहाँ राह! बुद्धि और लगन से हर मुश्किल आसान हो जाती है।',
            'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c9/Corvus_splendens.jpg/960px-Corvus_splendens.jpg',
          },
        },
        {
          'component': 'story',
          'title': '🦁 The Lion & The Mouse (शेर और नन्हा चूहा)',
          'badge': 'AESOP FABLE MORAL STORY',
          'dialogue': 'चलो सुनते हैं दयालु शेर और नन्हे चूहे की सुंदर कहानी!',
          'story': {
            'title': '🦁 The Lion & The Mouse (शेर और नन्हा चूहा)',
            'text': 'जंगल में एक शेर सो रहा था। एक नटखट चूहा उसकी पीठ पर खेलने लगा। शेर गुस्से में जाग गया और चूहे को पकड़ लिया। चूहे ने विनती की, "मुझे छोड़ दो महाराज, कभी मैं भी आपके काम आऊंगा!" शेर हँसकर बोला, "तू इतना छोटा, मेरी क्या मदद करेगा!" पर उसने चूहे को छोड़ दिया। कुछ दिन बाद शेर शिकारी के मजबूत जाल में फँस गया। वह दहाड़ने लगा। चूहे ने आवाज़ सुनी और दौड़कर आया। उसने अपने तेज दाँतों से सारा जाल काट दिया और शेर को आज़ाद करा दिया!',
            'moral': 'दया कभी व्यर्थ नहीं जाती! कोई भी मित्र छोटा या कमज़ोर नहीं होता।',
            'image_url': 'https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600',
          },
        },
        {
          'component': 'story',
          'title': '🐢 The Tortoise & The Hare (कछुआ और खरगोश)',
          'badge': 'CLASSIC MORAL STORY',
          'dialogue': 'चलो कछुए और तेज़ खरगोश की दौड़ की कहानी सुनते हैं!',
          'story': {
            'title': '🐢 The Tortoise & The Hare (कछुआ और खरगोश)',
            'text': 'एक खरगोश को अपनी तेज़ चाल पर बहुत घमंड था। उसने कछुए का मज़ाक उड़ाया और दौड़ लगाने की चुनौती दी। दौड़ शुरू हुई, खरगोश तेज़ी से आगे निकल गया। उसने सोचा, "कछुआ तो बहुत पीछे है, क्यों न थोड़ी देर पेड़ की छाँव में सो लूँ!" खरगोश को गहरी नींद आ गई। कछुआ बिना रुके धीरे-धीरे लगातार चलता रहा और मंज़िल तक पहुँच गया। जब खरगोश जागा, उसने देखा कछुआ रेस जीत चुका था!',
            'moral': 'धीमी चाल और निरंतर प्रयास से हमेशा जीत हासिल होती है! कभी घमंड न करो।',
            'image_url': 'https://images.unsplash.com/photo-1437622368342-7a3d73a34c8f?w=600',
          },
        },
        {
          'component': 'story',
          'title': '🪓 The Honest Woodcutter (ईमानदार लकड़हारा)',
          'badge': 'HONESTY MORAL STORY',
          'dialogue': 'चलो ईमानदार लकड़हारे और नदी की परी की प्रेरणादायक कहानी सुनते हैं!',
          'story': {
            'title': '🪓 The Honest Woodcutter (ईमानदार लकड़हारा)',
            'text': 'एक गरीब लकड़हारा नदी के किनारे लकड़ी काट रहा था। अचानक उसकी लोहे की कुल्हाड़ी नदी में गिर गई। वह रोने लगा। तभी नदी से एक जलपरी प्रकट हुई। उसने सोने की कुल्हाड़ी निकाली और पूछा, "क्या यह तुम्हारी है?" लकड़हारे ने कहा, "नहीं, यह मेरी नहीं है।" फिर परी ने चाँदी की कुल्हाड़ी निकाली, लकड़हारे ने फिर मना कर दिया। अंत में परी ने उसकी पुरानी लोहे की कुल्हाड़ी निकाली। लकड़हारा खुशी से बोला, "हाँ! यही मेरी कुल्हाड़ी है!" परी उसकी सच्चाई और ईमानदारी से इतनी खुश हुई कि उसने तीनों कुल्हाड़ियाँ उसे उपहार में दे दीं!',
            'moral': 'ईमानदारी सबसे बड़ा गुण है! सच्चाई का फल हमेशा मीठा होता है।',
            'image_url': 'https://images.unsplash.com/photo-1448375240586-882707db888b?w=600',
          },
        },
        {
          'component': 'story',
          'title': '👑 Akbar & Birbal (अकबर और बीरबल: जादुई छड़ी)',
          'badge': 'WIT & WISDOM STORY',
          'dialogue': 'बीरबल की चतुराई की कहानी सुनते हैं - जादुई छड़ी का राज़!',
          'story': {
            'title': '👑 Akbar & Birbal (अकबर और बीरबल: जादुई छड़ी)',
            'text': 'बादशाह अकबर के महल से एक कीमती हार चोरी हो गया। अकबर ने बीरबल को चोर पकड़ने को कहा। बीरबल ने महल के सभी सेवकों को बुलाया और सबको बराबर नाप की एक-एक छड़ी दी। बीरबल ने कहा, "ये जादुई छड़ियाँ हैं! जिसने चोरी की होगी, उसकी छड़ी रात भर में दो इंच लंबी हो जाएगी।" असली चोर डर गया। उसने रात में अपनी छड़ी को दो इंच काट दिया ताकि वह पकड़े न जा सके। अगली सुबह बीरबल ने सबकी छड़ियाँ जाँची। जिस सेवक की छड़ी दो इंच छोटी थी, बीरबल ने तुरंत उसे चोर पहचान लिया!',
            'moral': 'चोर की दाढ़ी में तिनका! समझदारी और बुद्धि से बड़े-बड़े रहस्य सुलझ जाते हैं।',
            'image_url': 'https://images.unsplash.com/photo-1590073242678-70ee3fc28e8e?w=600',
          },
        },
      ],
      'topic_rhymes': [
        {
          'category': '🎶 Sweet Rhymes',
          'question': '🌙 "चंदा मामा दूर के, पुए पकाएं..." अगली पंक्ति क्या है?',
          'options': ['बूर के! आप खाएं थाली में 🍯', 'दूध के! 🥛', 'खीर के! 🥣', 'पानी के! 💧'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'चंदा मामा दूर के, पुए पकाएं बूर के! आप खाएं थाली में, मुन्ने को दें प्याली में!',
          'explanation': 'चंदा मामा दूर के, पुए पकाएं बूर के! 🌙',
        },
        {
          'category': '🎶 Sweet Rhymes',
          'question': '✨ "Twinkle, twinkle, little star, how I wonder..." What comes next?',
          'options': ['What you are! Up above the world so high ✨', 'Where you go! 🏃', 'Who you see! 👀', 'When you sleep! 😴'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'Twinkle twinkle little star, how I wonder what you are! Like a diamond in the sky!',
          'explanation': 'Twinkle, twinkle, little star, how I wonder what you are! ✨',
        },
        {
          'category': '🎶 Sweet Rhymes',
          'question': '🐟 "मछली जल की रानी है, जीवन उसका..." क्या है?',
          'options': ['पानी है! हाथ लगाओ तो डर जाएगी 💧', 'खाना है! 🍞', 'हवा है! 💨', 'गाना है! 🎵'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'मछली जल की रानी है, जीवन उसका पानी है! हाथ लगाओ तो डर जाएगी, बाहर निकालो तो मर जाएगी!',
          'explanation': 'मछली जल की रानी है, जीवन उसका पानी है! 🐟',
        },
        {
          'category': '🎶 Sweet Rhymes',
          'question': '🚌 "The wheels on the bus go..." How do they go?',
          'options': ['Round and round, all through the town! 🔄', 'Up and down! ↕️', 'Fast and slow! ⏩', 'Stop and go! 🛑'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'The wheels on the bus go round and round, round and round, all through the town!',
          'explanation': 'The wheels on the bus go round and round! 🚌',
        },
      ],
      'topic_habits': [
        {
          'category': '⭐ Good Habits',
          'question': '🪥 We should brush our teeth how many times every day?',
          'options': ['Twice a day (Morning & Night) 🪥', 'Only on Sundays 📅', 'Once a month ❌', 'Never ❌'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'Brush twice every day! In the morning and before sleeping at night for sparkling teeth!',
          'explanation': 'Brush morning and night to keep teeth healthy and bright! 🪥',
        },
        {
          'category': '⭐ Good Habits',
          'question': '🧼 What must you always do before eating delicious food?',
          'options': ['Wash hands with soap & water 🧼', 'Jump on the bed 🛏️', 'Watch TV loudly 📺', 'Run outside 🏃'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'Always wash your hands with soap before eating to keep all germs away!',
          'explanation': 'Washing hands with soap keeps germs away! 🧼',
        },
        {
          'category': '⭐ Good Habits',
          'question': '🤝 When someone gives you a gift or helps you, what magic word do you say?',
          'options': ['Thank You! 🙏', 'Go away! ❌', 'Nothing ❌', 'Mine! ❌'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'Say Thank You with a sweet smile! It makes everyone feel so happy!',
          'explanation': 'Thank You and Please are golden magic words! 🙏',
        },
        {
          'category': '⭐ Good Habits',
          'question': '🌙 Going to bed early at night helps you stay...',
          'options': ['Healthy, strong and smart! 💪🧠', 'Tired and sleepy 🥱', 'Angry 😡', 'Late for school 🏃'],
          'correct_index': 0,
          'time_limit_sec': 12,
          'stars': 2,
          'dialogue': 'Early to bed and early to rise makes a kid healthy, strong and wise!',
          'explanation': 'Sleeping early gives you super energy for school and play! 🌟',
        },
      ],
      'topic_painting': [
        {
          'component': 'painting_canvas',
          'title': '🎨 Chalo Draw Karein: Suraj aur Pahad',
          'subtitle': 'Apne manpasand colors se suraj aur pahad draw kijiye!',
          'topic': 'sun_mountains',
          'outline_guide': 'sun',
          'badge': 'DRAWING',
          'dialogue': 'Wah! Chalo drawing canvas par sundar suraj aur pahad draw karte hain!',
        },
        {
          'component': 'painting_canvas',
          'title': '🎨 Paint a Cute House',
          'subtitle': 'Sundar sa chhota ghar banao aur rang bharo!',
          'topic': 'house',
          'outline_guide': 'house',
          'badge': 'DRAWING',
          'dialogue': 'Chalo canvas par ek sundar sa pyara ghar banate hain!',
        },
        {
          'component': 'painting_canvas',
          'title': '🎨 Rang-birangi Butterfly',
          'subtitle': 'Titli ke sundar pankh draw kijiye!',
          'topic': 'butterfly',
          'outline_guide': 'butterfly',
          'badge': 'DRAWING',
          'dialogue': 'Rang-birangi titli ke sundar pankh draw kijiye!',
        },
      ],
      'topic_games': [
        {
          'component': 'memory_match',
          'title': '🎮 Animal Memory Match',
          'badge': 'GAME TIME',
          'dialogue': 'Chalo memory match game khelte hain! Same animals ko pair kijiye!',
          'game_data': {
            'total_pairs': '3',
            'matched_pairs': '0',
            'status': 'playing',
            'cards': [
              {'symbol': '🦁', 'is_flipped': false, 'is_matched': false, 'pair_id': 0},
              {'symbol': '🐘', 'is_flipped': false, 'is_matched': false, 'pair_id': 1},
              {'symbol': '🦁', 'is_flipped': false, 'is_matched': false, 'pair_id': 0},
              {'symbol': '🐵', 'is_flipped': false, 'is_matched': false, 'pair_id': 2},
              {'symbol': '🐘', 'is_flipped': false, 'is_matched': false, 'pair_id': 1},
              {'symbol': '🐵', 'is_flipped': false, 'is_matched': false, 'pair_id': 2},
            ],
          },
        },
        {
          'component': 'tic_tac_toe',
          'title': '🎮 Tic-Tac-Toe vs Puruva AI',
          'badge': 'MINI GAME',
          'dialogue': 'Chalo Tic-Tac-Toe khelte hain! Aap ho X aur main hoon O!',
        },
      ],
      'topic_places': [
        {
          'component': 'places_gallery',
          'title': '🏛️ Taj Mahal, Agra',
          'badge': 'EXPLORER',
          'dialogue': 'Namaste explorer! Chalo Taj Mahal ghoomein! Yeh pure white marble se bana hai!',
          'place': {
            'name': 'Taj Mahal',
            'city': 'Agra',
            'state': 'Uttar Pradesh',
            'category': 'Wonder of the World',
            'rating': '5.0',
            'best_for_kids': 'Made of pure white marble! It sparkles under the full moon.',
            'fun_fact': 'The Taj Mahal changes colors throughout the day: pinkish in morning, white in afternoon, and golden in moonlight!',
            'images': [
              {'url': 'https://images.unsplash.com/photo-1564507592333-c60657eea523?w=600', 'caption': 'Taj Mahal Front View'},
            ],
            'action_chips': [
              {'id': 'fact1', 'label': 'White Marble 🏛️'},
              {'id': 'fact2', 'label': 'Yamuna River 🌊'},
              {'id': 'fact3', 'label': 'Full Moon Wonder ✨'},
            ],
          },
        },
        {
          'component': 'places_gallery',
          'title': '🏛️ Red Fort (Lal Qila), Delhi',
          'badge': 'EXPLORER',
          'dialogue': 'Dekho Dilli ka Lal Qila! Red Fort laal balua patthar se bana hai!',
          'place': {
            'name': 'Red Fort (Lal Qila)',
            'city': 'Delhi',
            'state': 'Delhi NCR',
            'category': 'Historic Palace',
            'rating': '4.8',
            'best_for_kids': 'Huge red sandstone walls and beautiful gardens!',
            'fun_fact': 'Every year on 15th August, India\'s Prime Minister hoists the National Flag here!',
            'images': [
              {'url': 'https://images.unsplash.com/photo-1587474260584-136574528ed5?w=600', 'caption': 'Red Fort Grand View'},
            ],
            'action_chips': [
              {'id': 'fact1', 'label': 'Red Sandstone 🪨'},
              {'id': 'fact2', 'label': 'Independence Day 🇮🇳'},
              {'id': 'fact3', 'label': 'Diwan-i-Khas 👑'},
            ],
          },
        },
        {
          'component': 'places_gallery',
          'title': '🏛️ Qutub Minar, Delhi',
          'badge': 'EXPLORER',
          'dialogue': 'Qutub Minar duniya ka sabse ooncha brick minaret hai! 73 meters tall!',
          'place': {
            'name': 'Qutub Minar',
            'city': 'Delhi',
            'state': 'Delhi NCR',
            'category': 'Tallest Brick Minaret',
            'rating': '4.7',
            'best_for_kids': 'It has 379 spiral steps inside!',
            'fun_fact': 'Near Qutub Minar, there is an iron pillar that hasn\'t rusted for over 1600 years!',
            'images': [
              {'url': 'https://images.unsplash.com/photo-1548013146-72479768bada?w=600', 'caption': 'Qutub Minar Tower'},
            ],
            'action_chips': [
              {'id': 'fact1', 'label': '379 Steps 🧗'},
              {'id': 'fact2', 'label': 'Rust-Free Iron 🛡️'},
              {'id': 'fact3', 'label': '73m Tall 🗼'},
            ],
          },
        },
      ],
      'topic_videos': [
        {
          'component': 'video_player',
          'title': '🎬 The Thirsty Crow Story',
          'badge': 'KIDS THEATRE',
          'dialogue': 'Chalo pyase kauwe ki kahani ka animated video dekhte hain!',
          'video': {
            'title': 'The Thirsty Crow & The Pebbles',
            'duration': '2 min',
            'moral': 'Where there is a will, there is a way! Hard work always succeeds.',
            'poster_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/5/5c/Double-alaskan-rainbow.jpg/960px-Double-alaskan-rainbow.jpg',
          },
        },
        {
          'component': 'video_player',
          'title': '🎬 Chanda Mama Animated Balgeet',
          'badge': 'KIDS THEATRE',
          'dialogue': 'Chanda mama door ke animated rhyme video play ho rahi hai!',
          'video': {
            'title': 'Chanda Mama Door Ke Animated Song',
            'duration': '3 min',
            'moral': 'Sing along and dance with cute little stars!',
            'poster_url': 'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=600',
          },
        },
      ],
      'topic_music': [
        {
          'component': 'musical_instrument',
          'title': '🎹 Rainbow Magic Piano',
          'badge': 'MUSIC STUDIO',
          'dialogue': 'Tap the colorful keys to play sweet melodies! Sa Re Ga Ma Pa Dha Ni Sa!',
          'instrument': {
            'name': 'Rainbow Piano',
            'icon': '🎹',
            'sound_desc': 'Tap any key to play magical piano tunes!',
            'fun_fact': 'Playing musical instruments boosts memory and math skills!',
            'rainbow_keys': [
              {'note': 'Sa (Do)', 'color': 0xffef4444, 'sound': 'note_chime'},
              {'note': 'Re (Re)', 'color': 0xfff97316, 'sound': 'note_chime'},
              {'note': 'Ga (Mi)', 'color': 0xffeab308, 'sound': 'note_chime'},
              {'note': 'Ma (Fa)', 'color': 0xff10b981, 'sound': 'note_chime'},
              {'note': 'Pa (Sol)', 'color': 0xff06b6d4, 'sound': 'note_chime'},
              {'note': 'Dha (La)', 'color': 0xff3b82f6, 'sound': 'note_chime'},
              {'note': 'Ni (Ti)', 'color': 0xff8b5cf6, 'sound': 'note_chime'},
              {'note': 'Sa (Do)', 'color': 0xffec4899, 'sound': 'note_chime'},
            ],
          },
        },
      ],
      'topic_animals': [
        {
          'component': 'english_phonics',
          'title': '🦁 Learn to Pronounce: LION',
          'subtitle': 'Say Lion! Roaaar! King of the jungle!',
          'dialogue': 'Repeat after me! L for Lion! L - I - O - N, Lion! Roaaar! King of the jungle, Lion!',
          'badge': 'ANIMAL SAFARI & PRONUNCIATION',
          'english_phonics': {
            'word': 'LION',
            'phonetic': 'laɪ.ən',
            'letters': ['L', 'I', 'O', 'N'],
            'vowel_group': 'Roaaar! 🦁',
            'meaning': 'Lion (शेर)',
            'sentence': 'The majestic lion roars loudly across the jungle!',
            'image_url': 'https://images.unsplash.com/photo-1546182990-dffeafbe841d?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🐘 Learn to Pronounce: ELEPHANT',
          'subtitle': 'Say Elephant! Pawoo! Gentle giant!',
          'dialogue': 'Repeat after me! E for Elephant! E - L - E - P - H - A - N - T, Elephant! Pawoo!',
          'badge': 'ANIMAL SAFARI & PRONUNCIATION',
          'english_phonics': {
            'word': 'ELEPHANT',
            'phonetic': 'ɛl.ɪ.fənt',
            'letters': ['E', 'L', 'E', 'P', 'H', 'A', 'N', 'T'],
            'vowel_group': 'Pawoo! 🐘',
            'meaning': 'Elephant (हाथी)',
            'sentence': 'The big elephant sprays cool water with its long trunk!',
            'image_url': 'https://images.unsplash.com/photo-1557050543-4d5f4e07ef46?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🐵 Learn to Pronounce: MONKEY',
          'subtitle': 'Say Monkey! Ooh-ooh-aah-aah! Loves bananas!',
          'dialogue': 'Repeat after me! M for Monkey! M - O - N - K - E - Y, Monkey! Ooh ooh aah aah!',
          'badge': 'ANIMAL SAFARI & PRONUNCIATION',
          'english_phonics': {
            'word': 'MONKEY',
            'phonetic': 'mʌŋ.ki',
            'letters': ['M', 'O', 'N', 'K', 'E', 'Y'],
            'vowel_group': 'Ooh-aah! 🐵',
            'meaning': 'Monkey (बंदर)',
            'sentence': 'The playful monkey swings happily from branch to branch!',
            'image_url': 'https://images.unsplash.com/photo-1540573133985-87b6da6d54a9?w=600',
          },
        },
        {
          'component': 'english_phonics',
          'title': '🦚 Learn to Pronounce: PEACOCK',
          'subtitle': 'Say Peacock! Pee-hu pee-hu! National bird of India!',
          'dialogue': 'Repeat after me! P for Peacock! P - E - A - C - O - C - K, Peacock! Pee-hu pee-hu!',
          'badge': 'ANIMAL SAFARI & PRONUNCIATION',
          'english_phonics': {
            'word': 'PEACOCK',
            'phonetic': 'piː.kɒk',
            'letters': ['P', 'E', 'A', 'C', 'O', 'C', 'K'],
            'vowel_group': 'Pee-hu! 🦚',
            'meaning': 'Peacock (मोर)',
            'sentence': 'The beautiful peacock dances gracefully when it rains!',
            'image_url': 'https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7f/Peacock_on_tree_%2852077240794%29.jpg/960px-Peacock_on_tree_%2852077240794%29.jpg',
          },
        },
      ],
    };

    if (activityId == 'ai_mode') {
      setState(() {
        _currentActivityId = 'ai_mode';
        _selectedCategory = 'AI Mode';
        _activeQuizQuestionData = null;
        _activeInteractiveSheetData = null;
        _isMenuOpen = false;
        _liveSubtitle = 'AI Mode active hai! Mujhse kuch bhi poocho!';
        _updateKaraokeWords(_liveSubtitle);
      });
      _speakText('Main AI Mode mein hoon! Chalo baatein karte hain, sawaal poocho ya koi bhi kahani suno!');
      return;
    }

    final pool = activityPools[activityId] ?? activityPools['topic_abcd']!;
    final lastIdx = _lastUsedCategoryIndex[activityId] ?? -1;

    // Pick a non-repeating random index
    int nextIdx;
    if (pool.length <= 1) {
      nextIdx = 0;
    } else {
      do {
        nextIdx = DateTime.now().microsecondsSinceEpoch % pool.length;
      } while (nextIdx == lastIdx);
    }
    _lastUsedCategoryIndex[activityId] = nextIdx;

    final selectedItem = Map<String, dynamic>.from(pool[nextIdx]);
    final dialogue = selectedItem['dialogue'] as String? ?? 'Let us learn together! 🌟';
    final isComponentSheet = selectedItem.containsKey('component');

    setState(() {
      _currentActivityId = activityId;
      _selectedCategory = activityTitle;
      _isMenuOpen = false; // Close menu to show the selected activity immediately!
      if (isComponentSheet) {
        _activeInteractiveSheetData = selectedItem;
        _activeQuizQuestionData = null;
      } else {
        _activeQuizQuestionData = selectedItem;
        _activeInteractiveSheetData = null;
      }
      _liveSubtitle = dialogue;
      _updateKaraokeWords(dialogue);
    });

    // Universally vocalize the question / full story using TTS & LiveKit
    String speechText = dialogue;
    if (isComponentSheet && selectedItem['story'] != null) {
      final s = selectedItem['story'] as Map;
      speechText = '$dialogue ${s['title'] ?? ''}! ${s['text'] ?? ''} Seekh: ${s['moral'] ?? ''}';
    } else if (isComponentSheet && selectedItem['english_phonics'] != null) {
      final ep = selectedItem['english_phonics'] as Map;
      speechText = '$dialogue ${ep['word']}! ${ep['sentence'] ?? ''}';
    } else if (isComponentSheet && selectedItem['hindi_reading'] != null) {
      final hr = selectedItem['hindi_reading'] as Map;
      speechText = '$dialogue ${hr['word']}! ${hr['sentence'] ?? ''}';
    } else if (!isComponentSheet && selectedItem['question'] != null) {
      speechText = '$dialogue ${selectedItem['question']}';
    }
    _speakText(speechText);

    // Send data channel event to LiveKit AI agent
    try {
      final payload = jsonEncode({
        'type': 'topic_request',
        'topic': activityId,
        'title': activityTitle,
        'selected_question': selectedItem['question'] ?? selectedItem['title'] ?? '',
      });
      _room?.localParticipant?.publishData(utf8.encode(payload), reliable: true);
    } catch (_) {}
  }

  // Menu Tab 0: Activities Catalog
  // ── Adventure World Entry ──────────────────────────────────────────────────

  void _openAdventureMap() {
    HapticFeedback.heavyImpact();
    // Reset skill bridge so the new session re-discovers port
    AgentSkillBridge.instance.reset();
    setState(() => _isMenuOpen = false);
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, _) => AdventureMapScreen(
          callId: _currentCallId,
        ),
        transitionsBuilder: (context, animation, _, child) {
          return FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.0).animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              ),
              child: child,
            ),
          );
        },
        transitionDuration: const Duration(milliseconds: 380),
      ),
    );
  }

  void _openMysteryBox() {
    HapticFeedback.mediumImpact();
    setState(() => _isMenuOpen = false);
    MysteryBoxSheet.show(
      context,
      onRewardEarned: (stars) {
        _celebrationController.triggerReward(starsEarned: stars);
      },
    );
  }

  void _openSocialLobby() {
    HapticFeedback.mediumImpact();
    setState(() => _isMenuOpen = false);
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const KidsSocialLobbyScreen()),
    );
  }

  /// Glowing compact banner shown in the main listening view for instant discovery.
  Widget _buildAdventureWorldBanner({bool isCompact = false}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
      onTap: _openAdventureMap,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: isCompact ? 5 : 6.5),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xff1a2f1a), Color(0xff0f2a1a), Color(0xff0d1f2d)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xff22c55e).withOpacity(0.5), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xff22c55e).withOpacity(0.16),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // Animated jungle icon container
            Container(
              width: isCompact ? 30 : 34,
              height: isCompact ? 30 : 34,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xff16a34a), Color(0xff15803d)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xff22c55e).withOpacity(0.45),
                    blurRadius: 6,
                    offset: const Offset(0, 1.5),
                  ),
                ],
              ),
              child: Center(
                child: Text('🌴', style: TextStyle(fontSize: isCompact ? 16 : 18)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Puruva Adventure World',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: isCompact ? 11.5 : 12.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xff22c55e).withOpacity(0.25),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: const Color(0xff22c55e).withOpacity(0.5)),
                        ),
                        child: const Text(
                          '3D',
                          style: TextStyle(
                            color: Color(0xff4ade80),
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    '3D Jungle • Zoo • Solar System — with Puruva!',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: const Color(0xff86efac),
                      fontSize: isCompact ? 9.5 : 10.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 9, vertical: isCompact ? 3.5 : 5),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xff16a34a), Color(0xff15803d)],
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xff22c55e).withOpacity(0.45),
                    blurRadius: 6,
                    offset: const Offset(0, 1.5),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.play_arrow_rounded, color: Colors.white, size: 14),
                  SizedBox(width: 2),
                  Text(
                    'Play',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: _openMysteryBox,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xff451a03), Color(0xff78350f)]),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0x88f59e0b)),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('🎁', style: TextStyle(fontSize: 14)),
                      SizedBox(width: 6),
                      Text(
                        'Mystery Box',
                        style: TextStyle(color: Color(0xfffde68a), fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: GestureDetector(
                onTap: _openSocialLobby,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xff1e1b4b), Color(0xff312e81)]),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0x88818cf8)),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.videocam_rounded, size: 15, color: Color(0xffa5b4fc)),
                      SizedBox(width: 6),
                      Text(
                        'Friends & Play',
                        style: TextStyle(color: Color(0xffe0e7ff), fontSize: 11.5, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Hero card shown at top of Activities tab.
  Widget _buildAdventureWorldActivityCard() {
    return GestureDetector(
      onTap: _openAdventureMap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xff052e16), Color(0xff0f2a1a), Color(0xff083344)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xff22c55e).withOpacity(0.6), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xff22c55e).withOpacity(0.22),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            // Big emoji badge (compact)
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xff16a34a), Color(0xff0d9488)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xff22c55e).withOpacity(0.55),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Center(
                child: Text('🌴', style: TextStyle(fontSize: 22)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Flexible(
                        child: Text(
                          'Puruva Adventure World',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xff22c55e).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: const Color(0xff22c55e).withOpacity(0.5)),
                        ),
                        child: const Text(
                          '3D',
                          style: TextStyle(color: Color(0xff4ade80), fontSize: 8.5, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Explore Jungle 🌿 • Zoo 🦁 • Space 🚀',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Color(0xff86efac), fontSize: 10.5, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 1),
                  const Text(
                    'Solve puzzles with Puruva in a 3D world!',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white54, fontSize: 9.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xff16a34a),
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size(0, 30),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: _openAdventureMap,
              icon: const Icon(Icons.explore_rounded, size: 13),
              label: const Text('Play', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }

  // ── Activities Tab ─────────────────────────────────────────────────────────
  Widget _buildActivitiesTab() {
    final activities = [
      {'title': 'AI Mode (Universal)', 'subtitle': 'Chat with Puruva AI & Ask Anything', 'emoji': '🤖', 'id': 'ai_mode', 'color': const Color(0xff3b82f6)},
      {'title': 'English Phonics', 'subtitle': 'A to Z Alphabet cards & quizzes', 'emoji': '🔤', 'id': 'topic_abcd', 'color': const Color(0xff06b6d4)},
      {'title': 'Hindi Varnamala', 'subtitle': 'क, ख, ग & Shabdh gyan', 'emoji': '📖', 'id': 'topic_hindi', 'color': const Color(0xfff97316)},
      {'title': 'Maths Magic', 'subtitle': 'Count 1 to 100 & Shapes', 'emoji': '🔢', 'id': 'topic_maths', 'color': const Color(0xff10b981)},
      {'title': 'Panchatantra Stories', 'subtitle': 'Akbar Birbal & Moral tales', 'emoji': '📚', 'id': 'topic_story', 'color': const Color(0xff8b5cf6)},
      {'title': 'Sweet Rhymes', 'subtitle': 'Chanda Mama & Balgeet', 'emoji': '🎶', 'id': 'topic_rhymes', 'color': const Color(0xffec4899)},
      {'title': 'Good Habits', 'subtitle': 'Daily manners & brushing', 'emoji': '⭐', 'id': 'topic_habits', 'color': const Color(0xffeab308)},
      {'title': 'Painting Canvas', 'subtitle': 'Draw & Color with Palette', 'emoji': '🎨', 'id': 'topic_painting', 'color': const Color(0xffec4899)},
      {'title': 'Fun Brain Games', 'subtitle': 'Memory Match & Tic-Tac-Toe', 'emoji': '🎮', 'id': 'topic_games', 'color': const Color(0xff3b82f6)},
      {'title': 'Places & Wonders', 'subtitle': 'Taj Mahal & India Monuments', 'emoji': '🏛️', 'id': 'topic_places', 'color': const Color(0xfff59e0b)},
      {'title': 'Story Videos', 'subtitle': 'Educational Cartoons & Moral Tales', 'emoji': '🎬', 'id': 'topic_videos', 'color': const Color(0xffef4444)},
      {'title': 'Magic Piano & Drums', 'subtitle': 'Rainbow Piano Keys & Beats', 'emoji': '🎹', 'id': 'topic_music', 'color': const Color(0xffa855f7)},
      {'title': 'Animal Safari & Sounds', 'subtitle': 'Real animal roars & jungle facts', 'emoji': '🦁', 'id': 'topic_animals', 'color': const Color(0xff10b981)},
    ];

    return ListView(
      physics: const BouncingScrollPhysics(),
      children: [
        // ── Quick Hub Cards inside Top-Left Menu (Clean Home stays uncluttered!) ──────────
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildMenuQuickAction('🌴', 'Adventure 3D', const Color(0xff16a34a), _openAdventureMap),
            _buildMenuQuickAction('🎁', 'Mystery Box', const Color(0xfff59e0b), _openMysteryBox),
            _buildMenuQuickAction('👥', 'Friends & Play', const Color(0xff6366f1), _openSocialLobby),
            _buildMenuQuickAction('⚙️', 'Settings', const Color(0xff3b82f6), () => setState(() => _selectedMenuTab = 1)),
            _buildMenuQuickAction('🔒', 'Child Profile', const Color(0xff8b5cf6), () => _promptParentMathUnlock(context)),
          ],
        ),
        const SizedBox(height: 12),
        const Text(
          '🎯 Select an activity for Puruva AI:',
          style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        ...activities.map((a) {
          final color = a['color'] as Color;
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: const Color(0xff14112c),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withOpacity(0.3)),
            ),
            child: ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(a['emoji'] as String, style: const TextStyle(fontSize: 20)),
              ),
              title: Text(a['title'] as String, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
              subtitle: Text(a['subtitle'] as String, style: const TextStyle(color: Colors.white54, fontSize: 11)),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  minimumSize: const Size(0, 26),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => _startRandomActivity(a['id'] as String, a['title'] as String),
                child: const Text('Start', style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildMenuQuickAction(String emoji, String label, Color col, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: col.withOpacity(0.16),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: col.withOpacity(0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 15)),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  // Menu Tab 1: Buddy Call Settings
  Widget _buildCallTab() {
    return ListView(
      physics: const BouncingScrollPhysics(),
      children: [
        const Text('📞 Voice & Companion Settings', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xff14112c),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Audio Status: Live WebRTC Active', style: TextStyle(color: Color(0xff10b981), fontWeight: FontWeight.bold, fontSize: 12)),
              const SizedBox(height: 6),
              Text('Connection Duration: ${_formatDuration(_callDurationSeconds)}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 6),
              Text('AI Persona: ${_activeCharacter?['name'] ?? 'Puruva Kids Tutor'}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff3b82f6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Audio calibration complete!')),
                  );
                },
                icon: const Icon(Icons.tune, color: Colors.white, size: 16),
                label: const Text('Calibrate Microphone', style: TextStyle(color: Colors.white, fontSize: 12)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Menu Tab 2: Friends
  Widget _buildFriendsTab() {
    final friends = [
      {'name': 'Aarav (Grade 2)', 'stars': 42, 'avatar': '👦', 'online': true},
      {'name': 'Pari (UKG)', 'stars': 38, 'avatar': '👧', 'online': true},
      {'name': 'Kabir (Grade 1)', 'stars': 29, 'avatar': '🚀', 'online': false},
      {'name': 'Ananya (LKG)', 'stars': 35, 'avatar': '🌸', 'online': true},
    ];

    return ListView(
      physics: const BouncingScrollPhysics(),
      children: [
        const Text('👥 Learning Buddies & Classmates', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        ...friends.map((f) {
          final isOnline = f['online'] as bool;
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: const Color(0xff14112c),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
            ),
            child: ListTile(
              leading: Text(f['avatar'] as String, style: const TextStyle(fontSize: 24)),
              title: Text(f['name'] as String, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
              subtitle: Text(
                isOnline ? '🟢 Online now' : '⚪ Offline',
                style: TextStyle(color: isOnline ? const Color(0xff10b981) : Colors.white38, fontSize: 11),
              ),
              trailing: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff8b5cf6),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  _celebrationController.triggerReward(starsEarned: 1, newTotal: _celebrationController.totalStars + 1);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Sent High-Five to ${f['name']}! ⭐')),
                  );
                },
                child: const Text('High-Five ✋', style: TextStyle(color: Colors.white, fontSize: 11)),
              ),
            ),
          );
        }),
      ],
    );
  }

  // Menu Tab 3: Reports & Progress
  Widget _buildReportsTab() {
    return ListView(
      physics: const BouncingScrollPhysics(),
      children: [
        const Text('📊 Daily Learning Progress', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xff1e183a), Color(0xff15102c)]),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0x44f59e0b), width: 1.2),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildStatCard('⭐ Stars', '${_celebrationController.totalStars}', Colors.amber),
                  _buildStatCard('⏱️ Minutes', '${_callDurationSeconds ~/ 60}m', Colors.cyanAccent),
                  _buildStatCard('🎯 Quiz Score', '92%', Colors.greenAccent),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Super job! You are in the top 5% of young learners today. Keep it up! 🏆',
                style: TextStyle(color: Colors.white70, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 3),
        Text(label, style: const TextStyle(color: Colors.white60, fontSize: 11)),
      ],
    );
  }

  // Menu Tab 4: Profile (Parental Gate Protected)
  Widget _buildProfileTab() {
    final userName = ApiClient.user?['name'] ?? 'Little Champ';
    return ListView(
      physics: const BouncingScrollPhysics(),
      children: [
        const Text(
          '🔒 Parental Lock & Profile',
          style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xff181335), Color(0xff100c24)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xff8b5cf6).withOpacity(0.35)),
          ),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xff8b5cf6), Color(0xffec4899)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xff8b5cf6).withOpacity(0.4),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(Icons.lock_rounded, color: Colors.white, size: 30),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Parent Zone • $userName',
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                'Profile settings, buddy character selection, learning reports, and session logout are protected by a parental math challenge.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.4),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xff8b5cf6),
                    foregroundColor: Colors.white,
                    elevation: 4,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () => _promptParentMathUnlock(context),
                  icon: const Icon(Icons.calculate_rounded, size: 20),
                  label: const Text(
                    'Solve Math Puzzle & Open Profile 🚀',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }


  void _showTopicPickerBottomSheet() {
    HapticFeedback.mediumImpact();
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final topics = [
          {'id': 'ai_mode', 'title': 'AI Mode (Universal Buddy)', 'emoji': '🤖', 'tag': 'BUDDY', 'color': const Color(0xff3b82f6)},
          {'id': 'topic_story', 'title': 'Panchatantra Stories', 'emoji': '📚', 'tag': 'FULL STORY', 'color': const Color(0xff8b5cf6)},
          {'id': 'topic_abcd', 'title': 'English Phonics', 'emoji': '🔤', 'tag': 'A-Z', 'color': const Color(0xff06b6d4)},
          {'id': 'topic_hindi', 'title': 'Hindi Varnamala', 'emoji': '📖', 'tag': 'अ-ज्ञ', 'color': const Color(0xfff97316)},
          {'id': 'topic_maths', 'title': 'Maths Magic', 'emoji': '🔢', 'tag': '1-100', 'color': const Color(0xff10b981)},
          {'id': 'topic_rhymes', 'title': 'Sweet Rhymes', 'emoji': '🎶', 'tag': 'SONGS', 'color': const Color(0xffec4899)},
          {'id': 'topic_habits', 'title': 'Good Habits', 'emoji': '⭐', 'tag': 'MANNER', 'color': const Color(0xffeab308)},
          {'id': 'topic_painting', 'title': 'Painting Canvas', 'emoji': '🎨', 'tag': 'DRAW', 'color': const Color(0xffa855f7)},
          {'id': 'topic_games', 'title': 'Fun Brain Games', 'emoji': '🎮', 'tag': 'GAMES', 'color': const Color(0xff3b82f6)},
          {'id': 'topic_places', 'title': 'Places & Wonders', 'emoji': '🏛️', 'tag': 'MONUMENTS', 'color': const Color(0xfff59e0b)},
          {'id': 'topic_videos', 'title': 'Story Videos', 'emoji': '🎬', 'tag': 'THEATRE', 'color': const Color(0xffef4444)},
          {'id': 'topic_music', 'title': 'Rainbow Piano', 'emoji': '🎹', 'tag': 'TUNES', 'color': const Color(0xff06b6d4)},
          {'id': 'topic_animals', 'title': 'Animal Safari', 'emoji': '🦁', 'tag': 'ROARS', 'color': const Color(0xff10b981)},
        ];

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.72,
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          decoration: const BoxDecoration(
            color: Color(0xff120f26),
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            boxShadow: [
              BoxShadow(color: Colors.black54, blurRadius: 20, offset: Offset(0, -4)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '🎯 Choose Learning Topic',
                    style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xff8b5cf6).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text('Interactive', style: TextStyle(color: Color(0xffc084fc), fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  itemCount: topics.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) {
                    final t = topics[idx];
                    final isSelected = (t['id'] == _currentActivityId) || 
                                       (t['id'] == 'ai_mode' && _selectedCategory == 'AI Mode');
                    final color = t['color'] as Color;

                    return GestureDetector(
                      onTap: () {
                        Navigator.pop(ctx);
                        if (t['id'] == 'ai_mode') {
                          setState(() {
                            _selectedCategory = 'AI Mode';
                            _currentActivityId = 'ai_mode';
                            _activeQuizQuestionData = null;
                            _activeInteractiveSheetData = null;
                            _isMenuOpen = false;
                            _liveSubtitle = 'AI Mode active hai! Kuch bhi pooch sakte ho!';
                            _updateKaraokeWords(_liveSubtitle);
                          });
                          _speakText('Main AI Mode mein hoon! Chalo baatein karte hain!');
                        } else {
                          _sendTopicPrompt(t['id'] as String, t['title'] as String);
                        }
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: isSelected ? color.withOpacity(0.2) : const Color(0xff1a1535),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected ? color : Colors.white.withOpacity(0.08),
                            width: isSelected ? 1.6 : 1,
                          ),
                          boxShadow: isSelected
                              ? [BoxShadow(color: color.withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 2))]
                              : null,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: color.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(t['emoji'] as String, style: const TextStyle(fontSize: 20)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t['title'] as String,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Puruva AI Interactive • ${t['tag']}',
                                    style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 10.5),
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected)
                              Icon(Icons.check_circle_rounded, color: color, size: 20)
                            else
                              const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white30, size: 14),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
