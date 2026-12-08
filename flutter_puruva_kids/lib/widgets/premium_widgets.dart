import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class PremiumScaffold extends StatelessWidget {
  final Widget child;
  const PremiumScaffold({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [Color(0xff080712), Color(0xff1e1238), Color(0xff15091f)], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: SafeArea(child: Padding(padding: const EdgeInsets.all(22), child: child)),
    ),
  );
}

class PremiumInput extends StatelessWidget {
  final String label;
  final TextInputType keyboardType;
  final int? maxLength;
  final bool enableSuggestions;
  final bool autocorrect;
  final TextEditingController? controller;

  const PremiumInput({
    super.key, 
    required this.label,
    this.keyboardType = TextInputType.text,
    this.maxLength,
    this.enableSuggestions = true,
    this.autocorrect = true,
    this.controller,
  });

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: keyboardType,
    maxLength: maxLength,
    enableSuggestions: enableSuggestions,
    autocorrect: autocorrect,
    decoration: InputDecoration(
      labelText: label, 
      filled: true, 
      fillColor: Colors.white10, 
      counterText: "",
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none)
    ),
  );
}

class PremiumButton extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  final bool danger;
  const PremiumButton({super.key, required this.text, required this.onTap, this.danger = false});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 54,
    child: ElevatedButton(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(backgroundColor: danger ? Colors.redAccent : Colors.purpleAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
      child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
    ),
  );
}

class PremiumCard extends StatelessWidget {
  final Widget child;
  const PremiumCard({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(18), decoration: premiumBox(), child: child);
}
