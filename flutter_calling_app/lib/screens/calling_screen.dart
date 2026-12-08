import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../localization/app_text.dart';
import '../widgets/premium_widgets.dart';
import '../widgets/voice_orb.dart';
import '../widgets/dynamic_voice_waveform.dart';
import '../widgets/floating_greeting_overlay.dart';
import '../widgets/in_call_chat_sheet.dart';
import '../widgets/dynamic_interactive_bottom_sheet.dart';
import '../services/api_client.dart';
import '../services/signalr_service.dart';
import '../services/ringtone_service.dart';
import 'rating_screen.dart';

class CallingScreen extends StatefulWidget {
  final String? hostUserId;
  final String username;
  final String rate;
  final bool isIncoming;
  final String? callId;
  final String? hostToken;
  final String? liveKitUrl;

  const CallingScreen({
    super.key,
    this.hostUserId,
    required this.username,
    required this.rate,
    this.isIncoming = false,
    this.callId,
    this.hostToken,
    this.liveKitUrl,
  });

  @override
  State<CallingScreen> createState() => _CallingScreenState();
}

class _CallingScreenState extends State<CallingScreen> {
  bool muted = false;
  bool speaker = true;
  bool isConnected = false;
  bool _isEnding = false; // Guard against double endCall()
  double _currentAudioLevel = 0.0;
  bool _isPartnerSpeaking = false;
  String currentStatus = 'Connecting...';
  
  Room? _room;
  EventsListener<RoomEvent>? _listener;
  Timer? _graceTimer;
  String? activeCallId;
  Timer? _durationTimer;
  int _secondsElapsed = 0;

  // In-Call Chat, Greetings & Interactive Form Questions
  final StreamController<FloatingGreetingItem> _greetingController = StreamController.broadcast();
  final List<InCallChatMessage> _messages = [];
  int _unreadChatCount = 0;
  bool _isInteractiveSheetOpen = false;

  @override
  void initState() {
    super.initState();
    activeCallId = widget.callId;
    initializeCall();
    _registerCallEndedListener();
  }

  void _registerCallEndedListener() {
    SignalRService().connection?.on('callEnded', (arguments) {
      if (arguments == null || arguments.isEmpty) return;
      final data = arguments.first as Map<String, dynamic>;
      final endedCallId = data['callId']?.toString() ?? '';
      print('[SignalR] callEnded received for callId: $endedCallId, activeCallId: $activeCallId');
      if (endedCallId == activeCallId) {
        endCall(notifyApi: false); // Other side ended — just leave, no need to call /end again
      }
    });
  }

  void initializeCall() async {
    try {
      final perm = await Permission.microphone.request();
      if (perm.isPermanentlyDenied) {
        openAppSettings();
      }
    } catch (_) {}

    if (widget.isIncoming) {
      setState(() {
        currentStatus = 'Connecting to room...';
      });
      await connectToLiveKit(widget.liveKitUrl ?? '', widget.hostToken ?? '');
    } else {
      // Outgoing Call - Initiate with Backend
      try {
        final res = await ApiClient.post('/api/calls/start', {
          'hostUserId': widget.hostUserId,
        });
        
        activeCallId = res['callId']?.toString();
        final liveKitUrl = res['liveKitUrl']?.toString() ?? 'ws://localhost:7880';
        final callerToken = res['callerToken']?.toString() ?? '';

        setState(() {
          currentStatus = 'Ringing...';
        });

        // Play ringback tone while waiting for B to pick up
        await RingtoneService().playRingback();

        // Connect to LiveKit Room
        await connectToLiveKit(liveKitUrl, callerToken);
      } catch (e) {
        setState(() {
          currentStatus = 'Connection failed: ${e.toString().replaceAll('Exception: ', '')}';
        });
      }
    }
  }

