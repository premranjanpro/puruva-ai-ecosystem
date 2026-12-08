import 'package:flutter/material.dart';
import '../localization/app_text.dart';
import '../widgets/premium_widgets.dart';
import '../widgets/voice_orb.dart';
import 'permission_screen.dart';

class LanguageScreen extends StatefulWidget {
  const LanguageScreen({super.key});
  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}
class _LanguageScreenState extends State<LanguageScreen> {
  String selected = 'en';
  @override
  Widget build(BuildContext context) => PremiumScaffold(child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
    const Spacer(),
    const VoiceOrb(size: 130),
    const SizedBox(height: 28),
    Align(
      alignment: Alignment.centerLeft,
      child: Text(AppText.get('selectLanguage'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
    ),
    const SizedBox(height: 22),
    ChoiceCard(title: 'English', selected: selected == 'en', onTap: () => setState(() => selected='en')),
    ChoiceCard(title: 'हिन्दी', selected: selected == 'hi', onTap: () => setState(() => selected='hi')),
    const Spacer(),
    PremiumButton(text: AppText.get('continue'), onTap: () { AppText.lang = selected; Navigator.push(context, MaterialPageRoute(builder: (_) => const PermissionScreen())); }),
  ]));
}

class ChoiceCard extends StatelessWidget {
  final String title; final bool selected; final VoidCallback onTap;
  const ChoiceCard({super.key, required this.title, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(onTap: onTap, child: Container(
    margin: const EdgeInsets.only(bottom: 14), padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(color: selected ? Colors.purpleAccent.withOpacity(.35) : Colors.white10, borderRadius: BorderRadius.circular(24), border: Border.all(color: selected ? Colors.purpleAccent : Colors.white12)),
    child: Row(children: [Expanded(child: Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))), if(selected) const Icon(Icons.check_circle, color: Colors.greenAccent)])
  ));
}
