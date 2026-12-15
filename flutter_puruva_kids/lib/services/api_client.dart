import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'fcm_service.dart';

class ApiClient {
  static const _secureStorage = FlutterSecureStorage();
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
      if (kDebugMode) {
        final savedUrl = prefs.getString('api_base_url_override');
        if (savedUrl != null && savedUrl.trim().isNotEmpty) {
          baseUrl = savedUrl.trim().replaceAll(RegExp(r'/+$'), '');
        }
      }
      token = await _secureStorage.read(key: 'auth_token');
      if (token == null) {
        final legacyToken = prefs.getString('auth_token');
        if (legacyToken != null && legacyToken.isNotEmpty) {
          token = legacyToken;
          await _secureStorage.write(key: 'auth_token', value: legacyToken);
          await prefs.remove('auth_token');
        }
      }
      final userJson = prefs.getString('auth_user');
      if (userJson != null) {
        user = jsonDecode(userJson) as Map<String, dynamic>;
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Error initializing ApiClient cache: $e');
    }
  }

  static Future<void> setBaseUrl(String newUrl) async {
    if (!kDebugMode) return;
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
      await _secureStorage.write(key: 'auth_token', value: newToken);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
      await prefs.setString('auth_user', jsonEncode(newUser));
    } catch (e) {
      if (kDebugMode) debugPrint('Error saving ApiClient session: $e');
    }
  }

  static Future<void> clearSession() async {
    token = null;
    user = null;
    try {
      await _secureStorage.delete(key: 'auth_token');
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
      await prefs.remove('auth_user');
      await FCMService().cleanup();
    } catch (e) {
      if (kDebugMode) debugPrint('Error clearing ApiClient session: $e');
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
      if (kDebugMode) debugPrint('ApiClient Post Error: $e');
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
      if (kDebugMode) debugPrint('ApiClient Get Error: $e');
      rethrow;
    }
  }
}
