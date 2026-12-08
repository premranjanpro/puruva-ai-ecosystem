import 'package:flutter/material.dart';
import '../localization/app_text.dart';
import '../widgets/premium_widgets.dart';
import '../services/api_client.dart';
import 'otp_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController phoneController = TextEditingController();
  bool isLoading = false;

  void sendOtp() async {
    final phone = phoneController.text.trim();
    if (phone.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid 10-digit mobile number.')),
      );
      return;
    }

    setState(() => isLoading = true);
    try {
      final res = await ApiClient.post('/api/auth/request-otp', {'phone': phone});
      setState(() => isLoading = false);
      if (mounted) {
        final devOtp = res['dev_otp'];
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(devOtp != null ? 'OTP sent! Use code: $devOtp' : 'OTP sent successfully.')),
        );
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => OtpScreen(phone: phone)),
        );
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
  Widget build(BuildContext context) => PremiumScaffold(
    child: Center(
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset('assets/logo.png', width: 150, height: 150),
            const SizedBox(height: 24),
            const Text('Hello24', style: TextStyle(fontSize: 38, fontWeight: FontWeight.w900)),
            const Text('No photos. Just voices.', style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 30),
            PremiumInput(
              label: AppText.get('mobile'),
              keyboardType: TextInputType.phone,
              enableSuggestions: false,
              autocorrect: false,
              maxLength: 10,
              controller: phoneController,
            ),
            const SizedBox(height: 8),
            const Align(alignment: Alignment.centerLeft, child: Text('Auto country: +91 India', style: TextStyle(color: Colors.white54))),
            const SizedBox(height: 14),
            isLoading 
              ? const CircularProgressIndicator(color: Colors.purpleAccent)
              : PremiumButton(text: 'Send OTP', onTap: sendOtp),
          ],
        ),
      ),
    ),
  );
}
