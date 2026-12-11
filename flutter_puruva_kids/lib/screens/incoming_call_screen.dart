import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/premium_widgets.dart';
import '../widgets/voice_orb.dart';
import '../services/api_client.dart';
import '../services/ringtone_service.dart';
import '../services/ai_call_service.dart';
import 'calling_screen.dart';
import 'ai_calling_screen.dart';

class IncomingCallScreen extends StatefulWidget {
  final String? callId;
  final String callerUsername;
  final bool isAiCall;
  final Map<String, dynamic>? aiPersona;
  final String? aiLanguage;
  final String? aiGender;
  final String? aiTtsProvider;

  const IncomingCallScreen({
    super.key,
    this.callId,
    required this.callerUsername,
    this.isAiCall = false,
    this.aiPersona,
    this.aiLanguage,
    this.aiGender,
    this.aiTtsProvider,
  });

  @override
  State<IncomingCallScreen> createState() => _IncomingCallScreenState();
}

class _IncomingCallScreenState extends State<IncomingCallScreen> {
  bool isLoading = false;
  Timer? _vibrationTimer;

  @override
  void initState() {
    super.initState();
    // Stop any active background AI voice session so AI doesn't talk over the incoming call
    if (!widget.isAiCall) {
      AiCallService().disconnect();
    }
    // Play ringtone on device
    RingtoneService().playRingtone();

    // Pulse vibration every 1.6 seconds for real phone ring feel
    HapticFeedback.heavyImpact();
    _vibrationTimer = Timer.periodic(const Duration(milliseconds: 1600), (_) {
      HapticFeedback.heavyImpact();
    });
  }

  @override
  void dispose() {
    _vibrationTimer?.cancel();
    RingtoneService().stop();
    super.dispose();
  }

  void acceptCall() async {
    setState(() => isLoading = true);
    _vibrationTimer?.cancel();
    await RingtoneService().stop();

    if (widget.isAiCall) {
      try {
        final res = await AiCallService.startAiCall(
          personaId: widget.aiPersona?['id'] ?? 'persona_role_cab_booking',
          language: widget.aiLanguage ?? 'hinglish',
          gender: widget.aiGender ?? 'female',
          ttsProvider: widget.aiTtsProvider ?? 'edge',
        );

        final token = res['token'] as String;
        final liveKitUrl = res['liveKitUrl'] as String;
        final roomName = res['roomName'] as String;
        final callId = res['callId']?.toString();

        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => AiCallingScreen(
                callId: callId,
                token: token,
                liveKitUrl: liveKitUrl,
                roomName: roomName,
                persona: widget.aiPersona ?? {
                  'id': 'persona_role_cab_booking',
                  'name': widget.callerUsername,
                  'subtitle': 'Voice Assistant',
                  'icon': Icons.smart_toy_rounded,
                  'color': const Color(0xfff59e0b),
                },
                language: widget.aiLanguage ?? 'hinglish',
                gender: widget.aiGender ?? 'female',
              ),
            ),
          );
        }
      } catch (e) {
        setState(() => isLoading = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to accept AI call: $e')),
          );
          Navigator.pop(context);
        }
      }
      return;
    }

    try {
      final res = await ApiClient.post('/api/calls/${widget.callId}/accept', {});
      final liveKitUrl = res['liveKitUrl']?.toString();
      final hostToken = res['hostToken']?.toString();

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => CallingScreen(
              callId: widget.callId ?? '',
              username: widget.callerUsername,
              rate: 'Host call',
              isIncoming: true,
              hostToken: hostToken,
              liveKitUrl: liveKitUrl,
            ),
          ),
        );
      }
    } catch (e) {
      setState(() => isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to accept call: $e')),
        );
        Navigator.pop(context);
      }
    }
  }

  void rejectCall() async {
    setState(() => isLoading = true);
    _vibrationTimer?.cancel();
    await RingtoneService().stop();
    if (!widget.isAiCall && widget.callId != null) {
      try {
        await ApiClient.post('/api/calls/${widget.callId}/end', {});
      } catch (_) {}
    }
    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final personaColor = widget.aiPersona?['color'] as Color? ?? const Color(0xff7c3aed);
    final personaIcon = widget.aiPersona?['icon'] as IconData? ?? Icons.phone_in_talk_rounded;

    return PremiumScaffold(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              const VoiceOrb(size: 200),
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xff0d0c1d),
                  border: Border.all(color: personaColor, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: personaColor.withOpacity(0.5),
                      blurRadius: 20,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Icon(personaIcon, color: Colors.white, size: 44),
              ),
            ],
          ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: personaColor.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: personaColor.withOpacity(0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.ring_volume_rounded, color: Colors.greenAccent, size: 16),
                const SizedBox(width: 6),
                Text(
                  widget.isAiCall ? 'Incoming AI Voice Call' : 'Incoming Voice Call',
                  style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            widget.callerUsername,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            widget.isAiCall
                ? (widget.aiPersona?['subtitle'] as String? ?? 'Autonomous Live Voice Assistant')
                : 'P2P Encrypted Audio Call',
            style: const TextStyle(color: Colors.white60, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 50),
          if (isLoading)
            const CircularProgressIndicator(color: Colors.purpleAccent)
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Expanded(
                    child: PremiumButton(
                      text: 'Decline',
                      danger: true,
                      onTap: rejectCall,
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: PremiumButton(
                      text: 'Accept',
                      onTap: acceptCall,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
