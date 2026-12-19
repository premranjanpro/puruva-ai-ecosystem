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
    final color = widget.themeColor;
    final staticGlowAndBg = RepaintBoundary(
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: widget.size + 40,
            height: widget.size + 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(widget.isAiSpeaking ? 0.4 : 0.18),
                  blurRadius: widget.isAiSpeaking ? 24 : 12,
                  spreadRadius: widget.isAiSpeaking ? 4 : 2,
                ),
              ],
            ),
          ),
          Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  color.withOpacity(0.24),
                  const Color(0xff181433),
                ],
              ),
              border: Border.all(
                color: widget.isAiSpeaking ? color : color.withOpacity(0.55),
                width: widget.isAiSpeaking ? 4.0 : 2.5,
              ),
            ),
          ),
        ],
      ),
    );

    final staticHeadphones = RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: IgnorePointer(
          child: CustomPaint(
            size: Size(widget.size, widget.size),
            painter: _HeadphonesPainter(
              size: widget.size,
              themeColor: color,
              audioLevel: widget.audioLevel,
              isAiSpeaking: widget.isAiSpeaking,
            ),
          ),
        ),
      ),
    );

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([_idleFloatController, _mouthController, _blinkController]),
        child: staticGlowAndBg,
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
                    if (child != null) child,

                    // Unified Synchronized Character Face (Eyes, Viseme Mouth, Cheeks)
                    ClipOval(
                      child: SizedBox(
                        width: widget.size,
                        height: widget.size,
                        child: CustomPaint(
                          size: Size(widget.size, widget.size),
                          painter: _PuruvaSynchronizedAvatarPainter(
                            charName: charName,
                            themeColor: color,
                            emotion: widget.emotion,
                            isAiSpeaking: widget.isAiSpeaking,
                            mouthOpen: widget.isAiSpeaking
                                ? (_mouthController.value * 0.65 + widget.audioLevel * 0.35).clamp(0.0, 1.0)
                                : 0.0,
                            visemeIndex: _visemeIndex,
                            blinkAmount: _blinkController.value,
                            idlePhase: _idleFloatController.value,
                          ),
                        ),
                      ),
                    ),

                    staticHeadphones,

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
    // Centered symmetrically around the synchronized character head & ears
    const shiftX = 0.0;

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
    bandPath.moveTo(size * 0.16 + shiftX, size * 0.48);
    bandPath.cubicTo(
      size * 0.16 + shiftX,
      size * 0.11,
      size * 0.84 + shiftX,
      size * 0.11,
      size * 0.84 + shiftX,
      size * 0.48,
    );

    // Draw outer dark headband + glowing cyber neon stripe
    canvas.drawPath(bandPath, bandPaint);
    canvas.drawPath(bandPath, bandGlowPaint);

    // Headband Top Cushion Grip
    final cushionPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size * 0.030
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xff0f0e1f);
    final cushionPath = Path();
    cushionPath.moveTo(size * 0.36 + shiftX, size * 0.195);
    cushionPath.cubicTo(
      size * 0.43 + shiftX,
      size * 0.180,
      size * 0.57 + shiftX,
      size * 0.180,
      size * 0.64 + shiftX,
      size * 0.195,
    );
    canvas.drawPath(cushionPath, cushionPaint);

    // 2. Earcups (Snugly clamped to avatar ears at x=0.19/0.81, y=0.49)
    final earcupW = size * 0.115;
    final earcupH = size * 0.24;
    final pulseScale = 1.0 + (isAiSpeaking ? (0.10 * audioLevel.clamp(0.0, 1.0)) : 0.0);

    // Left Earcup
    _drawEarcup(
      canvas: canvas,
      center: Offset(size * 0.16 + shiftX, size * 0.49),
      width: earcupW,
      height: earcupH,
      pulseScale: pulseScale,
      isLeft: true,
    );

    // Right Earcup
    _drawEarcup(
      canvas: canvas,
      center: Offset(size * 0.84 + shiftX, size * 0.49),
      width: earcupW,
      height: earcupH,
      pulseScale: pulseScale,
      isLeft: false,
    );

    // 3. Microphone Boom (curving cleanly from right earcup to lower-right mouth corner)
    final boomPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xff2d2b45);

    final micCenter = Offset(size * 0.59 + (shiftX * 0.4), size * 0.665);
    final boomPath = Path();
    boomPath.moveTo(size * 0.82 + shiftX, size * 0.55);
    boomPath.cubicTo(
      size * 0.81 + shiftX,
      size * 0.67,
      size * 0.71 + (shiftX * 0.5),
      size * 0.695,
      micCenter.dx,
      micCenter.dy,
    );
    canvas.drawPath(boomPath, boomPaint);

    // Subtle Mic Capsule beside mouth corner
    final micBodyPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = const Color(0xff181433);
    canvas.drawCircle(micCenter, size * 0.022, micBodyPaint);

    // Mic LED Indicator Tip
    final ledColor = isAiSpeaking
        ? const Color(0xffec4899)
        : const Color(0xff10b981);
    final ledGlow = Paint()
      ..style = PaintingStyle.fill
      ..color = ledColor.withOpacity(0.55)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(micCenter, size * 0.016, ledGlow);

    final ledDot = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.white;
    canvas.drawCircle(micCenter, size * 0.008, ledDot);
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

