import 'dart:async';
import 'package:flutter/material.dart';

/// Auto 3-second countdown banner before launching the next suggested activity.
class CountdownNextActivity extends StatefulWidget {
  final String nextTitle;
  final VoidCallback onComplete;
  final VoidCallback onCancel;

  const CountdownNextActivity({
    super.key,
    required this.nextTitle,
    required this.onComplete,
    required this.onCancel,
  });

  @override
  State<CountdownNextActivity> createState() => _CountdownNextActivityState();
}

class _CountdownNextActivityState extends State<CountdownNextActivity> {
  int _seconds = 3;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_seconds <= 1) {
        t.cancel();
        widget.onComplete();
      } else {
        setState(() => _seconds--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF312E81),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF6366F1)),
      ),
      child: Row(
        children: [
          const Icon(Icons.timer_rounded, color: Color(0xFFFACC15), size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Next: ${widget.nextTitle} in $_seconds...',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            onPressed: () {
              _timer?.cancel();
              widget.onCancel();
            },
            child: const Text('Skip', style: TextStyle(color: Color(0xFFA5B4FC), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
