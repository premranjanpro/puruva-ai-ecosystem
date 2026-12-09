import 'dart:async';
import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';
import '../services/ringtone_service.dart';

/// Direct / Incoming LiveKit Audio & Video Call screen for Admin ↔ Kids calls.
/// - When `isRingingFirst == false` (Online kid via SignalR): directly opens & connects.
/// - When `isRingingFirst == true` (Offline kid via FCM): rings until accepted or declined.
class KidsAdminLiveCallScreen extends StatefulWidget {
  final String roomName;
  final String liveKitUrl;
  final String token;
  final String callMode; // 'video' or 'audio'
  final String callerName;
  final bool isRingingFirst;

  const KidsAdminLiveCallScreen({
    super.key,
    required this.roomName,
    required this.liveKitUrl,
    required this.token,
    required this.callMode,
    required this.callerName,
    this.isRingingFirst = false,
  });

  @override
  State<KidsAdminLiveCallScreen> createState() => _KidsAdminLiveCallScreenState();
}

class _KidsAdminLiveCallScreenState extends State<KidsAdminLiveCallScreen> {
  Room? _room;
  bool _accepted = false;
  bool _connecting = false;
  bool _micMuted = false;
  bool _camOff = false;
  String _status = 'Connecting...';
  VideoTrack? _remoteVideo;
  VideoTrack? _localVideo;

  @override
  void initState() {
    super.initState();
    _camOff = widget.callMode == 'audio';
    if (widget.isRingingFirst) {
      _accepted = false;
      _status = 'Incoming ${widget.callMode.toUpperCase()} Call...';
      try {
        RingtoneService().playRingtone();
      } catch (_) {}
    } else {
      _accepted = true;
      _connect();
    }
  }

  Future<void> _acceptCall() async {
    try {
      RingtoneService().stop();
    } catch (_) {}
    setState(() {
      _accepted = true;
      _status = 'Joining...';
    });
    await _connect();
  }

  Future<void> _connect() async {
    if (_connecting) return;
    setState(() => _connecting = true);
    try {
      final room = Room();
      _room = room;
      room.addListener(_syncTracks);
      await room.connect(widget.liveKitUrl, widget.token);
      await room.localParticipant?.setMicrophoneEnabled(true);
      if (widget.callMode == 'video') {
        await room.localParticipant?.setCameraEnabled(true);
      }
      _syncTracks();
      if (mounted) {
        setState(() {
          _connecting = false;
          _status = 'Connected Live ✨';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _connecting = false;
          _status = 'Call error: $e';
        });
      }
    }
  }

  void _syncTracks() {
    if (!mounted || _room == null) return;
    VideoTrack? remoteVid;
    for (final p in _room!.remoteParticipants.values) {
      for (final pub in p.videoTrackPublications) {
        if (pub.track is VideoTrack) {
          remoteVid = pub.track as VideoTrack;
          break;
        }
      }
    }
    VideoTrack? localVid;
    for (final pub in _room!.localParticipant?.videoTrackPublications ?? const []) {
      if (pub.track is VideoTrack) {
        localVid = pub.track as VideoTrack;
        break;
      }
    }
    setState(() {
      _remoteVideo = remoteVid;
      _localVideo = localVid;
    });
  }

  Future<void> _endCall() async {
    try {
      RingtoneService().stop();
    } catch (_) {}
    try {
      await _room?.disconnect();
      await _room?.dispose();
    } catch (_) {}
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    try {
      RingtoneService().stop();
    } catch (_) {}
    _room?.removeListener(_syncTracks);
    _room?.disconnect();
    _room?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xff060511),
      body: SafeArea(
        child: !_accepted
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('📞', style: TextStyle(fontSize: 64)),
                    const SizedBox(height: 16),
                    Text(
                      widget.callerName,
                      style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(_status, style: const TextStyle(color: Colors.white70, fontSize: 15)),
                    const SizedBox(height: 36),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FloatingActionButton.extended(
                          heroTag: 'decline',
                          backgroundColor: Colors.redAccent,
                          onPressed: _endCall,
                          icon: const Icon(Icons.call_end_rounded),
                          label: const Text('Decline'),
                        ),
                        const SizedBox(width: 24),
                        FloatingActionButton.extended(
                          heroTag: 'accept',
                          backgroundColor: const Color(0xff10b981),
                          onPressed: _acceptCall,
                          icon: Icon(widget.callMode == 'video' ? Icons.videocam_rounded : Icons.call_rounded),
                          label: const Text('Answer'),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            : Stack(
                children: [
                  Positioned.fill(
                    child: _remoteVideo != null
                        ? VideoTrackRenderer(_remoteVideo!)
                        : Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  widget.callMode == 'video' ? Icons.videocam_rounded : Icons.record_voice_over_rounded,
                                  size: 72,
                                  color: const Color(0xff38bdf8),
                                ),
                                const SizedBox(height: 14),
                                Text(widget.callerName, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 6),
                                Text(_status, style: const TextStyle(color: Colors.white70, fontSize: 14)),
                              ],
                            ),
                          ),
                  ),
                  if (_localVideo != null && !_camOff)
                    Positioned(
                      right: 16,
                      top: 16,
                      width: 110,
                      height: 150,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: VideoTrackRenderer(_localVideo!),
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 28,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FloatingActionButton(
                          heroTag: 'mic',
                          backgroundColor: _micMuted ? Colors.redAccent : const Color(0xff1e293b),
                          onPressed: () async {
                            final next = !_micMuted;
                            await _room?.localParticipant?.setMicrophoneEnabled(!next);
                            setState(() => _micMuted = next);
                          },
                          child: Icon(_micMuted ? Icons.mic_off : Icons.mic, color: Colors.white),
                        ),
                        if (widget.callMode == 'video') ...[
                          const SizedBox(width: 18),
                          FloatingActionButton(
                            heroTag: 'cam',
                            backgroundColor: _camOff ? Colors.redAccent : const Color(0xff1e293b),
                            onPressed: () async {
                              final next = !_camOff;
                              await _room?.localParticipant?.setCameraEnabled(!next);
                              setState(() => _camOff = next);
                            },
                            child: Icon(_camOff ? Icons.videocam_off : Icons.videocam, color: Colors.white),
                          ),
                        ],
                        const SizedBox(width: 18),
                        FloatingActionButton(
                          heroTag: 'end',
                          backgroundColor: Colors.red,
                          onPressed: _endCall,
                          child: const Icon(Icons.call_end_rounded, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
