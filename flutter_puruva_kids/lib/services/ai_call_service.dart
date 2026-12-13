import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api_client.dart';

class AiCallService {
  /// Check whether AI Calling feature is enabled for the current user by the admin
  static Future<bool> checkAiVisibility() async {
    try {
      final uri = Uri.parse('${ApiClient.baseUrl}/api/ai/visibility');
      final res = await http.get(uri, headers: ApiClient.headers).timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return data['isVisible'] == true;
      }
    } catch (e) {
      print('[AiCallService] Error checking visibility: $e');
    }
    // Default to true if check fails or server offline to prevent blocking
    return true;
  }

  /// Fetch available personas catalog and language/gender options from hello_api
  static Future<Map<String, dynamic>?> fetchOptions() async {
    try {
      final uri = Uri.parse('${ApiClient.baseUrl}/api/ai/options');
      final res = await http.get(uri, headers: ApiClient.headers).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (e) {
      print('[AiCallService] Error fetching AI options: $e');
    }
    return null;
  }

  /// Request LiveKit JWT Token and Room connection details from hello_api
  static Future<Map<String, dynamic>> startAiCall({
    required String personaId,
    required String language,
    required String gender,
    String? ttsProvider,
    String? pitch,
    String? rate,
  }) async {
    final uri = Uri.parse('${ApiClient.baseUrl}/api/ai/calls/start');

    final payload = {
      'PersonaId': personaId,
      'Language': language,
      'Gender': gender,
      if (ttsProvider != null) 'TtsProvider': ttsProvider,
      if (pitch != null) 'Pitch': pitch,
      if (rate != null) 'Rate': rate,
    };

    final response = await http.post(
      uri,
      headers: ApiClient.headers,
      body: jsonEncode(payload),
    ).timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Server returned ${response.statusCode}: ${response.body}');
    }
  }

  Future<void> disconnect() async {}

  /// Notify hello_api when AI call is completed (client fallback)
  static Future<void> endAiCall(String callId, int durationSeconds) async {
    try {
      final uri = Uri.parse('${ApiClient.baseUrl}/api/ai/calls/$callId/end');
      await http.post(
        uri,
        headers: ApiClient.headers,
        body: jsonEncode({'DurationSeconds': durationSeconds}),
      ).timeout(const Duration(seconds: 5));
    } catch (e) {
      print('[AiCallService] Error reporting call end: $e');
    }
  }

  /// Fetch AI Call history for the current user
  static Future<List<dynamic>> getAiCallHistory() async {
    try {
      final userId = ApiClient.user?['id']?.toString() ?? '';
      final uri = Uri.parse('${ApiClient.baseUrl}/api/ai/calls/my-history${userId.isNotEmpty ? '?userId=$userId' : ''}');
      final res = await http.get(uri, headers: ApiClient.headers).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data is List) return data;
      }
    } catch (e) {
      print('[AiCallService] Error fetching AI call history: $e');
    }
    return [];
  }
}
