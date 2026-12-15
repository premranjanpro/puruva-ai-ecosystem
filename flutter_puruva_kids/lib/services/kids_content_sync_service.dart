import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'api_client.dart';

/// Versioned delta-sync service for all Kids content:
/// Questions, Puzzles, Quests, Stories, Mystery Boxes, and Notifications.
/// Caches locally in SharedPreferences and only re-downloads when API version changes.
class KidsContentSyncService extends ChangeNotifier {
  KidsContentSyncService._();
  static final KidsContentSyncService instance = KidsContentSyncService._();

  static const _versionKey = 'kids_content_sync_version';
  static const _payloadKey = 'kids_content_sync_payload';

  String _version = '';
  int? _syncedAge;
  String? _syncedClassLevel;
  bool _initialized = false;

  List<Map<String, dynamic>> _questions = [];
  List<Map<String, dynamic>> _puzzles = [];
  List<Map<String, dynamic>> _quests = [];
  List<Map<String, dynamic>> _stories = [];
  List<Map<String, dynamic>> _mysteryBoxes = [];
  List<Map<String, dynamic>> _alphabets = [];
  List<Map<String, dynamic>> _varnamala = [];
  List<Map<String, dynamic>> _counting = [];
  List<Map<String, dynamic>> _weekdays = [];
  List<Map<String, dynamic>> _months = [];
  List<Map<String, dynamic>> _clockTime = [];
  List<Map<String, dynamic>> _drawingSketches = [];
  List<Map<String, dynamic>> _habits = [];
  List<Map<String, dynamic>> _rhymes = [];
  List<Map<String, dynamic>> _places = [];
  List<Map<String, dynamic>> _dailyQuotes = [];
  List<Map<String, dynamic>> _mathsTables = [];
  List<Map<String, dynamic>> _curiosity = [];
  List<Map<String, dynamic>> _readingWords = [];
  List<Map<String, dynamic>> _videos = [];
  List<Map<String, dynamic>> _instruments = [];
  List<Map<String, dynamic>> _flashcards = [];
  List<Map<String, dynamic>> _learningCatalogItems = [];
  List<Map<String, dynamic>> _notifications = [];

  String get version => _version;
  int? get syncedAge => _syncedAge;
  List<Map<String, dynamic>> get questions => _questions;
  List<Map<String, dynamic>> get puzzles => _puzzles;
  List<Map<String, dynamic>> get quests => _quests;
  List<Map<String, dynamic>> get mathsTables => _mathsTables;
  List<Map<String, dynamic>> get curiosity => _curiosity;
  List<Map<String, dynamic>> get readingWords => _readingWords;
  List<Map<String, dynamic>> get videos => _videos;
  List<Map<String, dynamic>> get instruments => _instruments;
  List<Map<String, dynamic>> get flashcards => _flashcards;
  List<Map<String, dynamic>> get stories => _stories;
  List<Map<String, dynamic>> get mysteryBoxes => _mysteryBoxes;
  List<Map<String, dynamic>> get alphabets => _alphabets;
  List<Map<String, dynamic>> get varnamala => _varnamala;
  List<Map<String, dynamic>> get counting => _counting;
  List<Map<String, dynamic>> get weekdays => _weekdays;
  List<Map<String, dynamic>> get months => _months;
  List<Map<String, dynamic>> get clockTime => _clockTime;
  List<Map<String, dynamic>> get drawingSketches => _drawingSketches;
  List<Map<String, dynamic>> get habits => _habits;
  List<Map<String, dynamic>> get rhymes => _rhymes;
  List<Map<String, dynamic>> get places => _places;
  List<Map<String, dynamic>> get dailyQuotes => _dailyQuotes;
  List<Map<String, dynamic>> get learningCatalogItems => _learningCatalogItems;
  List<Map<String, dynamic>> get notifications => _notifications;

  /// Loads cached payload immediately (zero network latency) and checks API version + age filter.
  Future<void> syncIfNeeded({int? age, String? classLevel, bool forceRefresh = false}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!_initialized) {
        _version = prefs.getString(_versionKey) ?? '';
        _syncedAge = prefs.getInt('kids_content_sync_age');
        _syncedClassLevel = prefs.getString('kids_content_sync_class_level');
        final cached = prefs.getString(_payloadKey);
        if (cached != null && cached.isNotEmpty) {
          _applyPayload(jsonDecode(cached) as Map<String, dynamic>);
        }
        _initialized = true;
      }

