import 'package:flutter/material.dart';

class VoiceOrb extends StatefulWidget {
  final double size;
  const VoiceOrb({super.key, required this.size});

  @override
  State<VoiceOrb> createState() => _VoiceOrbState();
}

class _VoiceOrbState extends State<VoiceOrb> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController c;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (TickerMode.of(context)) {
      if (!c.isAnimating) c.repeat(reverse: true);
    } else {
      c.stop();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && TickerMode.of(context)) {
      if (!c.isAnimating) c.repeat(reverse: true);
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      c.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      child: RepaintBoundary(
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(colors: [Colors.cyanAccent, Colors.purpleAccent, Colors.pinkAccent]),
            boxShadow: [BoxShadow(color: Colors.purpleAccent.withOpacity(.4), blurRadius: 22, spreadRadius: 2)],
          ),
          child: const Icon(Icons.mic_rounded, size: 74, color: Colors.white),
        ),
      ),
      builder: (_, child) => Transform.scale(
        scale: 1 + c.value * .08,
        child: child,
      ),
    );
  }
}
