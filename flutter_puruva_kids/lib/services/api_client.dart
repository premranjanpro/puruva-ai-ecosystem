import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'fcm_service.dart';

class ApiClient {
  static const String _defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.29.221:5063',
  );
  static String baseUrl = _defaultBaseUrl;
  static const Duration _timeout = Duration(seconds: 12);
  static String? token;
  static Map<String, dynamic>? user;

  static Map<String, String> get headers => {
    'Content-Type': 'application/json',
    'X-App-Type': 'puruva_kids',
    if (token != null) 'Authorization': 'Bearer $token',
  };

  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = prefs.getString('api_base_url_override');
      if (savedUrl != null && savedUrl.trim().isNotEmpty) {
        baseUrl = savedUrl.trim().replaceAll(RegExp(r'/+$'), '');
      }
      token = prefs.getString('auth_token');
      final userJson = prefs.getString('auth_user');
      if (userJson != null) {
        user = jsonDecode(userJson) as Map<String, dynamic>;
      }
    } catch (e) {
      print('Error initializing ApiClient cache: $e');
    }
  }

  static Future<void> setBaseUrl(String newUrl) async {
    final cleaned = newUrl.trim().replaceAll(RegExp(r'/+$'), '');
    baseUrl = cleaned.isEmpty ? _defaultBaseUrl : cleaned;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (cleaned.isEmpty) {
        await prefs.remove('api_base_url_override');
      } else {
        await prefs.setString('api_base_url_override', baseUrl);
      }
    } catch (_) {}
  }

  static Future<bool> checkHealth() async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/'), headers: headers)
          .timeout(const Duration(seconds: 4));
      return res.statusCode >= 200 && res.statusCode < 400;
    } catch (_) {
      return false;
    }
  }

  static Future<void> saveSession(String newToken, Map<String, dynamic> newUser) async {
    token = newToken;
    user = newUser;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('auth_token', newToken);
      await prefs.setString('auth_user', jsonEncode(newUser));
    } catch (e) {
      print('Error saving ApiClient session: $e');
    }
  }

  static Future<void> clearSession() async {
    token = null;
    user = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
      await prefs.remove('auth_user');
      await FCMService().cleanup();
    } catch (e) {
      print('Error clearing ApiClient session: $e');
    }
  }

  static Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    try {
      final res = await http
          .post(
            Uri.parse('$baseUrl$path'),
            headers: headers,
            body: jsonEncode(body),
          )
          .timeout(_timeout);
      
      Map<String, dynamic> decoded = {};
      try {
        final parsed = jsonDecode(res.body.isEmpty ? '{}' : res.body);
        if (parsed is Map<String, dynamic>) {
          decoded = parsed;
        } else {
          decoded = {'message': parsed?.toString() ?? 'API Error'};
        }
      } catch (_) {
        decoded = {'message': res.body.isEmpty ? 'API Error' : res.body};
      }

      if (res.statusCode >= 400) {
        throw Exception(decoded['message'] ?? 'API Error: ${res.statusCode}');
      }
      return decoded;
    } catch (e) {
      print('ApiClient Post Error: $e');
      rethrow;
    }
  }

  static Future<dynamic> get(String path) async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl$path'), headers: headers)
          .timeout(_timeout);
      if (res.statusCode >= 400) {
        throw Exception('API Error: ${res.statusCode}');
      }
      return jsonDecode(res.body.isEmpty ? 'null' : res.body);
    } catch (e) {
      print('ApiClient Get Error: $e');
      rethrow;
    }
  }
}
