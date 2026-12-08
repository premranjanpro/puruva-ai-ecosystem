import 'package:flutter/material.dart';
import '../widgets/premium_widgets.dart';
import 'username_screen.dart';

class TermsScreen extends StatelessWidget {
  final String gender;
  final String dob;
  const TermsScreen({super.key, required this.gender, required this.dob});

  @override
  Widget build(BuildContext context) => PremiumScaffold(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Terms & Safety', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
            const SizedBox(height: 16),
            const Expanded(
              child: SingleChildScrollView(
                child: Text('Respectful live audio only. No personal data sharing, no abusive behavior, no recording without consent. Report/block is available in every call.'),
              ),
            ),
            PremiumButton(
              text: 'I Accept', 
              onTap: () => Navigator.push(
                context, 
                MaterialPageRoute(
                  builder: (_) => UsernameScreen(gender: gender, dob: dob),
                ),
              ),
            ),
          ],
        ),
      );
}
