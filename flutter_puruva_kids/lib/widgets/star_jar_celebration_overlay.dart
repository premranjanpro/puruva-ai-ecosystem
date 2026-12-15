import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Controller to trigger star jar animations and full-screen confetti bursts.
class StarCelebrationController extends ChangeNotifier {
  int totalStars = 0;
  bool isCelebrating = false;
  int lastStarsEarned = 0;

  StarCelebrationController() {
    loadSavedStars();
  }

  Future<void> loadSavedStars() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getInt('kids_total_stars');
      if (saved != null && saved > totalStars) {
        totalStars = saved;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _persistStars(int val) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('kids_total_stars', val);
    } catch (_) {}
  }

  void triggerReward({int starsEarned = 1, int? newTotal}) {
    lastStarsEarned = starsEarned;
    totalStars = newTotal ?? (totalStars + starsEarned);
    _persistStars(totalStars);
    isCelebrating = true;
    notifyListeners();

    try {
      HapticFeedback.mediumImpact();
    } catch (_) {}

    // Auto reset celebration after 2.8 seconds
    Future.delayed(const Duration(milliseconds: 2800), () {
      isCelebrating = false;
      notifyListeners();
    });
  }
}

/// Floating Star Jar Widget showing current stars collected by child.
class StarJarWidget extends StatefulWidget {
  final int starCount;
  final VoidCallback? onTap;

  const StarJarWidget({
    super.key,
    required this.starCount,
    this.onTap,
  });

  @override
  State<StarJarWidget> createState() => _StarJarWidgetState();
}

class _StarJarWidgetState extends State<StarJarWidget> with SingleTickerProviderStateMixin {
  late AnimationController _bounceController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.25).chain(CurveTween(curve: Curves.easeOutBack)), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.25, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 50),
    ]).animate(_bounceController);
  }

  @override
  void didUpdateWidget(covariant StarJarWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.starCount > oldWidget.starCount) {
      _bounceController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _bounceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scaleAnimation,
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xff2d1a4c), Color(0xff1f1338)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xfffacc15).withOpacity(0.5), width: 1.0),
            boxShadow: [
              BoxShadow(
                color: const Color(0xfffacc15).withOpacity(0.2),
                blurRadius: 6,
                spreadRadius: 0.5,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('⭐', style: TextStyle(fontSize: 11)),
              const SizedBox(width: 3),
              Text(
                '${widget.starCount}',
                style: const TextStyle(
                  color: Color(0xfffef08a),
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  letterSpacing: 0.2,
                  shadows: [
                    Shadow(color: Color(0xffeab308), blurRadius: 4),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-Screen Flying Stars & Confetti Overlay
class StarCelebrationOverlay extends StatefulWidget {
  final StarCelebrationController controller;

  const StarCelebrationOverlay({super.key, required this.controller});

  @override
  State<StarCelebrationOverlay> createState() => _StarCelebrationOverlayState();
}

class _StarCelebrationOverlayState extends State<StarCelebrationOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  final List<_ConfettiParticle> _particles = [];
  final math.Random _random = math.Random();

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..addListener(() {
        if (mounted && widget.controller.isCelebrating) {
          setState(() {
            for (var p in _particles) {
              p.update();
            }
          });
        }
      });

    widget.controller.addListener(_handleCelebrationChange);
  }

  void _handleCelebrationChange() {
    if (widget.controller.isCelebrating) {
      _spawnParticles();
      _animController.forward(from: 0.0);
    }
  }

  void _spawnParticles() {
    _particles.clear();
    final colors = [
      const Color(0xfffacc15), // Gold
      const Color(0xffec4899), // Pink
      const Color(0xff06b6d4), // Cyan
      const Color(0xffa855f7), // Purple
      const Color(0xff22c55e), // Green
      const Color(0xfff97316), // Orange
      Colors.white,
    ];

    for (int i = 0; i < 48; i++) {
      _particles.add(
        _ConfettiParticle(
          x: 0.5 + (_random.nextDouble() - 0.5) * 0.4,
          y: 0.45 + (_random.nextDouble() - 0.5) * 0.2,
          vx: (_random.nextDouble() - 0.5) * 0.035,
          vy: -0.025 - (_random.nextDouble() * 0.035),
          gravity: 0.0012 + (_random.nextDouble() * 0.0008),
          color: colors[_random.nextInt(colors.length)],
          size: 6.0 + _random.nextDouble() * 7.0,
          rotation: _random.nextDouble() * math.pi * 2,
          rotationSpeed: (_random.nextDouble() - 0.5) * 0.25,
          isStar: _random.nextBool(),
        ),
      );
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleCelebrationChange);
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.controller.isCelebrating && _animController.isCompleted) {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _animController,
        builder: (context, child) {
          final opacity = (1.0 - (_animController.value * 0.9)).clamp(0.0, 1.0);
          return Opacity(
            opacity: opacity,
            child: CustomPaint(
              size: Size.infinite,
              painter: _ConfettiPainter(particles: _particles),
            ),
          );
        },
      ),
    );
  }
}

class _ConfettiParticle {
  double x;
  double y;
  double vx;
  double vy;
  double gravity;
  Color color;
  double size;
  double rotation;
  double rotationSpeed;
  bool isStar;

  _ConfettiParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.gravity,
    required this.color,
    required this.size,
    required this.rotation,
    required this.rotationSpeed,
    required this.isStar,
  });

  void update() {
    x += vx;
    y += vy;
    vy += gravity;
    rotation += rotationSpeed;
  }
}

class _ConfettiPainter extends CustomPainter {
  final List<_ConfettiParticle> particles;

  _ConfettiPainter({required this.particles});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    for (var p in particles) {
      final px = p.x * size.width;
      final py = p.y * size.height;

      paint.color = p.color;

      canvas.save();
      canvas.translate(px, py);
      canvas.rotate(p.rotation);

      if (p.isStar) {
        // Draw miniature 5-point Star
        final path = Path();
        const numPoints = 5;
        final outerR = p.size;
        final innerR = p.size * 0.45;
        for (int i = 0; i < numPoints * 2; i++) {
          final r = (i % 2 == 0) ? outerR : innerR;
          final angle = (i * math.pi / numPoints) - (math.pi / 2);
          final dx = r * math.cos(angle);
          final dy = r * math.sin(angle);
          if (i == 0) {
            path.moveTo(dx, dy);
          } else {
            path.lineTo(dx, dy);
          }
        }
        path.close();
        canvas.drawPath(path, paint);
      } else {
        // Draw confetti ribbon rectangle
        final rect = Rect.fromCenter(center: Offset.zero, width: p.size * 1.5, height: p.size * 0.6);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2)), paint);
      }

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) => true;
}
