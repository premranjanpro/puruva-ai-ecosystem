import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../localization/app_text.dart';
import '../widgets/premium_widgets.dart';
import '../widgets/voice_orb.dart';
import 'login_screen.dart';

class PermissionScreen extends StatelessWidget {
  const PermissionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 10),
          const VoiceOrb(size: 75),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              AppText.get('permissions'),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(height: 4),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Pruva Voice requires these permissions to function correctly:',
              style: TextStyle(color: Colors.white60, fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              children: const [
                PermissionRow(
                  icon: Icons.mic_rounded,
                  title: 'Microphone Access',
                  desc: 'Used to capture your voice during active calls.',
                  isRequired: true,
                ),
                PermissionRow(
                  icon: Icons.notifications_active_rounded,
                  title: 'Push Notifications',
                  desc: 'Alerts you instantly for incoming calls & chat alerts.',
                  isRequired: false,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          PremiumButton(
            text: AppText.get('continue'),
            onTap: () async {
              try {
                await Permission.microphone.request();
                await Permission.notification.request();
              } catch (e) {
                print('Error requesting permissions: $e');
              }
              if (context.mounted) {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                );
              }
            },
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class PermissionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String desc;
  final bool isRequired;

  const PermissionRow({
    super.key,
    required this.icon,
    required this.title,
    required this.desc,
    required this.isRequired,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.cyanAccent.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: Colors.cyanAccent, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                 Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: isRequired ? Colors.redAccent.withOpacity(0.15) : Colors.white12,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        isRequired ? 'Required' : 'Optional',
                        style: TextStyle(
                          fontSize: 7.5,
                          fontWeight: FontWeight.w800,
                          color: isRequired ? Colors.redAccent : Colors.white60,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  desc,
                  style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12, height: 1.25),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
