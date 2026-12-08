import 'dart:async';
import 'package:flutter/material.dart';
import '../widgets/premium_widgets.dart';
import '../services/api_client.dart';
import '../services/fcm_service.dart';
import 'home_screen.dart';

class UsernameScreen extends StatefulWidget {
  final String gender;
  final String dob;
  const UsernameScreen({super.key, required this.gender, required this.dob});

  @override
  State<UsernameScreen> createState() => _UsernameScreenState();
}

class _UsernameScreenState extends State<UsernameScreen> {
  final TextEditingController usernameController = TextEditingController();
  bool isLoading = false;
  bool isChecking = false;
  bool? isAvailable;
  String? availabilityMessage;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    usernameController.addListener(_onUsernameChanged);
  }

  void _onUsernameChanged() {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      checkUsername(usernameController.text);
    });
  }

  void checkUsername(String val) async {
    final clean = val.trim();
    if (clean.length < 3) {
      setState(() {
        isAvailable = null;
        availabilityMessage = null;
      });
      return;
    }
    setState(() => isChecking = true);
    try {
      final res = await ApiClient.get('/api/users/check-username/$clean');
      setState(() {
        isAvailable = res['available'] == true;
        availabilityMessage = isAvailable! ? 'Username is available' : 'Username is already taken';
        isChecking = false;
      });
    } catch (e) {
      setState(() {
        isAvailable = false;
        availabilityMessage = 'Username is already taken';
        isChecking = false;
      });
    }
  }

  @override
  void dispose() {
    usernameController.removeListener(_onUsernameChanged);
    usernameController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void submitRegistration() async {
    final username = usernameController.text.trim();
    if (username.isEmpty || username.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a username with at least 3 characters.')),
      );
      return;
    }
    if (isAvailable != true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an available username.')),
      );
      return;
    }

    setState(() => isLoading = true);
    try {
      // 1. Submit Onboarding Data
      await ApiClient.post('/api/users/onboarding', {
        'displayGender': widget.gender,
        'dob': widget.dob,
        'is18PlusConfirmed': true,
        'preferredLanguage': 'en',
      });

      // 2. Accept Terms
      await ApiClient.post('/api/terms/accept', {
        'termsVersionId': '00000000-0000-0000-0000-000000000000',
      });

      // 3. Update User Profile Username
      await ApiClient.post('/api/users/profile', {
        'username': username,
        'displayName': username,
        'displayGender': widget.gender,
        'profileIcon': '',
      });

      // 4. Update local user record
      if (ApiClient.user != null) {
        ApiClient.user!['dob'] = widget.dob;
        ApiClient.user!['username'] = username;
        ApiClient.user!['display_gender'] = widget.gender;
        ApiClient.user!['display_name'] = username;
        await ApiClient.saveSession(ApiClient.token!, ApiClient.user!);
        FCMService().init();
      }

      setState(() => isLoading = false);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Registration completed successfully!')),
        );
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      setState(() => isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Registration failed: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Create Username', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
              const SizedBox(height: 16),
              PremiumInput(
                label: '@username',
                controller: usernameController,
              ),
              const SizedBox(height: 8),
              if (isChecking)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.purpleAccent),
                )
              else if (availabilityMessage != null)
                Text(
                  availabilityMessage!,
                  style: TextStyle(
                    color: isAvailable == true ? Colors.greenAccent : Colors.redAccent,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              const SizedBox(height: 12),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.female_rounded, color: Colors.pinkAccent),
                  SizedBox(width: 8),
                  Icon(Icons.male_rounded, color: Colors.blueAccent),
                  SizedBox(width: 8),
                  Icon(Icons.person_rounded),
                ],
              ),
              const SizedBox(height: 20),
              isLoading
                  ? const CircularProgressIndicator(color: Colors.purpleAccent)
                  : Opacity(
                      opacity: isAvailable == true ? 1.0 : 0.5,
                      child: PremiumButton(
                        text: 'Continue',
                        onTap: isAvailable == true ? submitRegistration : () {},
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
