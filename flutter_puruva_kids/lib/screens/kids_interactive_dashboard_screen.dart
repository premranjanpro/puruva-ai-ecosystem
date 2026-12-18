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
import '../features/chat/kids_chat_list_screen.dart';
import 'adventure_map_screen.dart';
import 'splash_screen.dart';

part 'kids_dashboard/dashboard_panels_and_controls.dart';
part 'kids_dashboard/dashboard_workspace_and_activities.dart';
part 'kids_dashboard/dashboard_tabs_and_sheets.dart';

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
  StreamSubscription<Map<String, dynamic>>? _timelineSub;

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
    _timelineSub = SignalRService().kidsTimelineStream.listen((msg) {
      if (!mounted) return;
      final src = (msg['source'] ?? '').toString();
      if (src != 'admin') return;
      final stars = (msg['stars_delta'] ?? msg['starsDelta'] ?? 0) is int
          ? (msg['stars_delta'] ?? msg['starsDelta'] ?? 0) as int
          : int.tryParse('${msg['stars_delta'] ?? msg['starsDelta'] ?? 0}') ?? 0;
      if (stars > 0) {
        setState(() {
          _celebrationController.totalStars += stars;
        });
      }
      final txt = (msg['content'] ?? msg['text'] ?? 'New message from Puruva').toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          backgroundColor: const Color(0xFF4F46E5),
          content: Text('👨‍🏫 Puruva: $txt', maxLines: 2, overflow: TextOverflow.ellipsis),
          action: SnackBarAction(
            label: 'Open Chat',
            textColor: const Color(0xFFFDE047),
            onPressed: _openKidsChat,
          ),
        ),
      );
    });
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

        if (remoteSpeaking == _isAiSpeaking &&
            localSpeaking == _isUserSpeaking &&
            (maxLevel - _currentAudioLevel).abs() < 0.06) {
          return;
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
              if ((normalized['call_id']?.toString() ?? '').isEmpty && (_currentCallId ?? '').isNotEmpty) {
                normalized['call_id'] = _currentCallId;
              }
              if ((normalized['user_id']?.toString() ?? '').isEmpty) {
                final uid = ApiClient.user?['id']?.toString() ?? '';
                if (uid.isNotEmpty) normalized['user_id'] = uid;
              }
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
    _timelineSub?.cancel();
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
        if (_activeInteractiveSheetData != null) {
          setState(() => _activeInteractiveSheetData = null);
          return;
        }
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


  // Tracking last chosen index per category to avoid repetition
  final Map<String, int> _lastUsedCategoryIndex = {};


  void _applyState(VoidCallback fn) => setState(fn);
}
