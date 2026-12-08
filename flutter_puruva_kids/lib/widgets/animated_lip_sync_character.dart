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
                                  width: 18,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      colors: [
                                        const Color(0xfffb7185).withOpacity(0.38),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                ),
                                SizedBox(width: widget.size * 0.32),
                                Container(
                                  width: 18,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      colors: [
                                        const Color(0xfffb7185).withOpacity(0.38),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                        // Overlay Animated Mouth (Dynamic Lip-Sync, neatly scaled to match character face)
                        if (widget.isAiSpeaking)
                          Positioned(
                            top: widget.size * (charName.contains('kairi') ? 0.58 : (charName.contains('tray') ? 0.55 : 0.56)),
                            child: _buildLipSyncMouth(charName, color),
                          ),

                        // Overlay Blinking Eyes Lid (delicate lash line matching character eye height)
                        if (_blinkController.value > 0.05)
                          Positioned(
                            top: widget.size * (charName.contains('puruva') ? 0.335 : (charName.contains('tray') ? 0.33 : 0.34)),
                            child: _buildBlinkingLids(charName),
                          ),
                      ],
                    ),
                  ),

                  // High-Tech Wireless AI Headphones & Boom Mic Overlay (Centered on character head & ears)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _HeadphonesPainter(
                          size: widget.size,
                          themeColor: color,
                          audioLevel: widget.audioLevel,
                          isAiSpeaking: widget.isAiSpeaking,
                        ),
                      ),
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
              ],
            ),
          ),
        ),
      );
    },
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
            width: 24 + (3 * openFactor),
            height: 8 + (4 * openFactor),
            decoration: BoxDecoration(
              color: const Color(0xffbe185d),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xfff472b6).withOpacity(0.8), width: 0.9),
            ),
            child: Center(
              child: Container(
                width: 12,
                height: 1.8,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.95),
                  borderRadius: BorderRadius.circular(1.0),
                ),
              ),
            ),
          );
        case 1: // Vowel opening ('Namaste', 'Aao', 'Seekhein')
          return Container(
            width: 22 + (3 * openFactor),
            height: 11 + (5 * openFactor),
            decoration: BoxDecoration(
              color: const Color(0xff9d174d),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: const Color(0xfff472b6).withOpacity(0.8), width: 0.9),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 14,
                  height: 2.2,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(1.5)),
                  ),
                ),
                Container(
                  width: 11,
                  height: 3.5,
                  decoration: const BoxDecoration(
                    color: Color(0xfffb7185),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
                  ),
                ),
              ],
            ),
          );
        case 2: // Round 'O'
        default:
          return Container(
            width: 16 + (3 * openFactor),
            height: 14 + (3 * openFactor),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xffbe185d),
              border: Border.all(color: const Color(0xfff472b6).withOpacity(0.8), width: 0.9),
            ),
          );
      }
    }

    // 2. KAIRI: Adorable 6yo Girl (Soft natural rosy lips with teeth & tongue visemes)
    if (charName.contains('kairi')) {
      switch (_visemeIndex) {
        case 0: // Speaking Smile ('ee', 'ss')
          return Container(
            width: 22 + (3 * openFactor),
            height: 8 + (4 * openFactor),
            decoration: BoxDecoration(
              color: const Color(0xffdb2777),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xfff472b6), width: 0.9),
            ),
            child: Center(
              child: Container(
                width: 12,
                height: 1.8,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.95),
                  borderRadius: BorderRadius.circular(1.0),
                ),
              ),
            ),
          );
        case 1: // Open Vowel ('Aa', 'La')
          return Container(
            width: 21 + (3 * openFactor),
            height: 11 + (5 * openFactor),
            decoration: BoxDecoration(
              color: const Color(0xff9d174d),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: const Color(0xfff472b6), width: 0.9),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 13,
                  height: 2.2,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(1.5)),
                  ),
                ),
                Container(
                  width: 10,
                  height: 3.5,
                  decoration: const BoxDecoration(
                    color: Color(0xfffb7185),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
                  ),
                ),
              ],
            ),
          );
        case 2: // Round 'O'
        default:
          return Container(
            width: 15 + (3 * openFactor),
            height: 13 + (3 * openFactor),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xffbe185d),
              border: Border.all(color: const Color(0xfff472b6), width: 0.9),
            ),
          );
      }
    }

    // 3. TRAY: Smart 7yo Explorer Boy (Clean boy lips with energetic speech morph)
    switch (_visemeIndex) {
      case 0: // Enthusiastic Smile ('Hey', 'Yes')
        return Container(
          width: 24 + (3 * openFactor),
          height: 8 + (4 * openFactor),
          decoration: BoxDecoration(
            color: const Color(0xff991b1b),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xfffca5a5), width: 0.9),
          ),
          child: Center(
            child: Container(
              width: 13,
              height: 2.0,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.95),
                borderRadius: BorderRadius.circular(1.0),
              ),
            ),
          ),
        );
      case 1: // Wide Open ('Science', 'Space', 'Dinosaur')
        return Container(
          width: 22 + (3 * openFactor),
          height: 11 + (5 * openFactor),
          decoration: BoxDecoration(
            color: const Color(0xff7f1d1d),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: const Color(0xfffca5a5), width: 0.9),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 14,
                height: 2.2,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(1.5)),
                ),
              ),
              Container(
                width: 11,
                height: 3.5,
                decoration: const BoxDecoration(
                  color: Color(0xfff87171),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
                ),
              ),
            ],
          ),
        );
      case 2: // Round 'O' ('Look!', 'Rocket')
      default:
        return Container(
          width: 16 + (3 * openFactor),
          height: 14 + (3 * openFactor),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xff991b1b),
            border: Border.all(color: const Color(0xfffca5a5), width: 0.9),
          ),
        );
    }
  }

  /// Natural Character-Tailored Eye Blinking (Small, delicate & proportional)
  Widget _buildBlinkingLids(String charName) {
    final h = (7.0 * _blinkController.value).clamp(0.0, 7.0);
    if (h < 0.8) return const SizedBox.shrink();

    // 1. Puruva: Warm Indian Lady Eyelids with Delicate Lashes
    if (charName.contains('puruva')) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 21,
            height: h,
            decoration: BoxDecoration(
              color: const Color(0xffd4a373).withOpacity(0.95),
              borderRadius: BorderRadius.circular(6),
              border: const Border(bottom: BorderSide(color: Color(0xff2b1810), width: 1.3)),
            ),
          ),
          const SizedBox(width: 14),
          Container(
            width: 21,
            height: h,
            decoration: BoxDecoration(
              color: const Color(0xffd4a373).withOpacity(0.95),
              borderRadius: BorderRadius.circular(6),
              border: const Border(bottom: BorderSide(color: Color(0xff2b1810), width: 1.3)),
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
            width: 22,
            height: h,
            decoration: BoxDecoration(
              color: const Color(0xffdeb887).withOpacity(0.95),
              borderRadius: BorderRadius.circular(6),
              border: const Border(bottom: BorderSide(color: Color(0xff451a03), width: 1.3)),
            ),
          ),
          const SizedBox(width: 22),
          Container(
            width: 22,
            height: h,
            decoration: BoxDecoration(
              color: const Color(0xffdeb887).withOpacity(0.95),
              borderRadius: BorderRadius.circular(6),
              border: const Border(bottom: BorderSide(color: Color(0xff451a03), width: 1.3)),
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
          width: 22,
          height: h,
          decoration: BoxDecoration(
            color: const Color(0xffd2a679).withOpacity(0.95),
            borderRadius: BorderRadius.circular(6),
            border: const Border(bottom: BorderSide(color: Color(0xff291e14), width: 1.3)),
          ),
        ),
        const SizedBox(width: 22),
        Container(
          width: 22,
          height: h,
          decoration: BoxDecoration(
            color: const Color(0xffd2a679).withOpacity(0.95),
            borderRadius: BorderRadius.circular(6),
            border: const Border(bottom: BorderSide(color: Color(0xff291e14), width: 1.3)),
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
    final blinkFactor = _blinkController.value; // 0.0 = fully open, 1.0 = fully closed
    final eyeHeight = (32.0 * (1.0 - blinkFactor)).clamp(3.0, 32.0);

    return Container(
      width: 28,
      height: eyeHeight,
      decoration: BoxDecoration(
        color: blinkFactor > 0.8 ? const Color(0xff291e14) : Colors.white,
        borderRadius: BorderRadius.circular(blinkFactor > 0.8 ? 2 : 16),
      ),
      child: blinkFactor > 0.7
          ? const SizedBox.shrink()
          : Center(
              child: Container(
                width: 18,
                height: (22.0 * (1.0 - blinkFactor)).clamp(2.0, 22.0),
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

/// CustomPainter that renders stylish, futuristic wireless gaming/AI headphones
/// clamped to the character's head with glowing earcups and a boom microphone.
class _HeadphonesPainter extends CustomPainter {
  final double size;
  final Color themeColor;
  final double audioLevel;
  final bool isAiSpeaking;

  _HeadphonesPainter({
    required this.size,
    required this.themeColor,
    required this.audioLevel,
    required this.isAiSpeaking,
  });

  @override
  void paint(Canvas canvas, Size canvasSize) {
    // Shift headphone placement to the right side to match character's angled head & visible ear
    final shiftX = size * 0.07;

    // 1. Headband Arch (curved over the character's head, shifted right)
    final bandPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * 0.055
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xff1e1b4b);

    final bandGlowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * 0.020
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        colors: [
          themeColor.withOpacity(0.9),
          Colors.cyanAccent,
          themeColor.withOpacity(0.9),
        ],
      ).createShader(Rect.fromLTWH(shiftX, 0, size, size * 0.4));

    final bandPath = Path();
    bandPath.moveTo(size * 0.13 + shiftX, size * 0.46);
    bandPath.cubicTo(
      size * 0.13 + shiftX,
      size * 0.03,
      size * 0.87 + shiftX,
      size * 0.03,
      size * 0.87 + shiftX,
      size * 0.46,
    );

    // Draw outer dark headband + glowing cyber neon stripe
    canvas.drawPath(bandPath, bandPaint);
    canvas.drawPath(bandPath, bandGlowPaint);

    // Headband Top Cushion Grip
    final cushionPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * 0.032
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xff0f0e1f);
    final cushionPath = Path();
    cushionPath.moveTo(size * 0.35 + shiftX, size * 0.048);
    cushionPath.cubicTo(
      size * 0.42 + shiftX,
      size * 0.032,
      size * 0.58 + shiftX,
      size * 0.032,
      size * 0.65 + shiftX,
      size * 0.048,
    );
    canvas.drawPath(cushionPath, cushionPaint);

    // 2. Earcups (Shifted to right to snugly match character head position)
    final earcupW = size * 0.13;
    final earcupH = size * 0.28;
    final pulseScale = 1.0 + (isAiSpeaking ? (0.10 * audioLevel.clamp(0.0, 1.0)) : 0.0);

    // Left Earcup
    _drawEarcup(
      canvas: canvas,
      center: Offset(size * 0.13 + shiftX, size * 0.48),
      width: earcupW,
      height: earcupH,
      pulseScale: pulseScale,
      isLeft: true,
    );

    // Right Earcup - positioned on character's visible right ear
    _drawEarcup(
      canvas: canvas,
      center: Offset(size * 0.87 + shiftX, size * 0.48),
      width: earcupW,
      height: earcupH,
      pulseScale: pulseScale,
      isLeft: false,
    );

    // 3. Microphone Boom (positioned on right side, curving from right ear towards mouth)
    final boomPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xff2d2b45);

    final boomPath = Path();
    boomPath.moveTo(size * 0.86 + shiftX, size * 0.54);
    boomPath.cubicTo(
      size * 0.85 + shiftX,
      size * 0.66,
      size * 0.74 + (shiftX * 0.5),
      size * 0.68,
      size * 0.62 + (shiftX * 0.4),
      size * 0.62,
    );
    canvas.drawPath(boomPath, boomPaint);

    // Mic Capsule at right side of mouth
    final micCenter = Offset(size * 0.62 + (shiftX * 0.4), size * 0.62);
    final micBodyPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = const Color(0xff181433);
    canvas.drawCircle(micCenter, size * 0.034, micBodyPaint);

    // Mic LED Indicator Tip
    final ledColor = isAiSpeaking
        ? const Color(0xffec4899)
        : const Color(0xff10b981);
    final ledGlow = Paint()
      ..style = PaintingStyle.fill
      ..color = ledColor.withOpacity(0.6)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawCircle(micCenter, size * 0.024, ledGlow);

    final ledDot = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.white;
    canvas.drawCircle(micCenter, size * 0.012, ledDot);
  }

  void _drawEarcup({
    required Canvas canvas,
    required Offset center,
    required double width,
    required double height,
    required double pulseScale,
    required bool isLeft,
  }) {
    final rect = Rect.fromCenter(center: center, width: width, height: height);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(width * 0.45));

    // Outer Glow Shadow
    final glowPaint = Paint()
      ..color = themeColor.withOpacity(isAiSpeaking ? 0.6 : 0.25)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, isAiSpeaking ? 16 : 8);
    canvas.drawRRect(rrect, glowPaint);

    // Outer Cushion (Leather texture)
    final cushionPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = const Color(0xff120e26);
    canvas.drawRRect(rrect, cushionPaint);

    // Metallic Rim
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = const Color(0xff4338ca).withOpacity(0.8);
    canvas.drawRRect(rrect, rimPaint);

    // Inner Glowing Core Disc
    final innerR = (width * 0.32 * pulseScale).clamp(4.0, width * 0.48);
    final innerCenter = center;

    final discPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          themeColor.withOpacity(0.9),
          themeColor.withOpacity(0.3),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: innerCenter, radius: innerR));
    canvas.drawCircle(innerCenter, innerR, discPaint);

    // Center metallic logo pip
    final pipPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.white.withOpacity(0.9);
    canvas.drawCircle(innerCenter, 2.5, pipPaint);
  }

  @override
  bool shouldRepaint(covariant _HeadphonesPainter oldDelegate) {
    return oldDelegate.audioLevel != audioLevel ||
        oldDelegate.isAiSpeaking != isAiSpeaking ||
        oldDelegate.themeColor != themeColor ||
        oldDelegate.size != size;
  }
}
