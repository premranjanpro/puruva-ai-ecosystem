import 'package:flutter/material.dart';
import '../widgets/premium_widgets.dart';

class AdminNoteScreen extends StatelessWidget {
  const AdminNoteScreen({super.key});

  @override
  Widget build(BuildContext context) => PremiumScaffold(
    child: ListView(children: const [
      Text('Production Notes', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
      SizedBox(height: 18),
      PremiumCard(child: Text('OTP credentials are configured from admin and stored in integration_credential table.')),
      SizedBox(height: 12),
      PremiumCard(child: Text('Mock admin phone: 9999999999, OTP: 123456. Remove before public launch.')),
    ]),
  );
}