  Future<void> connectToLiveKit(String url, String token) async {
    try {
      _room = Room(
        roomOptions: const RoomOptions(
          defaultAudioPublishOptions: AudioPublishOptions(
            dtx: true, // Enable discontinuous transmission to save bandwidth when silent
          ),
        ),
      );
      
      // Connect to LiveKit
      await _room!.connect(url, token);
      
      // Set Speaker default routing route
      await Hardware.instance.setSpeakerphoneOn(speaker);

      // Publish Local Microphone Audio with premium hardware filters
      await _room!.localParticipant?.setMicrophoneEnabled(
        true,
        audioCaptureOptions: const AudioCaptureOptions(
          echoCancellation: true,
          noiseSuppression: true,
          autoGainControl: true,
          stopAudioCaptureOnMute: true,
        ),
      );

      // Register room events listener
      _listener = _room!.createListener();
      _listener!
        ..on<RoomReconnectingEvent>((e) {
          setState(() {
            currentStatus = 'Network unstable, reconnecting...';
          });
          // Start 25 seconds grace timer
          _graceTimer?.cancel();
          _graceTimer = Timer(const Duration(seconds: 25), () {
            print('[LiveKit] Connection grace timer expired. Disconnecting.');
            endCall();
          });
        })
        ..on<RoomReconnectedEvent>((e) {
          RingtoneService().playReconnectBeep(); // Network restored ping
          setState(() {
            currentStatus = 'Connected';
          });
          _graceTimer?.cancel();
        })
        ..on<RoomDisconnectedEvent>((e) {
          print('[LiveKit] Disconnected from room.');
          RingtoneService().playDisconnectBeep(); // Three descending beeps
          endCall();
        })
        ..on<ParticipantConnectedEvent>((e) {
          print('[LiveKit] Participant connected: ${e.participant.identity}');
          startCallTimer(); // connect beep is played inside startCallTimer
        })
        ..on<ParticipantDisconnectedEvent>((e) {
          print('[LiveKit] Participant disconnected: ${e.participant.identity}');
          RingtoneService().playDisconnectBeep(); // Three descending beeps
          endCall();
        })
        ..on<ParticipantConnectionQualityUpdatedEvent>((e) {
          if (e.participant.identity == _room?.localParticipant?.identity) {
            print('[LiveKit] Connection quality updated: ${e.connectionQuality}');
            if (e.connectionQuality == ConnectionQuality.poor || e.connectionQuality == ConnectionQuality.lost) {
              setState(() {
                currentStatus = 'Poor connection, optimizing audio...';
              });
            } else if (e.connectionQuality == ConnectionQuality.excellent || e.connectionQuality == ConnectionQuality.good) {
              setState(() {
                currentStatus = 'Connected';
              });
            }
          }
        })
        ..on<ActiveSpeakersChangedEvent>((e) {
          if (!mounted) return;
          final remoteSpeaking = e.speakers.any((s) => s.identity != _room?.localParticipant?.identity);
          double maxLevel = 0.0;
          for (final s in e.speakers) {
            if (s.audioLevel > maxLevel) {
              maxLevel = s.audioLevel;
            }
          }
          setState(() {
            _isPartnerSpeaking = remoteSpeaking;
            _currentAudioLevel = maxLevel;
          });
        })
        ..on<DataReceivedEvent>((event) {
          if (!mounted) return;
          if (event.participant is LocalParticipant) return;
          try {
            final raw = utf8.decode(event.data);
            final data = jsonDecode(raw);
            if (data is Map) {
              final type = data['type']?.toString();
              if (type == 'call_greeting') {
                final emoji = data['emoji']?.toString() ?? '👋';
                final label = data['label']?.toString() ?? 'Greeting';
                final sender = data['sender']?.toString() ?? widget.username;
                _greetingController.add(
                  FloatingGreetingItem(
                    id: DateTime.now().microsecondsSinceEpoch.toString(),
                    emoji: emoji,
                    sender: sender,
                    label: label,
                    startX: 0.15 + Random().nextDouble() * 0.7,
                  ),
                );
                setState(() {
                  _messages.add(InCallChatMessage(
                    id: DateTime.now().microsecondsSinceEpoch.toString(),
                    sender: sender,
                    isMe: false,
                    greetingEmoji: emoji,
                    greetingLabel: label,
                  ));
                });
                try {
                  HapticFeedback.lightImpact();
                } catch (_) {}
              } else if (type == 'call_chat') {
                final text = data['text']?.toString() ?? '';
                final sender = data['sender']?.toString() ?? widget.username;
                if (text.isNotEmpty) {
                  setState(() {
                    _messages.add(InCallChatMessage(
                      id: DateTime.now().microsecondsSinceEpoch.toString(),
                      sender: sender,
                      isMe: false,
                      text: text,
                    ));
                    _unreadChatCount++;
                  });
                  try {
                    HapticFeedback.lightImpact();
                  } catch (_) {}
                }
              } else if (type == 'interactive_sheet') {
                final action = data['action']?.toString() ?? 'open';
                if (action == 'open') {
                  if (_isInteractiveSheetOpen && mounted && Navigator.canPop(context)) {
                    Navigator.pop(context);
                  }
                  _isInteractiveSheetOpen = true;
                  DynamicInteractiveBottomSheet.show(
                    context,
                    sheetData: Map<String, dynamic>.from(data),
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
                  ).then((_) {
                    _isInteractiveSheetOpen = false;
                  });
                } else if (action == 'close') {
                  if (_isInteractiveSheetOpen && mounted && Navigator.canPop(context)) {
                    _isInteractiveSheetOpen = false;
                    Navigator.pop(context);
                  }
                }
              } else if (type == 'form_question') {
                final id = data['id']?.toString() ?? DateTime.now().microsecondsSinceEpoch.toString();
                final q = data['question']?.toString() ?? '';
                final opts = (data['options'] as List?)?.map((e) => e.toString()).toList() ?? [];
                final sender = data['sender']?.toString() ?? widget.username;
                setState(() {
                  _messages.add(InCallChatMessage(
                    id: id,
                    sender: sender,
                    isMe: false,
                    isQuestion: true,
                    questionText: q,
                    questionOptions: opts,
                    votes: {},
                  ));
                  _unreadChatCount++;
                });
                try {
                  HapticFeedback.mediumImpact();
                } catch (_) {}
              } else if (type == 'form_answer') {
                final qId = data['id']?.toString();
                final optIdx = (data['optionIndex'] as num?)?.toInt() ?? 0;
                final sender = data['sender']?.toString() ?? widget.username;
                setState(() {
                  final idx = _messages.indexWhere((m) => m.id == qId);
                  if (idx != -1) {
                    _messages[idx] = _messages[idx].copyWithVote(optIdx, sender);
                  }
                });
              }
            }
          } catch (e) {
            print('[LiveKit] Data parse error: $e');
          }
        });

      // Start call timer immediately if partner is already in the room
      final hasOtherParticipants = _room!.remoteParticipants.isNotEmpty;
      if (hasOtherParticipants || widget.isIncoming) {
        startCallTimer();
      } else {
        setState(() {
          isConnected = false;
          currentStatus = 'Ringing...';
        });
      }
    } catch (e) {
      print('LiveKit connection error: $e');
      rethrow;
    }
  }

