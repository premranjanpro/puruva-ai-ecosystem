import 'dart:async';
import 'package:flutter/material.dart';
import '../widgets/premium_widgets.dart';
import '../services/api_client.dart';
import 'language_screen.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Timer(const Duration(seconds: 2), () {
      if (ApiClient.token != null) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomeScreen()));
      } else {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LanguageScreen()));
      }
    });
  }

  @override
  Widget build(BuildContext context) => PremiumScaffold(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Image.asset('assets/logo.png', width: 140, height: 140),
              const SizedBox(height: 28),
              const Text('Hello24', style: TextStyle(fontSize: 44, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
              const Text('Hear the vibe. Start a conversation.', style: TextStyle(color: Colors.white70)),
            ],
          ),
        ),
      );
}
