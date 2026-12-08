import 'dart:async';
import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';
import '../games/game_registry.dart';
import '../services/kids_social_service.dart';
import '../services/livekit_game_sync_service.dart';

/// Safe Kids Audio/Video Buddy Call + Online Game Room powered by LiveKit.
class KidsBuddyCallScreen extends StatefulWidget {
  final KidsMatchResult session;

  const KidsBuddyCallScreen({super.key, required this.session});

  @override
  State<KidsBuddyCallScreen> createState() => _KidsBuddyCallScreenState();
}

class _KidsBuddyCallScreenState extends State<KidsBuddyCallScreen> {
  Room? _room;
  EventsListener<RoomEvent>? _listener;
  StreamSubscription<Map<String, dynamic>>? _gameSyncSub;
  bool _isConnecting = true;
  bool _hasError = false;
  bool _isMuted = false;
  bool _isVideoOn = false;
  bool _isSpeakerOn = true;
  String _status = 'Connecting to buddy room...';
  String? _invitedGameId;
  String? _invitedGameTitle;

  @override
  void initState() {
    super.initState();
    _isVideoOn = widget.session.callMode == 'audio_video';
    _connect();
  }

  Future<void> _connect() async {
    try {
      await Permission.microphone.request();
      if (_isVideoOn) {
        await Permission.camera.request();
      }

      final room = Room();
      _listener = room.createListener();
      _listener!.on<RoomDisconnectedEvent>((_) {
        if (mounted) Navigator.pop(context);
      });
      _listener!.on<TrackSubscribedEvent>((_) {
        if (mounted) setState(() {});
      });
      _listener!.on<TrackUnsubscribedEvent>((_) {
        if (mounted) setState(() {});
      });
      _listener!.on<DataReceivedEvent>((event) {
        LiveKitGameSyncService.instance.handleRawPacket(event.data);
      });

      await room.connect(widget.session.liveKitUrl, widget.session.token).timeout(
        const Duration(seconds: 12),
      );
      LiveKitGameSyncService.instance.attachRoom(room, buddyName: widget.session.peerName);
      _gameSyncSub?.cancel();
      _gameSyncSub = LiveKitGameSyncService.instance.incomingEvents.listen((evt) {
        if (evt['type'] == 'game_invite' && mounted) {
          setState(() {
            _invitedGameId = evt['game_id']?.toString();
            _invitedGameTitle = evt['title']?.toString() ?? 'Online Game';
          });
        }
      });
      await Hardware.instance.setSpeakerphoneOn(_isSpeakerOn);
      await room.localParticipant?.setMicrophoneEnabled(true);
      if (_isVideoOn) {
        await room.localParticipant?.setCameraEnabled(true);
      }

      if (mounted) {
        setState(() {
          _room = room;
          _isConnecting = false;
          _hasError = false;
          _status = 'Connected with ${widget.session.peerName}';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isConnecting = false;
          _hasError = true;
          _status = 'Could not connect right now. Please try again or play solo!';
        });
      }
    }
  }

  VideoTrack? _firstRemoteVideoTrack() {
    final room = _room;
    if (room == null) return null;
    for (final p in room.remoteParticipants.values) {
      for (final pub in p.videoTrackPublications) {
        if (pub.subscribed && pub.track is VideoTrack) {
          return pub.track as VideoTrack;
        }
      }
    }
    return null;
  }

  VideoTrack? _localVideoTrack() {
    final pubs = _room?.localParticipant?.videoTrackPublications ?? [];
    for (final pub in pubs) {
      if (pub.track is VideoTrack) return pub.track as VideoTrack;
    }
    return null;
  }

  void _launchSharedGame([String? overrideGameId]) {
    final targetId = overrideGameId ?? widget.session.gameId;
    final matches = GameRegistry.allGames.where((g) => g.id == targetId).toList();
    final game = matches.isNotEmpty ? matches.first : GameRegistry.allGames.first;
    LiveKitGameSyncService.instance.sendGameInvite(game.id, game.title);
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => game.buildGameScreen(context)),
    );
  }

  @override
  void dispose() {
    _gameSyncSub?.cancel();
    LiveKitGameSyncService.instance.detach();
    _listener?.dispose();
    _room?.disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remoteVideo = _firstRemoteVideoTrack();
    final localVideo = _localVideoTrack();

    return Scaffold(
      backgroundColor: const Color(0xff0b091a),
      appBar: AppBar(
        backgroundColor: const Color(0xff14102e),
        title: Text(widget.session.peerName),
        actions: [
          TextButton.icon(
            onPressed: _launchSharedGame,
            icon: const Icon(Icons.sports_esports_rounded, color: Color(0xfffbbf24)),
            label: const Text('Play Game', style: TextStyle(color: Color(0xfffbbf24))),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Text(
                  _status,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _hasError ? Colors.orangeAccent : (_isConnecting ? Colors.amber : const Color(0xff34d399)),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_hasError)
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _isConnecting = true;
                        _hasError = false;
                        _status = 'Reconnecting...';
                      });
                      _connect();
                    },
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry Connection'),
                  ),
                ValueListenableBuilder<int>(
                  valueListenable: LiveKitGameSyncService.instance.remoteScore,
                  builder: (_, score, __) {
                    if (score <= 0) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '${widget.session.peerName} Score: $score ⭐',
                        style: const TextStyle(color: Colors.amberAccent, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    );
                  },
                ),
                if (_invitedGameId != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: ElevatedButton.icon(
                      onPressed: () {
                        final id = _invitedGameId!;
                        setState(() => _invitedGameId = null);
                        _launchSharedGame(id);
                      },
                      icon: const Icon(Icons.sports_esports_rounded, size: 16),
                      label: Text('Join $_invitedGameTitle'),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                Center(
                  child: remoteVideo != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: VideoTrackRenderer(remoteVideo),
                        )
                      : Container(
                          width: 180,
                          height: 180,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xff231c4a),
                            border: Border.all(color: const Color(0xff6366f1), width: 2),
                          ),
                          child: const Center(
                            child: Text('🧸', style: TextStyle(fontSize: 64)),
                          ),
                        ),
                ),
                if (localVideo != null && _isVideoOn)
                  Positioned(
                    right: 16,
                    bottom: 16,
                    width: 110,
                    height: 150,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: VideoTrackRenderer(localVideo),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton.filled(
                  onPressed: () async {
                    final next = !_isMuted;
                    await _room?.localParticipant?.setMicrophoneEnabled(!next);
                    setState(() => _isMuted = next);
                  },
                  icon: Icon(_isMuted ? Icons.mic_off_rounded : Icons.mic_rounded),
                ),
                IconButton.filled(
                  onPressed: () async {
                    final next = !_isVideoOn;
                    await _room?.localParticipant?.setCameraEnabled(next);
                    setState(() => _isVideoOn = next);
                  },
                  icon: Icon(_isVideoOn ? Icons.videocam_rounded : Icons.videocam_off_rounded),
                ),
                IconButton.filled(
                  onPressed: () async {
                    final next = !_isSpeakerOn;
                    await Hardware.instance.setSpeakerphoneOn(next);
                    setState(() => _isSpeakerOn = next);
                  },
                  icon: Icon(_isSpeakerOn ? Icons.volume_up_rounded : Icons.hearing_rounded),
                ),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: Colors.redAccent),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.call_end_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