  void startCallTimer() {
    if (isConnected) return; // Prevent multiple timer initializations
    // Stop ringback — call is now connected
    RingtoneService().stop();
    try {
      HapticFeedback.heavyImpact();
      WakelockPlus.enable();
    } catch (_) {}
    setState(() {
      currentStatus = 'Connected';
      isConnected = true;
    });
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) {
        setState(() {
          _secondsElapsed++;
        });
      }
    });
  }

  String formatDuration(int totalSeconds) {
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _sendData(Map<String, dynamic> map) {
    try {
      final payload = jsonEncode(map);
      _room?.localParticipant?.publishData(utf8.encode(payload), reliable: true);
    } catch (e) {
      print('[LiveKit DataChannel] publish error: $e');
    }
  }

  void _sendGreeting(String emoji, String label) {
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    _greetingController.add(
      FloatingGreetingItem(
        id: id,
        emoji: emoji,
        sender: 'You',
        label: label,
        startX: 0.15 + Random().nextDouble() * 0.7,
      ),
    );
    setState(() {
      _messages.add(InCallChatMessage(
        id: id,
        sender: 'You',
        isMe: true,
        greetingEmoji: emoji,
        greetingLabel: label,
      ));
    });
    _sendData({
      'type': 'call_greeting',
      'emoji': emoji,
      'label': label,
      'sender': 'Partner',
    });
  }

  void _sendChat(String text) {
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    setState(() {
      _messages.add(InCallChatMessage(
        id: id,
        sender: 'You',
        isMe: true,
        text: text,
      ));
    });
    _sendData({
      'type': 'call_chat',
      'id': id,
      'text': text,
      'sender': 'Partner',
    });
  }

  void _sendQuestion(String q, List<String> opts) {
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    setState(() {
      _messages.add(InCallChatMessage(
        id: id,
        sender: 'You',
        isMe: true,
        isQuestion: true,
        questionText: q,
        questionOptions: opts,
        votes: {},
      ));
    });
    _sendData({
      'type': 'form_question',
      'id': id,
      'question': q,
      'options': opts,
      'sender': 'Partner',
    });
  }

  void _voteQuestion(String qId, int optIdx) {
    setState(() {
      final idx = _messages.indexWhere((m) => m.id == qId);
      if (idx != -1) {
        _messages[idx] = _messages[idx].copyWithVote(optIdx, 'You');
      }
    });
    _sendData({
      'type': 'form_answer',
      'id': qId,
      'optionIndex': optIdx,
      'sender': 'Partner',
    });
  }

  void _openInCallChat() {
    setState(() {
      _unreadChatCount = 0;
    });
    InCallChatSheet.show(
      context,
      currentUserName: 'You',
      partnerName: widget.username,
      messages: _messages,
      onSendText: _sendChat,
      onSendGreeting: _sendGreeting,
      onSendQuestion: _sendQuestion,
      onVoteQuestion: _voteQuestion,
    );
  }

  void endCall({bool notifyApi = true}) async {
    if (_isEnding) return; // Prevent double execution
    _isEnding = true;

    try {
      HapticFeedback.mediumImpact();
      WakelockPlus.disable();
    } catch (_) {}
    _durationTimer?.cancel();
    _graceTimer?.cancel();
    _listener?.dispose();
    await RingtoneService().stop(); // Stop any ringing/ringback

    // Disconnect from LiveKit room
    await _room?.disconnect();
    _room = null;

    bool shouldShowRating = false;
    if (notifyApi && activeCallId != null) {
      try {
        final res = await ApiClient.post('/api/calls/$activeCallId/end', {});
        shouldShowRating = res['askRating'] == true;
      } catch (e) {
        print('Error ending call session: $e');
      }
    }

    if (mounted) {
      if (shouldShowRating) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => RatingScreen(username: widget.username)),
        );
      } else {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  void dispose() {
    try {
      WakelockPlus.disable();
    } catch (_) {}
    _durationTimer?.cancel();
    _graceTimer?.cancel();
    _listener?.dispose();
    _greetingController.close();
    SignalRService().connection?.off('callEnded');
    _room?.disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      child: Stack(
        children: [
          Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const VoiceOrb(size: 220),
                  const SizedBox(height: 16),
                  DynamicVoiceWaveform(
                    audioLevel: _currentAudioLevel,
                    isSpeaking: _isPartnerSpeaking || (isConnected && !muted),
                    primaryColor: Colors.purpleAccent,
                    height: 38,
                    barCount: 9,
                  ),
                  const SizedBox(height: 16),
                  Text(widget.username, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
                  Text('Live audio • ${widget.rate}', style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Text(
                      currentStatus,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: currentStatus.toLowerCase().contains('failed') || currentStatus.toLowerCase().contains('error')
                            ? Colors.redAccent 
                            : (isConnected ? Colors.greenAccent : Colors.orangeAccent),
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  if (isConnected) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.verified_user_rounded, color: Colors.greenAccent, size: 14),
                        const SizedBox(width: 6),
                        Text(
                          'HD Voice • End-to-End Encrypted',
                          style: TextStyle(color: Colors.greenAccent.withOpacity(0.85), fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 30),
                  PremiumCard(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.timer_rounded, color: Colors.purpleAccent),
                        const SizedBox(width: 8),
                        Text(
                          isConnected 
                              ? 'Duration: ${formatDuration(_secondsElapsed)}' 
                              : '00:00 • Billing starts after connect',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      CircleButton(
                        icon: muted ? Icons.mic_off : Icons.mic, 
                        label: AppText.get('mute'), 
                        active: muted, 
                        onTap: () async {
                          setState(() => muted = !muted);
                          await _room?.localParticipant?.setMicrophoneEnabled(!muted);
                        },
                      ),
                      CircleButton(
                        icon: speaker ? Icons.volume_up : Icons.hearing, 
                        label: AppText.get('speaker'), 
                        active: speaker, 
                        onTap: () async {
                          setState(() => speaker = !speaker);
                          await Hardware.instance.setSpeakerphoneOn(speaker);
                        },
                      ),
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          CircleButton(
                            icon: Icons.chat_bubble_outline_rounded,
                            label: 'Chat & Fun',
                            active: _unreadChatCount > 0,
                            onTap: _openInCallChat,
                          ),
                          if (_unreadChatCount > 0)
                            Positioned(
                              top: -2,
                              right: 2,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.amberAccent,
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: const [
                                    BoxShadow(color: Colors.black45, blurRadius: 4),
                                  ],
                                ),
                                child: Text(
                                  '$_unreadChatCount',
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      CircleButton(
                        icon: Icons.call_end, 
                        label: AppText.get('disconnect'), 
                        danger: true, 
                        onTap: endCall,
                      ),
                    ],
                  )
                ],
              ),
            ),
          ),
          // Floating greetings overlay
          Positioned.fill(
            child: FloatingGreetingOverlay(greetingStream: _greetingController.stream),
          ),
        ],
      ),
    );
  }
}

class CircleButton extends StatelessWidget {
  final IconData icon; 
  final String label; 
  final bool active; 
  final bool danger; 
  final VoidCallback onTap;
  const CircleButton({super.key, required this.icon, required this.label, this.active = false, this.danger = false, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: danger ? Colors.redAccent : (active ? Colors.purpleAccent : Colors.white12),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(fontSize: 11)),
          ],
        ),
      );
}
