import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

class RingtoneService {
  static final RingtoneService _instance = RingtoneService._internal();
  factory RingtoneService() => _instance;
  RingtoneService._internal();

  // Looping player for ringtone/ringback
  final AudioPlayer _loopPlayer = AudioPlayer();
  // One-shot player for beep events (connect/disconnect/reconnect)
  final AudioPlayer _beepPlayer = AudioPlayer();
  bool _isPlaying = false;

  /// Play ringtone on B's side (incoming call ring) — loops
  Future<void> playRingtone() async {
    if (_isPlaying) return;
    _isPlaying = true;
    try {
      await _loopPlayer.setReleaseMode(ReleaseMode.loop);
      await _loopPlayer.setVolume(1.0);
      await _loopPlayer.play(AssetSource('sounds/ringtone.mp3'));
      print('[Ringtone] Playing ringtone (incoming)');
    } catch (e) {
      print('[Ringtone] Error playing ringtone: $e');
      _isPlaying = false;
    }
  }

  /// Play ringback tone on A's side (outgoing — waiting for B) — loops
  Future<void> playRingback() async {
    if (_isPlaying) return;
    _isPlaying = true;
    try {
      await _loopPlayer.setReleaseMode(ReleaseMode.loop);
      await _loopPlayer.setVolume(1.0);
      await _loopPlayer.play(AssetSource('sounds/ringback.mp3'));
      print('[Ringtone] Playing ringback (outgoing)');
    } catch (e) {
      print('[Ringtone] Error playing ringback: $e');
      _isPlaying = false;
    }
  }

  /// Stop all looping ring tones
  Future<void> stop() async {
    if (!_isPlaying) return;
    _isPlaying = false;
    try {
      await _loopPlayer.stop();
      print('[Ringtone] Stopped');
    } catch (e) {
      print('[Ringtone] Error stopping: $e');
    }
  }

  /// Call connected confirmation — triggers crisp haptic vibration without stealing audio focus from VoIP
  Future<void> playConnectBeep() async {
    try {
      HapticFeedback.heavyImpact();
    } catch (_) {}
    print('[Ringtone] Call connect beep (haptic triggered, VoIP audio focus preserved)');
  }

  /// Three descending beeps — call disconnected (like classic landline)
  Future<void> playDisconnectBeep() async {
    try {
      await _beepPlayer.setReleaseMode(ReleaseMode.release);
      await _beepPlayer.setVolume(0.9);
      await _beepPlayer.play(AssetSource('sounds/call_disconnect.mp3'));
      print('[Ringtone] Call disconnect beep');
    } catch (e) {
      print('[Ringtone] Error playing disconnect beep: $e');
    }
  }

  /// Single ping — network reconnected
  Future<void> playReconnectBeep() async {
    try {
      await _beepPlayer.setReleaseMode(ReleaseMode.release);
      await _beepPlayer.setVolume(0.8);
      await _beepPlayer.play(AssetSource('sounds/call_reconnect.mp3'));
      print('[Ringtone] Call reconnect beep');
    } catch (e) {
      print('[Ringtone] Error playing reconnect beep: $e');
    }
  }

  void dispose() {
    _loopPlayer.dispose();
    _beepPlayer.dispose();
  }
}
