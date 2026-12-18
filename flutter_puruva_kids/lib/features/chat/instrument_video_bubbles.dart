import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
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
  final AudioPlayer _tonePlayer = AudioPlayer();

  @override
  void dispose() {
    _tonePlayer.dispose();
    super.dispose();
  }

  double _freqForPad(String label) {
    switch (label) {
      case 'Sa':
        return 261.63;
      case 'Re':
        return 293.66;
      case 'Ga':
        return 329.63;
      case 'Ma':
        return 349.23;
      case 'Pa':
        return 392.00;
      case 'Dha':
        return 440.00;
      case 'Ni':
        return 493.88;
      case '🥁 Bass':
        return 85.0;
      case '🪘 Snare':
        return 185.0;
      case '🎶 Tom':
        return 130.0;
      case '✨ Cymbal':
        return 680.0;
      case '🦁 Roar!':
        return 110.0;
      case '🐘 Trumpet!':
        return 523.25;
      case '🐦 Chirp!':
        return 880.0;
      case '🐶 Woof!':
        return 220.0;
      default:
        return 330.0;
    }
  }

  Uint8List _buildWavTone(double freqHz, {int durationMs = 260}) {
    const sampleRate = 16000;
    final numSamples = (sampleRate * durationMs) ~/ 1000;
    final dataSize = numSamples * 2;
    final bytes = ByteData(44 + dataSize);

    // RIFF header
    bytes.setUint32(0, 0x52494646, Endian.big); // "RIFF"
    bytes.setUint32(4, 36 + dataSize, Endian.little);
    bytes.setUint32(8, 0x57415645, Endian.big); // "WAVE"
    bytes.setUint32(12, 0x666D7420, Endian.big); // "fmt "
    bytes.setUint32(16, 16, Endian.little); // PCM
    bytes.setUint16(20, 1, Endian.little); // Linear PCM
    bytes.setUint16(22, 1, Endian.little); // Mono
    bytes.setUint32(24, sampleRate, Endian.little);
    bytes.setUint32(28, sampleRate * 2, Endian.little);
    bytes.setUint16(32, 2, Endian.little);
    bytes.setUint16(34, 16, Endian.little);
    bytes.setUint32(36, 0x64617461, Endian.big); // "data"
    bytes.setUint32(40, dataSize, Endian.little);

    for (var i = 0; i < numSamples; i++) {
      final t = i / sampleRate;
      final env = exp(-4.5 * t);
      final sample = (sin(2 * pi * freqHz * t) * env * 22000).round().clamp(-32767, 32767);
      bytes.setInt16(44 + i * 2, sample, Endian.little);
    }
    return bytes.buffer.asUint8List();
  }

  Future<void> _playTone(String label) async {
    try {
      final wav = _buildWavTone(_freqForPad(label));
      await _tonePlayer.stop();
      await _tonePlayer.play(BytesSource(wav));
    } catch (_) {
      widget.onPlayNote(label);
    }
  }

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
            _playTone(label);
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
  late VideoPlayerController _controller;
  bool _initialized = false;
  bool _hasError = false;
  String _errorMessage = '';
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  void _initController() {
    _initialized = false;
    _hasError = false;
    _errorMessage = '';
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl));
    _controller.addListener(_onTick);
    _controller.initialize().then((_) {
      if (!mounted) return;
      setState(() => _initialized = true);
    }).catchError((Object err) {
      if (!mounted) return;
      setState(() {
        _hasError = true;
        _errorMessage = err.toString();
      });
    });
  }

  void _onTick() {
    if (!mounted) return;
    final val = _controller.value;
    if (val.hasError && !_hasError) {
      setState(() {
        _hasError = true;
        _errorMessage = val.errorDescription ?? 'Video load failed';
      });
      return;
    }
    if (!_initialized || _completed) return;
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
    if (_hasError) {
      return Container(
        height: 160,
        padding: const EdgeInsets.all(14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF0D1117),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.redAccent.withOpacity(0.45)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.videocam_off_rounded, color: Colors.orangeAccent, size: 30),
            const SizedBox(height: 6),
            Text(
              'Video load nahi ho paya (${_errorMessage.split('\n').first})',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                _controller.removeListener(_onTick);
                _controller.dispose();
                setState(_initController);
              },
              icon: const Icon(Icons.refresh_rounded, size: 16, color: Color(0xFF58A6FF)),
              label: const Text('Retry', style: TextStyle(color: Color(0xFF58A6FF))),
            ),
          ],
        ),
      );
    }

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

    final safeAspect = (_controller.value.aspectRatio.isFinite && _controller.value.aspectRatio > 0.2)
        ? _controller.value.aspectRatio
        : (16 / 9);

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: safeAspect,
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