      final ageChanged = age != null && _syncedAge != age;
      final classChanged = (classLevel ?? '').isNotEmpty && _syncedClassLevel != classLevel;
      final params = <String, String>{
        if (_version.isNotEmpty && !forceRefresh && !ageChanged && !classChanged) 'version': _version,
        if (age != null) 'age': age.toString(),
        if (classLevel != null && classLevel.isNotEmpty) 'class_level': classLevel,
      };
      final uri = Uri.parse('${ApiClient.baseUrl}/api/kids/content/sync')
          .replace(queryParameters: params.isEmpty ? null : params);

      final res = await http
          .get(uri, headers: ApiClient.headers)
          .timeout(const Duration(seconds: 7));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final upToDate = data['up_to_date'] == true;
        if (!upToDate) {
          final newVersion = (data['version'] ?? '').toString();
          _version = newVersion;
          _syncedAge = age;
          _syncedClassLevel = classLevel;
          _applyPayload(data);
          await prefs.setString(_versionKey, newVersion);
          if (age != null) await prefs.setInt('kids_content_sync_age', age);
          if (classLevel != null && classLevel.isNotEmpty) {
            await prefs.setString('kids_content_sync_class_level', classLevel);
          }
          await prefs.setString(_payloadKey, jsonEncode(data));
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('[KidsContentSync] Offline or sync skipped: $e');
    }
  }

  void _applyPayload(Map<String, dynamic> data) {
    _questions = _toList(data['questions']);
    _puzzles = _toList(data['puzzles']);
    _quests = _toList(data['quests']);
    _stories = _toList(data['stories']);
    _mysteryBoxes = _toList(data['mystery_boxes']);
    _alphabets = _toList(data['alphabets']);
    _varnamala = _toList(data['varnamala']);
    _counting = _toList(data['counting']);
    _weekdays = _toList(data['weekdays']);
    _months = _toList(data['months']);
    _clockTime = _toList(data['clock_time']);
    _drawingSketches = _toList(data['drawing_sketches']);
    _habits = _toList(data['habits']);
    _rhymes = _toList(data['rhymes']);
    _places = _toList(data['places']);
    _dailyQuotes = _toList(data['daily_quotes']);
    _mathsTables = _toList(data['maths_tables']);
    _curiosity = _toList(data['curiosity']);
    _readingWords = _toList(data['reading_words']);
    _videos = _toList(data['videos']);
    _instruments = _toList(data['instruments']);
    _flashcards = _toList(data['flashcards']);
    _learningCatalogItems = _toList(data['learning_catalog_items']);
    _notifications = _toList(data['notifications']);
  }

  /// Fetches active per-persona RAG documents from the canonical API.
  Future<List<Map<String, dynamic>>> fetchPersonaRag(String personaId) async {
    try {
      final uri = Uri.parse('${ApiClient.baseUrl}/api/public/persona/$personaId/rag');
      final res = await http.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return _toList(data['items']);
      }
    } catch (e) {
      debugPrint('[KidsContentSync] fetchPersonaRag error: $e');
    }
    return [];
  }

  /// Fetches dynamic taxonomy (class, language, difficulty) from the canonical API.
  Future<List<Map<String, dynamic>>> fetchLearningTaxonomy({String? kind}) async {
    try {
      final q = (kind != null && kind.isNotEmpty) ? '?kind=${Uri.encodeQueryComponent(kind)}' : '';
      final uri = Uri.parse('${ApiClient.baseUrl}/api/kids/learning/taxonomy$q');
      final res = await http.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        return _toList(data['items']);
      }
    } catch (e) {
      debugPrint('[KidsContentSync] fetchLearningTaxonomy error: $e');
    }
    return [];
  }

  List<Map<String, dynamic>> _toList(dynamic raw) {
    if (raw is List) {
      return raw.whereType<Map<String, dynamic>>().toList();
    }
    return [];
  }

  static List<String> parseJsonStringList(dynamic raw) {
    if (raw is List) return raw.map((e) => e.toString()).toList();
    if (raw is String && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) return decoded.map((e) => e.toString()).toList();
      } catch (_) {}
    }
    return [];
  }
}
