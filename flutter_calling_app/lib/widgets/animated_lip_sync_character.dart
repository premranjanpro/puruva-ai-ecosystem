import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Animated Lip-Syncing AI Character Avatar for Kids Calls.
/// Features:
/// 1. Real-time lip syncing (mouth morphs dynamically when isAiSpeaking == true, snaps shut on barge-in).
/// 2. Natural eye blinking (periodic blink every 3.5s).
/// 3. Idle breathing / gentle floating sinusoidal motion.
/// 4. Dynamic character themes (Puruva 🌸, Kairi 🎈, Tray 🚀).
class AnimatedLipSyncCharacter extends StatefulWidget {
  final bool isAiSpeaking;
  final double audioLevel;
  final Map<String, dynamic>? character;
  final Color themeColor;
  final double size;
  final String emotion;

  const AnimatedLipSyncCharacter({
    super.key,
    required this.isAiSpeaking,
    this.audioLevel = 0.0,
    this.character,
    this.themeColor = const Color(0xffec4899),
    this.size = 200,
    this.emotion = 'neutral',
  });

  @override
  State<AnimatedLipSyncCharacter> createState() => _AnimatedLipSyncCharacterState();
}

class _AnimatedLipSyncCharacterState extends State<AnimatedLipSyncCharacter>
    with TickerProviderStateMixin {
  late AnimationController _idleFloatController;
  late AnimationController _mouthController;
  late AnimationController _blinkController;
  Timer? _blinkTimer;
  int _visemeIndex = 0;

  @override
  void initState() {
    super.initState();

    // 1. Idle breathing / floating controller (gentle 2.5s loop)
    _idleFloatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);

    // 2. Lip-sync mouth oscillation controller (rapid 180ms cycles when speaking)
    _mouthController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          if (widget.isAiSpeaking) {
            setState(() {
              _visemeIndex = (_visemeIndex + 1) % 4;
            });
            _mouthController.reverse();
          }
        } else if (status == AnimationStatus.dismissed) {
          if (widget.isAiSpeaking) {
            _mouthController.forward();
          }
        }
      });

    // 3. Eye blinking controller (quick 150ms blink)
    _blinkController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
    );

    _startBlinkTimer();
  }

  void _startBlinkTimer() {
    _blinkTimer?.cancel();
    // Natural human blink every 3 to 4.5 seconds
    _blinkTimer = Timer.periodic(const Duration(milliseconds: 3600), (t) {
      if (!mounted) return;
      _blinkController.forward().then((_) {
        if (mounted) _blinkController.reverse();
      });
    });
  }

  @override
  void didUpdateWidget(covariant AnimatedLipSyncCharacter oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.isAiSpeaking && !oldWidget.isAiSpeaking) {
      // AI started speaking: trigger lip-sync oscillation
      _mouthController.forward(from: 0.0);
    } else if (!widget.isAiSpeaking && oldWidget.isAiSpeaking) {
      // Child interrupted (barge-in): snap mouth shut instantly
      _mouthController.stop();
      _mouthController.reset();
      setState(() => _visemeIndex = 0);
    }
  }

  @override
  void dispose() {
    _idleFloatController.dispose();
    _mouthController.dispose();
    _blinkController.dispose();
    _blinkTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final charData = widget.character ?? {};
    final charName = (charData['name']?.toString() ?? 'Puruva').toLowerCase();
    final roleBadge = charData['role_badge']?.toString() ?? 'SENIOR AI 🤖🌸';
    final avatarUrl = charData['avatar_url']?.toString() ?? '';
    final color = widget.themeColor;

    // Resolve local bundled asset for instant offline loading
    String assetPath = charData['avatar_asset']?.toString() ?? '';
    if (assetPath.isEmpty) {
      if (charName.contains('kairi')) {
        assetPath = 'assets/characters/kairi_girl.png';
      } else if (charName.contains('tray')) {
        assetPath = 'assets/characters/tray_boy.png';
      } else {
        assetPath = 'assets/characters/puruva_senior_ai.png';
      }
    }

    return AnimatedBuilder(
      animation: Listenable.merge([_idleFloatController, _mouthController, _blinkController]),
      builder: (context, child) {
        // Dynamic Emotion Head Tilt & Bounce
        double tiltAngle = 0.0;
        if (widget.emotion == 'curious') {
          tiltAngle = 0.068; // Inquisitive, attentive head tilt!
        } else if (widget.emotion == 'celebrating') {
          tiltAngle = math.sin(_idleFloatController.value * math.pi * 2) * 0.045;
        }

        // Idle floating + celebrating excited bounce
        final floatOffset = math.sin(_idleFloatController.value * math.pi) * 6.0 +
            (widget.emotion == 'celebrating' ? math.sin(_idleFloatController.value * math.pi * 4) * 6.0 : 0.0);
        final scale = 1.0 + (widget.isAiSpeaking ? 0.04 : 0.02) * math.sin(_idleFloatController.value * math.pi) +
            (widget.emotion == 'celebrating' ? 0.03 : 0.0);

        return Transform.translate(
          offset: Offset(0, floatOffset),
          child: Transform.rotate(
            angle: tiltAngle,
            child: Transform.scale(
              scale: scale,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  // Outer Pulsing Neon Glow Ring
                  Container(
                    width: widget.size + 40,
                    height: widget.size + 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: color.withOpacity(widget.isAiSpeaking ? 0.55 : 0.22),
                          blurRadius: widget.isAiSpeaking ? 48 : 24,
                          spreadRadius: widget.isAiSpeaking ? 10 : 4,
                        ),
                      ],
                    ),
                  ),

                  // Character Head Frame
                  Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xff181433),
                      border: Border.all(
                        color: widget.isAiSpeaking ? color : color.withOpacity(0.5),
                        width: widget.isAiSpeaking ? 4.0 : 2.5,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Base Character Image (Local asset fallback to vector)
                        Image.asset(
                          assetPath,
                          width: widget.size,
                          height: widget.size,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => avatarUrl.startsWith('http')
                              ? Image.network(
                                  avatarUrl,
                                  width: widget.size,
                                  height: widget.size,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => _buildVectorCharacterFace(color),
                                )
                              : _buildVectorCharacterFace(color),
                        ),

                        // Dynamic Rosy Blush Cheeks (Happy / Celebrating Emotion)
                        if (widget.emotion == 'happy' || widget.emotion == 'celebrating')
                          Positioned(
                            top: widget.size * 0.51,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 26,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      colors: [
                                        const Color(0xfffb7185).withOpacity(0.42),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                ),
                                SizedBox(width: widget.size * 0.36),
                                Container(
                                  width: 26,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      colors: [
                                        const Color(0xfffb7185).withOpacity(0.42),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // Overlay Animated Mouth (Dynamic Lip-Sync, only renders when AI speaks)
                        if (widget.isAiSpeaking)
                          Positioned(
                            top: widget.size * (charName.contains('kairi') ? 0.56 : (charName.contains('tray') ? 0.53 : 0.54)),
                            child: _buildLipSyncMouth(charName, color),
                          ),

                        // Overlay Blinking Eyes Lid
                        if (_blinkController.value > 0.05)
                          Positioned(
                            top: widget.size * (charName.contains('puruva') ? 0.40 : (charName.contains('tray') ? 0.39 : 0.41)),
                            child: _buildBlinkingLids(charName),
                          ),
                      ],
                    ),
                  ),

                  // Celebration Sparkles Over Head
                  if (widget.emotion == 'celebrating') ...[
                    Positioned(
                      top: -12,
                      right: 12,
                      child: Text('✨', style: TextStyle(fontSize: 22, shadows: [Shadow(color: color, blurRadius: 8)])),
                    ),
                    Positioned(
                      top: -8,
                      left: 14,
                      child: Text('⭐', style: TextStyle(fontSize: 18, shadows: [Shadow(color: color, blurRadius: 8)])),
                    ),
                  ],

                // Speaking Soundwave indicator below avatar
                if (widget.isAiSpeaking)
                  Positioned(
                    bottom: -18,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [color, color.withOpacity(0.8)]),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(color: color.withOpacity(0.6), blurRadius: 10, offset: const Offset(0, 2)),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildMiniWaveBar(0.4),
                          const SizedBox(width: 3),
                          _buildMiniWaveBar(0.9),
                          const SizedBox(width: 3),
                          _buildMiniWaveBar(0.6),
                          const SizedBox(width: 3),
                          _buildMiniWaveBar(1.0),
                          const SizedBox(width: 3),
                          _buildMiniWaveBar(0.5),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
  }

  Widget _buildMiniWaveBar(double maxH) {
    final h = (8.0 + (12.0 * maxH * _mouthController.value)).clamp(6.0, 20.0);
    return Container(
      width: 3,
      height: h,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  /// Expressive Character-Tailored Lip-Sync Mouth Morphing
  Widget _buildLipSyncMouth(String charName, Color themeColor) {
    if (!widget.isAiSpeaking) {
      // When silent or listening, show character's natural photorealistic 3D smile from image!
      return const SizedBox.shrink();
    }

    final openFactor = (_mouthController.value * 0.7 + widget.audioLevel * 0.3).clamp(0.0, 1.0);

    // 1. PURUVA: Puruva AI (Friendly, warm educator with expressive feminine rose lips)
    if (charName.contains('puruva')) {
      switch (_visemeIndex) {
        case 0: // Gentle smile speech
          return Container(
            width: 40 + (4 * openFactor),
            height: 13 + (7 * openFactor),
            decoration: BoxDecoration(
              color: const Color(0xffbe185d),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xfff472b6).withOpacity(0.8), width: 1.2),
            ),
            child: Center(
              child: Container(
                width: 20,
                height: 3,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.95),
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
            ),
          );
        case 1: // Vowel opening ('Namaste', 'Aao', 'Seekhein')
          return Container(
            width: 38 + (5 * openFactor),
            height: 17 + (10 * openFactor),
            decoration: BoxDecoration(
              color: const Color(0xff9d174d),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xfff472b6).withOpacity(0.8), width: 1.2),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 24,
                  height: 3.5,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(2)),
                  ),
                ),
                Container(
                  width: 18,
                  height: 5.5,
                  decoration: const BoxDecoration(
                    color: Color(0xfffb7185),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
                  ),
                ),
              ],
            ),
          );
        case 2: // Round 'O'
        default:
          return Container(
            width: 26 + (5 * openFactor),
            height: 20 + (5 * openFactor),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xffbe185d),
              border: Border.all(color: const Color(0xfff472b6).withOpacity(0.8), width: 1.2),
            ),
          );
      }
    }

    // 2. KAIRI: Adorable 6yo Girl (Soft natural rosy lips with teeth & tongue visemes)
    if (charName.contains('kairi')) {
      switch (_visemeIndex) {
        case 0: // Speaking Smile ('ee', 'ss')
          return Container(
            width: 38 + (4 * openFactor),
            height: 14 + (8 * openFactor),
            decoration: BoxDecoration(
              color: const Color(0xffdb2777),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xfff472b6), width: 1.2),
            ),
            child: Center(
              child: Container(
                width: 20,
                height: 3,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.95),
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
            ),
          );
        case 1: // Open Vowel ('Aa', 'La')
          return Container(
            width: 36 + (6 * openFactor),
            height: 18 + (12 * openFactor),
            decoration: BoxDecoration(
              color: const Color(0xff9d174d),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xfff472b6), width: 1.2),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 22,
                  height: 3.5,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(2)),
                  ),
                ),
                Container(
                  width: 16,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xfffb7185),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
                  ),
                ),
              ],
            ),
          );
        case 2: // Round 'O'
        default:
          return Container(
            width: 28 + (6 * openFactor),
            height: 22 + (6 * openFactor),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xffbe185d),
              border: Border.all(color: const Color(0xfff472b6), width: 1.2),
            ),
          );
      }
    }

    // 3. TRAY: Smart 7yo Explorer Boy (Clean boy lips with energetic speech morph)
    switch (_visemeIndex) {
      case 0: // Enthusiastic Smile ('Hey', 'Yes')
        return Container(
          width: 40 + (4 * openFactor),
          height: 14 + (8 * openFactor),
          decoration: BoxDecoration(
            color: const Color(0xff991b1b),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xfffca5a5), width: 1.2),
          ),
          child: Center(
            child: Container(
              width: 22,
              height: 3.5,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.95),
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
          ),
        );
      case 1: // Wide Open ('Science', 'Space', 'Dinosaur')
        return Container(
          width: 38 + (6 * openFactor),
          height: 18 + (12 * openFactor),
          decoration: BoxDecoration(
            color: const Color(0xff7f1d1d),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xfffca5a5), width: 1.2),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 24,
                height: 3.5,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(2)),
                ),
              ),
              Container(
                width: 18,
                height: 6,
                decoration: const BoxDecoration(
                  color: Color(0xfff87171),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
                ),
              ),
            ],
          ),
        );
      case 2: // Round 'O' ('Look!', 'Rocket')
      default:
        return Container(
          width: 28 + (6 * openFactor),
          height: 22 + (6 * openFactor),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xff991b1b),
            border: Border.all(color: const Color(0xfffca5a5), width: 1.2),
          ),
        );
    }
  }

  /// Natural Character-Tailored Eye Blinking
  Widget _buildBlinkingLids(String charName) {
    final h = (18.0 * _blinkController.value).clamp(0.0, 18.0);
    if (h < 1.0) return const SizedBox.shrink();

    // 1. Puruva: Warm Indian Lady Eyelids with Delicate Lashes
    if (charName.contains('puruva')) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: h,
            decoration: BoxDecoration(
              color: const Color(0xffd4a373).withOpacity(0.95),
              borderRadius: BorderRadius.circular(10),
              border: const Border(bottom: BorderSide(color: Color(0xff2b1810), width: 2.2)),
            ),
          ),
          const SizedBox(width: 30),
          Container(
            width: 38,
            height: h,
            decoration: BoxDecoration(
              color: const Color(0xffd4a373).withOpacity(0.95),
              borderRadius: BorderRadius.circular(10),
              border: const Border(bottom: BorderSide(color: Color(0xff2b1810), width: 2.2)),
            ),
          ),
        ],
      );
    }

    // 2. Kairi: Warm Girl Eyelids with Lashes
    if (charName.contains('kairi')) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: h,
            decoration: BoxDecoration(
              color: const Color(0xffdeb887).withOpacity(0.95),
              borderRadius: BorderRadius.circular(10),
              border: const Border(bottom: BorderSide(color: Color(0xff451a03), width: 2.2)),
            ),
          ),
          const SizedBox(width: 30),
          Container(
            width: 38,
            height: h,
            decoration: BoxDecoration(
              color: const Color(0xffdeb887).withOpacity(0.95),
              borderRadius: BorderRadius.circular(10),
              border: const Border(bottom: BorderSide(color: Color(0xff451a03), width: 2.2)),
            ),
          ),
        ],
      );
    }

    // 3. Tray: Warm Boy Eyelids with Natural Lash Line
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 38,
          height: h,
          decoration: BoxDecoration(
            color: const Color(0xffd2a679).withOpacity(0.95),
            borderRadius: BorderRadius.circular(10),
            border: const Border(bottom: BorderSide(color: Color(0xff291e14), width: 2.2)),
          ),
        ),
        const SizedBox(width: 30),
        Container(
          width: 38,
          height: h,
          decoration: BoxDecoration(
            color: const Color(0xffd2a679).withOpacity(0.95),
            borderRadius: BorderRadius.circular(10),
            border: const Border(bottom: BorderSide(color: Color(0xff291e14), width: 2.2)),
          ),
        ),
      ],
    );
  }

  /// Fallback expressive vector face if image network is delayed
  Widget _buildVectorCharacterFace(Color themeColor) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            const Color(0xfffed7aa),
            const Color(0xfffdba74),
          ],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Cute Hair style fringe
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: widget.size * 0.35,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xff451a03),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(100)),
              ),
            ),
          ),
          // Cheerful Big Eyes
          Positioned(
            top: widget.size * 0.36,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildCartoonEye(),
                const SizedBox(width: 36),
                _buildCartoonEye(),
              ],
            ),
          ),
          // Rosy Pink Cheeks
          Positioned(
            top: widget.size * 0.50,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 24, height: 12, decoration: BoxDecoration(color: Colors.pink.shade300.withOpacity(0.6), shape: BoxShape.circle)),
                const SizedBox(width: 60),
                Container(width: 24, height: 12, decoration: BoxDecoration(color: Colors.pink.shade300.withOpacity(0.6), shape: BoxShape.circle)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCartoonEye() {
    return Container(
      width: 28,
      height: 32,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Container(
          width: 18,
          height: 22,
          decoration: const BoxDecoration(
            color: Color(0xff1e1b4b),
            shape: BoxShape.circle,
          ),
          child: Align(
            alignment: const Alignment(-0.4, -0.4),
            child: Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
