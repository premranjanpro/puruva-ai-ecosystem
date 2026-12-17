import 'dart:math';
import 'package:flutter/material.dart';

class FireworksCelebrationOverlay extends StatefulWidget {
  final int starsAwarded;
  final VoidCallback? onCompleted;

  const FireworksCelebrationOverlay({
    super.key,
    required this.starsAwarded,
    this.onCompleted,
  });

  @override
  State<FireworksCelebrationOverlay> createState() =>
      _FireworksCelebrationOverlayState();
}

class _FireworksCelebrationOverlayState
    extends State<FireworksCelebrationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    );
    final rng = Random();
    const colors = [
      Color(0xFFFFD166),
      Color(0xFF06D6A0),
      Color(0xFF4CC9F0),
      Color(0xFFFF4D6D),
      Color(0xFFB5179E),
      Color(0xFFFFFFFF),
    ];
    _particles = List.generate(48, (i) {
      final angle = (i / 48.0) * 2 * pi + (rng.nextDouble() - 0.5) * 0.25;
      final speed = 75.0 + rng.nextDouble() * 145.0;
      return _Particle(
        angle: angle,
        speed: speed,
        radius: 2.8 + rng.nextDouble() * 3.8,
        color: colors[i % colors.length],
        originOffset: Offset(
          (rng.nextDouble() - 0.5) * 60,
          (rng.nextDouble() - 0.5) * 40,
        ),
      );
    });
    _controller.forward().then((_) {
      if (mounted) widget.onCompleted?.call();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          final pillOpacity = t < 0.2
              ? (t / 0.2)
              : (t > 0.75 ? ((1.0 - t) / 0.25).clamp(0.0, 1.0) : 1.0);
          final pillOffsetY = -40.0 * Curves.easeOut.transform(t);

          return Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _FireworksPainter(
                    progress: t,
                    particles: _particles,
                  ),
                ),
              ),
              if (widget.starsAwarded > 0)
                Transform.translate(
                  offset: Offset(0, pillOffsetY),
                  child: Opacity(
                    opacity: pillOpacity,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFFB703), Color(0xFFFB8500)],
                        ),
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFFB703).withOpacity(0.55),
                            blurRadius: 18,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Colors.white,
                            size: 24,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '+${widget.starsAwarded} Stars!',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Particle {
  final double angle;
  final double speed;
  final double radius;
  final Color color;
  final Offset originOffset;

  _Particle({
    required this.angle,
    required this.speed,
    required this.radius,
    required this.color,
    required this.originOffset,
  });
}

class _FireworksPainter extends CustomPainter {
  final double progress;
  final List<_Particle> particles;

  _FireworksPainter({required this.progress, required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.45);
    final eased = Curves.easeOutCubic.transform(progress);
    final alpha = (1.0 - Curves.easeIn.transform(progress)).clamp(0.0, 1.0);
    final gravity = 58.0 * progress * progress;

    for (final p in particles) {
      final dx = cos(p.angle) * p.speed * eased;
      final dy = sin(p.angle) * p.speed * eased + gravity;
      final pos = center + p.originOffset + Offset(dx, dy);

      final paint = Paint()
        ..color = p.color.withOpacity(alpha)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(pos, p.radius * (1.0 - 0.35 * progress), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _FireworksPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
