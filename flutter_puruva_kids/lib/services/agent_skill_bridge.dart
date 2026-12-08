import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// AgentSkillBridge — Flutter side of the Agent SkillLayer HTTP bridge.
///
/// When a kids call is active, the agent starts a local HTTP server
/// (127.0.0.1:<port>) and broadcasts the port via a LiveKit data channel
/// message of type "godot_event_port".
///
/// This service:
///   1. Receives the port from the data channel message
///   2. Forwards Godot events to POST /api/godot-event
///   3. Forwards child voice intents to POST /api/intent
///   4. Returns the SkillResponse (speech + action + emotion) to caller
///
/// Used by GodotAdventureScreen to relay events from Godot → Agent → Godot.
class AgentSkillBridge {
  AgentSkillBridge._();
  static final AgentSkillBridge instance = AgentSkillBridge._();

  int? _agentPort;
  final _portController = StreamController<int>.broadcast();

  // ── Port Discovery ─────────────────────────────────────────────────────────

  /// Call this when a LiveKit data channel message of type "godot_event_port"
  /// is received from the room.
  void onPortBroadcast(Map<String, dynamic> packet) {
    final port = packet['port'] as int?;
    if (port != null && port > 0) {
      _agentPort = port;
      _portController.add(port);
      debugPrint('[AgentSkillBridge] Agent port discovered: $port');
    }
  }

  /// Waits up to [timeout] for the agent port to be broadcast.
  Future<bool> waitForPort({Duration timeout = const Duration(seconds: 10)}) async {
    if (_agentPort != null) return true;
    try {
      await _portController.stream.first.timeout(timeout);
      return true;
    } catch (_) {
      return false;
    }
  }

  String get _baseUrl => 'http://127.0.0.1:$_agentPort';

  bool get isReady => _agentPort != null;

  // ── Send Godot Event → Agent Skill ─────────────────────────────────────────

  /// Sends a structured Godot event to the agent's SkillLayer.
  /// Returns the SkillResponse {speech, action, emotion, reward} or null on error.
  Future<Map<String, dynamic>?> sendGodotEvent(Map<String, dynamic> event) async {
    if (_agentPort == null) return null;
    try {
      final resp = await http
          .post(
            Uri.parse('$_baseUrl/api/godot-event'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode(event),
          )
          .timeout(const Duration(seconds: 3));
      if (resp.statusCode == 200) {
        return json.decode(resp.body) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('[AgentSkillBridge] sendGodotEvent error: $e');
    }
    return null;
  }

  // ── Send Intent (Voice Input in Adventure Mode) ────────────────────────────

  /// Routes child voice text through the agent SkillRouter.
  /// Use when Godot is active and the standard LiveKit pipeline is bypassed.
  Future<Map<String, dynamic>?> sendIntent({
    required String text,
    String? intent,
  }) async {
    if (_agentPort == null) return null;
    try {
      final body = {'text': text, if (intent != null) 'intent': intent};
      final resp = await http
          .post(
            Uri.parse('$_baseUrl/api/intent'),
            headers: {'Content-Type': 'application/json'},
            body: json.encode(body),
          )
          .timeout(const Duration(seconds: 4));
      if (resp.statusCode == 200) {
        return json.decode(resp.body) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint('[AgentSkillBridge] sendIntent error: $e');
    }
    return null;
  }

  // ── Health Check ───────────────────────────────────────────────────────────

  Future<bool> healthCheck() async {
    if (_agentPort == null) return false;
    try {
      final resp = await http
          .get(Uri.parse('$_baseUrl/health'))
          .timeout(const Duration(seconds: 2));
      return resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  void reset() {
    _agentPort = null;
  }

  void dispose() {
    _portController.close();
  }
}
