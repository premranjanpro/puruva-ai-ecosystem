import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../screens/kids_offline_screen.dart';
import '../utils/navigation.dart';
import 'api_client.dart';

class KidsAppControlService extends ChangeNotifier {
  KidsAppControlService._();
  static final KidsAppControlService instance = KidsAppControlService._();

  bool isAppOnline = true;
  String offlineTitle = 'Puruva abhi rest kar rahi hai 🌙';
  String offlineMessage = 'Thodi der baad wapas aana champ!';
  DateTime? offlineUntil;
  bool allowVoiceAi = true;
  bool allowGodot3d = true;
  bool allowSocialLobby = true;
  bool _offlineScreenOpen = false;

  void markOfflineScreenClosed() {
    _offlineScreenOpen = false;
  }

  Future<void> fetchAndApply() async {
    try {
      final res = await http
          .get(Uri.parse('${ApiClient.baseUrl}/api/kids/app-config'), headers: ApiClient.headers)
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final cfg = data['config'] as Map<String, dynamic>?;
        if (cfg != null) applyConfig(cfg);
      }
    } catch (_) {}
  }

  void applyConfig(Map<String, dynamic> cfg) {
    isAppOnline = cfg['is_app_online'] as bool? ?? true;
    offlineTitle = (cfg['offline_title'] ?? offlineTitle).toString();
    offlineMessage = (cfg['offline_message'] ?? offlineMessage).toString();
    final rawUntil = cfg['offline_until']?.toString();
    offlineUntil = (rawUntil != null && rawUntil.isNotEmpty)
        ? DateTime.tryParse(rawUntil)?.toLocal()
        : null;
    allowVoiceAi = cfg['allow_voice_ai'] as bool? ?? true;
    allowGodot3d = cfg['allow_godot_3d'] as bool? ?? true;
    allowSocialLobby = cfg['allow_social_lobby'] as bool? ?? true;
    notifyListeners();

    final nav = navigatorKey.currentState;
    if (nav == null) return;
    if (!isAppOnline && !_offlineScreenOpen) {
      _offlineScreenOpen = true;
      nav.push(
        MaterialPageRoute(
          settings: const RouteSettings(name: 'kids_offline_screen'),
          builder: (_) => const KidsOfflineScreen(),
        ),
      );
    } else if (isAppOnline && _offlineScreenOpen) {
      _offlineScreenOpen = false;
      if (nav.canPop()) nav.pop();
    }
  }
}
