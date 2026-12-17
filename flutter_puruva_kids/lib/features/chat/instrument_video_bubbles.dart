import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

class InstrumentPadBubble extends StatefulWidget {
  final Map<String, dynamic> item;
  final void Function(String noteLabel) onPlayNote;

  const InstrumentPadBubble({
    super.key,
    required this.item,
    required this.onPlayNote,
  });

  @override
  State<InstrumentPadBubble> createState() => _InstrumentPadBubbleState();
}

class _InstrumentPadBubbleState extends State<InstrumentPadBubble> {
  String? _activePad;

  List<(String, Color)> get _pads {
    final id = (widget.item['id'] ?? '').toString();
    if (id.contains('drum')) {
      return const [
        ('🥁 Bass', Color(0xFFEF476F)),
        ('🪘 Snare', Color(0xFFFFD166)),
        ('🎶 Tom', Color(0xFF06D6A0)),
        ('✨ Cymbal', Color(0xFF118AB2)),
      ];
    }
    if (id.contains('animal')) {
      return const [
        ('🦁 Roar!', Color(0xFFF77F00)),
        ('🐘 Trumpet!', Color(0xFF4CC9F0)),
        ('🐦 Chirp!', Color(0xFF80ED99)),
        ('🐶 Woof!', Color(0xFF9D4EDD)),
      ];
    }
    return const [
      ('Sa', Color(0xFFEF476F)),
      ('Re', Color(0xFFF78C6B)),
      ('Ga', Color(0xFFFFD166)),
      ('Ma', Color(0xFF06D6A0)),
      ('Pa', Color(0xFF118AB2)),
      ('Dha', Color(0xFF4361EE)),
      ('Ni', Color(0xFF7209B7)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _pads.map((pad) {
        final (label, color) = pad;
        final isActive = _activePad == label;
        return GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            setState(() => _activePad = label);
            widget.onPlayNote(label);
            Future.delayed(const Duration(milliseconds: 220), () {
              if (mounted && _activePad == label) {
                setState(() => _activePad = null);
              }
            });
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isActive ? Colors.white : color,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.45),
                  blurRadius: isActive ? 12 : 4,
                ),
              ],
            ),
            child: Text(
              label,
              style: TextStyle(
                color: isActive ? Colors.black : Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class VideoPlayerBubble extends StatefulWidget {
  final String videoUrl;
  final VoidCallback onVideoStarted;
  final VoidCallback onVideoCompleted;

  const VideoPlayerBubble({
    super.key,
    required this.videoUrl,
    required this.onVideoStarted,
    required this.onVideoCompleted,
  });

  @override
  State<VideoPlayerBubble> createState() => _VideoPlayerBubbleState();
}

class _VideoPlayerBubbleState extends State<VideoPlayerBubble> {
  late final VideoPlayerController _controller;
  bool _initialized = false;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl))
      ..initialize().then((_) {
        if (!mounted) return;
        setState(() => _initialized = true);
      });
    _controller.addListener(_onTick);
  }

  void _onTick() {
    if (!_initialized || _completed) return;
    final val = _controller.value;
    if (val.duration > Duration.zero && val.position >= val.duration) {
      _completed = true;
      widget.onVideoCompleted();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTick);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) {
      return Container(
        height: 160,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF0D1117),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const CircularProgressIndicator(),
      );
    }

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: _controller.value.aspectRatio,
            child: VideoPlayer(_controller),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            IconButton(
              icon: Icon(
                _controller.value.isPlaying
                    ? Icons.pause_circle_filled
                    : Icons.play_circle_filled,
                color: const Color(0xFF58A6FF),
                size: 34,
              ),
              onPressed: () {
                if (_controller.value.isPlaying) {
                  _controller.pause();
                } else {
                  widget.onVideoStarted();
                  _controller.play();
                }
                setState(() {});
              },
            ),
            Expanded(
              child: VideoProgressIndicator(
                _controller,
                allowScrubbing: true,
                colors: const VideoProgressColors(
                  playedColor: Color(0xFF58A6FF),
                  backgroundColor: Color(0xFF30363D),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
