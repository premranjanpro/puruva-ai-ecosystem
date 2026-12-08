import 'dart:math';
import 'package:flutter/material.dart';

class FloatingGreetingItem {
  final String id;
  final String emoji;
  final String sender;
  final String label;
  final double startX; // 0.1 to 0.9 screen width fraction

  FloatingGreetingItem({
    required this.id,
    required this.emoji,
    required this.sender,
    required this.label,
    required this.startX,
  });
}

class FloatingGreetingOverlay extends StatefulWidget {
  final Stream<FloatingGreetingItem> greetingStream;

  const FloatingGreetingOverlay({
    super.key,
    required this.greetingStream,
  });

  @override
  State<FloatingGreetingOverlay> createState() => _FloatingGreetingOverlayState();
}

class _FloatingGreetingOverlayState extends State<FloatingGreetingOverlay> {
  final List<FloatingGreetingItem> _activeItems = [];

  @override
  void initState() {
    super.initState();
    widget.greetingStream.listen((item) {
      if (!mounted) return;
      setState(() {
        _activeItems.add(item);
      });
    });
  }

  void _removeItem(String id) {
    if (!mounted) return;
    setState(() {
      _activeItems.removeWhere((item) => item.id == id);
    });
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: true,
      child: Stack(
        children: _activeItems.map((item) {
          return _FloatingBubble(
            key: ValueKey(item.id),
            item: item,
            onComplete: () => _removeItem(item.id),
          );
        }).toList(),
      ),
    );
  }
}

class _FloatingBubble extends StatefulWidget {
  final FloatingGreetingItem item;
  final VoidCallback onComplete;

  const _FloatingBubble({
    super.key,
    required this.item,
    required this.onComplete,
  });

  @override
  State<_FloatingBubble> createState() => _FloatingBubbleState();
}

class _FloatingBubbleState extends State<_FloatingBubble>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _translateY;
  late Animation<double> _opacity;
  late Animation<double> _scale;
  late double _wobbleOffset;

  @override
  void initState() {
    super.initState();
    _wobbleOffset = (Random().nextDouble() - 0.5) * 40.0;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );

    _translateY = Tween<double>(begin: 0.0, end: -350.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
      ),
    );

    _opacity = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: 1.0), weight: 15),
      TweenSequenceItem(tween: ConstantTween<double>(1.0), weight: 55),
      TweenSequenceItem(tween: Tween<double>(begin: 1.0, end: 0.0), weight: 30),
    ]).animate(_controller);

    _scale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 0.3, end: 1.15), weight: 20),
      TweenSequenceItem(tween: Tween<double>(begin: 1.15, end: 1.0), weight: 15),
      TweenSequenceItem(tween: ConstantTween<double>(1.0), weight: 65),
    ]).animate(_controller);

    _controller.forward().then((_) {
      if (mounted) {
        widget.onComplete();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final leftPos = size.width * widget.item.startX + _wobbleOffset;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Positioned(
          bottom: 180 - _translateY.value,
          left: leftPos.clamp(16.0, size.width - 160.0),
          child: Opacity(
            opacity: _opacity.value.clamp(0.0, 1.0),
            child: Transform.scale(
              scale: _scale.value,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.purple.shade700.withOpacity(0.85),
                      Colors.indigo.shade800.withOpacity(0.85),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withOpacity(0.25), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.purpleAccent.withOpacity(0.35),
                      blurRadius: 16,
                      spreadRadius: 2,
                    )
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.item.emoji,
                      style: const TextStyle(fontSize: 24),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.item.sender,
                          style: TextStyle(
                            color: Colors.amberAccent.shade100,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          widget.item.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
