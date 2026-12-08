import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'theme/app_theme.dart';
import 'screens/splash_screen.dart';
import 'services/api_client.dart';
import 'services/signalr_service.dart';
import 'services/fcm_service.dart';
import 'utils/navigation.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (e) {
    print('Firebase initialization error: $e');
  }
  await ApiClient.init();
  if (ApiClient.token != null) {
    // Proactively connect to SignalR hubs and FCM if token is pre-cached
    SignalRService().init();
    FCMService().init();
  }
  runApp(const PruvaApp());
}

class PruvaApp extends StatelessWidget {
  const PruvaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Puruva AI',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const SplashScreen(),
    );
  }
}
