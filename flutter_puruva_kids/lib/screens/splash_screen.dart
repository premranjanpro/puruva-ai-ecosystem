import 'dart:async';
import 'package:flutter/material.dart';
import '../widgets/premium_widgets.dart';
import '../services/api_client.dart';
import 'kids_interactive_dashboard_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _scaleAnimation = Tween<double>(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutBack),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeIn),
    );

    _animController.forward();

    _launchDirectAiCall();
  }

  Future<void> _launchDirectAiCall() async {
    // 2-second splash screen presentation
    await Future.delayed(const Duration(milliseconds: 2000));

    // Auto-provision kids guest token if no session exists
    if (ApiClient.token == null) {
      try {
        final reqRes = await ApiClient.post('/api/auth/request-otp', {'phone': '9999999999'});
        final otp = reqRes['dev_otp']?.toString() ?? '1234';
        final vRes = await ApiClient.post('/api/auth/verify-otp', {'phone': '9999999999', 'otp': otp});
        if (vRes['token'] != null) {
          await ApiClient.saveSession(vRes['token'], vRes['user'] ?? {'name': 'Superstar Kid'});
        }
      } catch (_) {}
    }

    if (!mounted) return;
    // Direct transition to the Kids Interactive Dashboard Screen
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const KidsInteractiveDashboardScreen()),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PremiumScaffold(
        child: Center(
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: ScaleTransition(
              scale: _scaleAnimation,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Puruva AI Logo (neatly proportioned with gentle ambient glow)
                  Container(
                    width: 118,
                    height: 118,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xffec4899).withOpacity(0.35),
                          blurRadius: 28,
                          spreadRadius: 2,
                          offset: const Offset(0, 6),
                        ),
                        BoxShadow(
                          color: const Color(0xff8b5cf6).withOpacity(0.25),
                          blurRadius: 20,
                          offset: const Offset(0, -4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(26),
                      child: Image.asset(
                        'assets/pruva-ai.png',
                        width: 118,
                        height: 118,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Image.asset('assets/logo.png', width: 118, height: 118),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Brand Name: Puruva AI
                  ShaderMask(
                    shaderCallback: (bounds) => const LinearGradient(
                      colors: [Color(0xffffffff), Color(0xfff472b6), Color(0xffa78bfa)],
                    ).createShader(bounds),
                    child: const Text(
                      'Puruva AI',
                      style: TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                        color: Colors.white,
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Kid-Friendly Subtitle
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('🌸', style: TextStyle(fontSize: 13)),
                        SizedBox(width: 6),
                        Text(
                          'Kids AI Learning & Voice Companion',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 36),

                  // Loading Pulse Indicator
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xffec4899)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