/// Synchronized layered AI Character Painter (Hair, Face, Blinking Eyes, 4-Viseme Mouth, Cheeks)
/// Drawn in one unified coordinate system so lip-sync, eye-blink & headphones align at every size.
class _PuruvaSynchronizedAvatarPainter extends CustomPainter {
  final String charName;
  final Color themeColor;
  final String emotion;
  final bool isAiSpeaking;
  final double mouthOpen;
  final int visemeIndex;
  final double blinkAmount;
  final double idlePhase;

  _PuruvaSynchronizedAvatarPainter({
    required this.charName,
    required this.themeColor,
    required this.emotion,
    required this.isAiSpeaking,
    required this.mouthOpen,
    required this.visemeIndex,
    required this.blinkAmount,
    required this.idlePhase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final cy = h * 0.52;

    final isTray = charName.contains('tray');
    final isKairi = charName.contains('kairi');

    final hairColor = isTray
        ? const Color(0xff1e293b)
        : (isKairi ? const Color(0xff3b1d5e) : const Color(0xff231338));
    final skinColor = const Color(0xffffdfc4);
    final skinShadow = const Color(0xfff4c3a0);
    final outfitColor = isTray
        ? const Color(0xff2563eb)
        : (isKairi ? const Color(0xfff59e0b) : themeColor);

    // 1. Shoulders / Collar
    final shirtPaint = Paint()..color = outfitColor;
    final shirtPath = Path()
      ..moveTo(w * 0.14, h * 1.05)
      ..quadraticBezierTo(cx, h * 0.72, w * 0.86, h * 1.05)
      ..close();
    canvas.drawPath(shirtPath, shirtPaint);

    // 2. Back Hair (for Puruva / Kairi)
    final hairPaint = Paint()..color = hairColor;
    if (!isTray) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, h * 0.50), width: w * 0.72, height: h * 0.74),
        hairPaint,
      );
    }

    // 3. Neck
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, h * 0.77), width: w * 0.18, height: h * 0.18),
        Radius.circular(w * 0.07),
      ),
      Paint()..color = skinShadow,
    );

    // 4. Ears (aligned with HeadphonesPainter earcups at x=0.14 & 0.86, y=0.48)
    for (final ex in [w * 0.19, w * 0.81]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(ex, h * 0.49), width: w * 0.10, height: h * 0.14),
        Paint()..color = skinShadow,
      );
    }

    // 5. Face Base
    final faceRect = Rect.fromCenter(center: Offset(cx, cy), width: w * 0.62, height: h * 0.60);
    canvas.drawOval(faceRect, Paint()..color = skinColor);

    // 6. Top Hair / Bangs
    final bangsPath = Path()
      ..moveTo(w * 0.19, h * 0.45)
      ..cubicTo(w * 0.19, h * 0.16, w * 0.81, h * 0.16, w * 0.81, h * 0.45)
      ..quadraticBezierTo(w * 0.66, h * 0.28, cx, h * 0.34)
      ..quadraticBezierTo(w * 0.34, h * 0.28, w * 0.19, h * 0.45)
      ..close();
    canvas.drawPath(bangsPath, hairPaint);

    // 7. Rosy Blush Cheeks
    final blushAlpha = (emotion == 'happy' || emotion == 'celebrating') ? 0.55 : 0.30;
    final blushPaint = Paint()..color = const Color(0xfffb7185).withOpacity(blushAlpha);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.31, h * 0.57), width: w * 0.10, height: h * 0.055), blushPaint);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.69, h * 0.57), width: w * 0.10, height: h * 0.055), blushPaint);

    // 8. Eyes + Eyebrows + Synchronized Blinking
    final eyeY = h * 0.46;
    final eyeOpenFactor = (1.0 - blinkAmount).clamp(0.08, 1.0);
    final browOffset = (emotion == 'curious' || emotion == 'celebrating') ? -h * 0.018 : 0.0;
    final browPaint = Paint()
      ..color = hairColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.022
      ..strokeCap = StrokeCap.round;

    for (final isLeft in [true, false]) {
      final eyeX = isLeft ? w * 0.38 : w * 0.62;
      // Eyebrow
      canvas.drawArc(
        Rect.fromCenter(center: Offset(eyeX, h * 0.38 + browOffset), width: w * 0.11, height: h * 0.04),
        math.pi * 1.1,
        math.pi * 0.8,
        false,
        browPaint,
      );

      if (eyeOpenFactor <= 0.22) {
        // Closed curved eyelash blink
        canvas.drawArc(
          Rect.fromCenter(center: Offset(eyeX, eyeY), width: w * 0.11, height: h * 0.04),
          0.1,
          math.pi - 0.2,
          false,
          browPaint,
        );
      } else {
        // Sclera
        final eyeH = h * 0.11 * eyeOpenFactor;
        canvas.drawOval(
          Rect.fromCenter(center: Offset(eyeX, eyeY), width: w * 0.11, height: eyeH),
          Paint()..color = Colors.white,
        );
        // Iris & Pupil
        final gazeShift = (idlePhase - 0.5) * w * 0.012;
        canvas.drawCircle(
          Offset(eyeX + gazeShift, eyeY),
          w * 0.036,
          Paint()..color = isTray ? const Color(0xff1e40af) : const Color(0xff311042),
        );
        // Catchlight glint
        canvas.drawCircle(
          Offset(eyeX + gazeShift - w * 0.012, eyeY - h * 0.016),
          w * 0.013,
          Paint()..color = Colors.white,
        );
      }
    }

    // 9. Cute Nose
    canvas.drawArc(
      Rect.fromCenter(center: Offset(cx, h * 0.54), width: w * 0.045, height: h * 0.03),
      0.15,
      math.pi - 0.3,
      false,
      Paint()
        ..color = skinShadow
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.016
        ..strokeCap = StrokeCap.round,
    );

    // 10. Synchronized Lip-Sync Mouth (Driven by audioLevel + visemeIndex)
    final mouthCenter = Offset(cx, h * 0.64);
    final lipColor = isTray ? const Color(0xffb91c1c) : const Color(0xffdb2777);

    if (!isAiSpeaking || mouthOpen < 0.08) {
      // Friendly natural smile
      canvas.drawArc(
        Rect.fromCenter(center: mouthCenter, width: w * 0.14, height: h * 0.07),
        0.15,
        math.pi - 0.3,
        false,
        Paint()
          ..color = lipColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.024
          ..strokeCap = StrokeCap.round,
      );
    } else if (visemeIndex == 2) {
      // Round 'O'
      final r = w * (0.045 + 0.022 * mouthOpen);
      canvas.drawCircle(mouthCenter, r, Paint()..color = const Color(0xff831843));
      canvas.drawCircle(
        mouthCenter,
        r,
        Paint()
          ..color = lipColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.018,
      );
    } else {
      // Open speaking smile with teeth & tongue
      final mw = w * (0.13 + 0.03 * mouthOpen);
      final mh = h * (0.045 + 0.055 * mouthOpen);
      final mouthRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: mouthCenter, width: mw, height: mh),
        Radius.circular(mh * 0.48),
      );
      canvas.save();
      canvas.clipRRect(mouthRect);
      canvas.drawRRect(mouthRect, Paint()..color = const Color(0xff831843));
      // Upper teeth
      canvas.drawRect(
        Rect.fromLTWH(mouthCenter.dx - mw * 0.4, mouthCenter.dy - mh * 0.5, mw * 0.8, mh * 0.32),
        Paint()..color = Colors.white,
      );
      // Tongue
      canvas.drawOval(
        Rect.fromCenter(center: Offset(mouthCenter.dx, mouthCenter.dy + mh * 0.35), width: mw * 0.55, height: mh * 0.45),
        Paint()..color = const Color(0xfffb7185),
      );
      canvas.restore();
      canvas.drawRRect(
        mouthRect,
        Paint()
          ..color = lipColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.016,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PuruvaSynchronizedAvatarPainter oldDelegate) {
    return oldDelegate.mouthOpen != mouthOpen ||
        oldDelegate.visemeIndex != visemeIndex ||
        oldDelegate.blinkAmount != blinkAmount ||
        oldDelegate.isAiSpeaking != isAiSpeaking ||
        oldDelegate.emotion != emotion ||
        oldDelegate.themeColor != themeColor ||
        oldDelegate.idlePhase != idlePhase;
  }
}
