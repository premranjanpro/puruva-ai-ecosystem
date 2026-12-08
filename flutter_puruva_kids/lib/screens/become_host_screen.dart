import 'package:flutter/material.dart';
import '../widgets/premium_widgets.dart';

class BecomeHostScreen extends StatelessWidget {
  const BecomeHostScreen({super.key});
  @override
  Widget build(BuildContext context) => PremiumScaffold(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const Text('Earn with your voice', style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900)),
    const SizedBox(height: 14),
    const Text('Pay ₹499 activation, submit voice intro and wait for approval. Activation does not guarantee earning.', style: TextStyle(color: Colors.white70)),
    const Spacer(),
    PremiumButton(text: 'Pay ₹499 & Apply', onTap: () {}),
  ]));
}
