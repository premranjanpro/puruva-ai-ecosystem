import 'package:flutter/material.dart';
import '../localization/app_text.dart';
import '../widgets/premium_widgets.dart';
import '../services/api_client.dart';
import '../services/signalr_service.dart';
import '../services/fcm_service.dart';
import 'onboarding_screen.dart';
import 'home_screen.dart';

class OtpScreen extends StatefulWidget {
  final String phone;
  const OtpScreen({super.key, required this.phone});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final TextEditingController otpController = TextEditingController();
  bool autofillEnabled = true;
  bool isLoading = false;

  void verifyOtp() async {
    final otp = otpController.text.trim();
    if (otp.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter the 4-digit verification code.')),
      );
      return;
    }

    setState(() => isLoading = true);
    try {
      final res = await ApiClient.post('/api/auth/verify-otp', {
        'phone': widget.phone,
        'otp': otp
      });
      setState(() => isLoading = false);

      if (mounted) {
        await ApiClient.saveSession(res['token'], res['user']);
        if (!mounted) return;
        
        // Connect to SignalR CallHub dynamically on successful verification
        SignalRService().init();
        FCMService().init();

        final isNewUser = res['isNew'] == true;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('OTP Verified Successfully!')),
        );

        if (!isNewUser) {
          // Existing user - go straight to home
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const HomeScreen()),
            (route) => false
          );
        } else {
          // Brand new user - Prompt for onboarding info
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const OnboardingScreen()),
          );
        }
      }
    } catch (e) {
      setState(() => isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(AppText.get('otp'), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          Text('Verification code sent to ${widget.phone}.', style: const TextStyle(color: Colors.white54)),
          const SizedBox(height: 24),
          PremiumInput(
            label: '4-digit OTP Code',
            keyboardType: TextInputType.number,
            enableSuggestions: false,
            autocorrect: false,
            maxLength: 4,
            controller: otpController,
          ),
          const SizedBox(height: 20),
          
          // SMS Autofill Permission request card
          GestureDetector(
            onTap: () => setState(() => autofillEnabled = !autofillEnabled),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: autofillEnabled ? Colors.cyanAccent.withOpacity(0.08) : Colors.white.withOpacity(0.04),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: autofillEnabled ? Colors.cyanAccent.withOpacity(0.4) : Colors.white.withOpacity(0.08),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.sms_rounded,
                    color: autofillEnabled ? Colors.cyanAccent : Colors.white38,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'SMS Autofill Helper',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Colors.white),
                        ),
                        Text(
                          'Auto-read verification code from incoming SMS.',
                          style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  Checkbox(
                    value: autofillEnabled,
                    activeColor: Colors.cyanAccent,
                    checkColor: Colors.black,
                    onChanged: (val) => setState(() => autofillEnabled = val ?? false),
                  ),
                ],
              ),
            ),
          ),
          
          const SizedBox(height: 24),
          isLoading
            ? const CircularProgressIndicator(color: Colors.purpleAccent)
            : PremiumButton(
                text: 'Verify OTP',
                onTap: verifyOtp,
              ),
        ],
      ),
    );
  }
}
