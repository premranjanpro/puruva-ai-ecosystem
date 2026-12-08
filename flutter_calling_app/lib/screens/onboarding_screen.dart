import 'package:flutter/material.dart';
import '../localization/app_text.dart';
import '../widgets/premium_widgets.dart';
import 'terms_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  String gender = 'neutral';
  bool age = false;
  final TextEditingController dobController = TextEditingController(text: '2000-01-01');

  @override
  void dispose() {
    dobController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppText.get('gender'), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: GenderButton(label: 'Female', icon: Icons.female, selected: gender == 'female', onTap: () => setState(() => gender = 'female'))),
              const SizedBox(width: 10),
              Expanded(child: GenderButton(label: 'Male', icon: Icons.male, selected: gender == 'male', onTap: () => setState(() => gender = 'male'))),
              const SizedBox(width: 10),
              Expanded(child: GenderButton(label: 'Other', icon: Icons.person, selected: gender == 'neutral', onTap: () => setState(() => gender = 'neutral'))),
            ],
          ),
          const SizedBox(height: 16),
          PremiumInput(
            label: '${AppText.get('dob')} (YYYY-MM-DD)',
            controller: dobController,
          ),
          const SizedBox(height: 16),
          CheckboxListTile(
            value: age, 
            onChanged: (v) => setState(() => age = v ?? false), 
            title: Text(AppText.get('age18')), 
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: Colors.purpleAccent,
          ),
          const Spacer(),
          PremiumButton(
            text: AppText.get('continue'), 
            onTap: age 
                ? () {
                    final dobText = dobController.text.trim();
                    if (dobText.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Please enter your Date of Birth.')),
                      );
                      return;
                    }
                    Navigator.push(
                      context, 
                      MaterialPageRoute(
                        builder: (_) => TermsScreen(gender: gender, dob: dobText),
                      ),
                    );
                  }
                : () {},
          ),
        ],
      ),
    );
  }
}

class GenderButton extends StatelessWidget {
  final String label; 
  final IconData icon; 
  final bool selected; 
  final VoidCallback onTap;
  const GenderButton({super.key, required this.label, required this.icon, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap, 
        child: Container(
          height: 100, 
          decoration: BoxDecoration(
            color: selected ? Colors.purpleAccent.withOpacity(.3) : Colors.white10,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: selected ? Colors.purpleAccent : Colors.white12),
          ), 
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 34),
              Text(label),
            ],
          ),
        ),
      );
}
