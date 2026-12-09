import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists child's profile (Name, Age, City, Gender) locally so
/// all 242 Admin-synced resources & Puruva AI voice personalize automatically.
class KidsProfileService extends ChangeNotifier {
  KidsProfileService._();
  static final KidsProfileService instance = KidsProfileService._();

  static const _kName = 'kids_profile_name';
  static const _kAge = 'kids_profile_age';
  static const _kCity = 'kids_profile_city';
  static const _kGender = 'kids_profile_gender';

  bool _loaded = false;
  String _name = '';
  int? _age;
  String _city = '';
  String _gender = '';

  bool get isLoaded => _loaded;
  bool get hasAge => _age != null && _age! >= 3 && _age! <= 15;
  String get name => _name;
  int? get age => _age;
  String get city => _city;
  String get gender => _gender;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _name = prefs.getString(_kName) ?? '';
    _age = prefs.getInt(_kAge);
    _city = prefs.getString(_kCity) ?? '';
    _gender = prefs.getString(_kGender) ?? '';
    _loaded = true;
    notifyListeners();
  }

  Future<void> save({
    required int age,
    required String city,
    required String gender,
    String name = '',
  }) async {
    final prefs = await SharedPreferences.getInstance();
    _name = name.trim();
    _age = age;
    _city = city.trim();
    _gender = gender.trim();
    await prefs.setString(_kName, _name);
    await prefs.setInt(_kAge, age);
    await prefs.setString(_kCity, _city);
    await prefs.setString(_kGender, _gender);
    _loaded = true;
    notifyListeners();
  }

  Map<String, dynamic> toPayload() => {
        'name': _name,
        'age': _age ?? 6,
        'city': _city,
        'gender': _gender,
      };
}
