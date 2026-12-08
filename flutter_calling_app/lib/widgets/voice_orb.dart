import 'package:flutter/material.dart';

class VoiceOrb extends StatefulWidget {
  final double size;
  const VoiceOrb({super.key, required this.size});

  @override
  State<VoiceOrb> createState() => _VoiceOrbState();
}

class _VoiceOrbState extends State<VoiceOrb> with SingleTickerProviderStateMixin {
  late AnimationController c;

  @override
  void initState() {
    super.initState();
    c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: c,
      builder: (_, __) => Transform.scale(
        scale: 1 + c.value * .08,
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(colors: [Colors.cyanAccent, Colors.purpleAccent, Colors.pinkAccent]),
            boxShadow: [BoxShadow(color: Colors.purpleAccent.withOpacity(.5), blurRadius: 60, spreadRadius: 8)],
          ),
          child: const Icon(Icons.mic_rounded, size: 74, color: Colors.white),
        ),
      ),
    );
  }
}
