import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_client.dart';
import '../services/kids_profile_service.dart';
import '../widgets/kids_profile_modal.dart';

class KidsProfileFullScreen extends StatefulWidget {
  final int totalStars;
  final int callDurationSeconds;
  final String currentRiveAsset;
  final ValueChanged<String>? onRiveAssetChanged;
  final Future<void> Function() onLogout;

  const KidsProfileFullScreen({
    super.key,
    required this.totalStars,
    required this.callDurationSeconds,
    required this.currentRiveAsset,
    this.onRiveAssetChanged,
    required this.onLogout,
  });

  @override
  State<KidsProfileFullScreen> createState() => _KidsProfileFullScreenState();
}

class _KidsProfileFullScreenState extends State<KidsProfileFullScreen> {
  late String _selectedAsset;
  late String _selectedLanguage;
  bool _bedtimeFilterEnabled = true;
  bool _isLoggingOut = false;
  int _dailyLimitMinutes = 30;

  @override
  void initState() {
    super.initState();
    _selectedAsset = widget.currentRiveAsset;
    _selectedLanguage = KidsProfileService.instance.language;
  }

  String _formatTime(int totalSeconds) {
    final m = totalSeconds ~/ 60;
    if (m < 60) return '$m mins';
    return '${m ~/ 60}h ${m % 60}m';
  }

  void _confirmLogout() {
    HapticFeedback.mediumImpact();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xff161230),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: Color(0xffef4444), size: 24),
            SizedBox(width: 10),
            Text('Logout from Puruva AI?', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Text(
          'Aapka current session aur AI voice companion call band ho jayegi. Kya aap sach me logout karna chahte hain?',
          style: TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xffef4444),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              setState(() => _isLoggingOut = true);
              await widget.onLogout();
            },
            child: const Text('Yes, Logout', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final userName = ApiClient.user?['name'] ?? 'Super Champ Aarav';
    final userMobile = ApiClient.user?['phone'] ?? ApiClient.user?['email'] ?? '+91 98765 43210';

    return Scaffold(
      backgroundColor: const Color(0xff09071a),
      appBar: AppBar(
        backgroundColor: const Color(0xff120f2b),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Parent & Kid Profile',
          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        actions: [
          // Total Stars Chip
          Container(
            margin: const EdgeInsets.only(right: 16, top: 10, bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xfff59e0b), Color(0xffec4899)]),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.star_rounded, color: Colors.white, size: 16),
                const SizedBox(width: 4),
                Text(
                  '${widget.totalStars} Stars',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
      body: _isLoggingOut
          ? const Center(
              child: CircularProgressIndicator(color: Colors.pinkAccent),
            )
          : SafeArea(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(18),
                children: [
                  // Kid Profile Header Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xff1f1842), Color(0xff14102e)],
                      ),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0x33ec4899), width: 1.5),
                      boxShadow: const [
                        BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 4)),
                      ],
                    ),
                    child: Column(
                      children: [
                        const Stack(
                          alignment: Alignment.bottomRight,
                          children: [
                            CircleAvatar(
                              radius: 42,
                              backgroundColor: Color(0xffec4899),
                              child: Text('🌟', style: TextStyle(fontSize: 38)),
                            ),
                            CircleAvatar(
                              radius: 14,
                              backgroundColor: Color(0xff10b981),
                              child: Icon(Icons.verified, color: Colors.white, size: 16),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          userName.toString(),
                          style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          userMobile.toString(),
                          style: const TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            '🎓 Age: ${KidsProfileService.instance.age ?? 6} yrs • City: ${KidsProfileService.instance.city.isNotEmpty ? KidsProfileService.instance.city : "India"} • ${_selectedLanguage.toUpperCase()}',
                            style: const TextStyle(color: Color(0xffc084fc), fontSize: 11.5, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(height: 12),
                        // AI Reply Language Preference (Hindi / Hinglish / English)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final item in const [
                              ('hinglish', '✨ Hinglish'),
                              ('hindi', '🇮🇳 Hindi'),
                              ('english', '🔤 English'),
                            ]) ...[
                              Expanded(
                                child: ChoiceChip(
                                  label: Center(child: Text(item.$2, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold))),
                                  selected: _selectedLanguage == item.$1,
                                  selectedColor: const Color(0xff7c3aed),
                                  backgroundColor: const Color(0xff231d4a),
                                  labelStyle: const TextStyle(color: Colors.white),
                                  onSelected: (_) async {
                                    HapticFeedback.selectionClick();
                                    setState(() => _selectedLanguage = item.$1);
                                    final p = KidsProfileService.instance;
                                    await p.save(
                                      name: p.name,
                                      age: p.age ?? 6,
                                      city: p.city.isNotEmpty ? p.city : 'India',
                                      gender: p.gender.isNotEmpty ? p.gender : 'boy',
                                      language: item.$1,
                                    );
                                  },
                                ),
                              ),
                              if (item.$1 != 'english') const SizedBox(width: 8),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () async {
                            await KidsProfileModal.show(context, isFirstTime: false);
                            if (mounted) {
                              setState(() => _selectedLanguage = KidsProfileService.instance.language);
                            }
                          },
                          icon: const Icon(Icons.edit_rounded, size: 15, color: Color(0xff38bdf8)),
                          label: const Text('Edit Name, Age & City', style: TextStyle(color: Color(0xff38bdf8), fontSize: 12.5, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Learning Stats Overview
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatTile(
                          icon: Icons.star_rounded,
                          label: 'Total Stars',
                          value: '${widget.totalStars}',
                          color: Colors.amber,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatTile(
                          icon: Icons.timer_rounded,
                          label: 'Learning Time',
                          value: _formatTime(widget.callDurationSeconds),
                          color: Colors.cyanAccent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatTile(
                          icon: Icons.auto_awesome_rounded,
                          label: 'Accuracy',
                          value: '94%',
                          color: Colors.greenAccent,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),

                  // AI Companion Avatar Selection
                  const Text(
                    '🎭 AI Companion Buddy Character',
                    style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _buildAvatarCard(
                          emoji: '🤖',
                          title: 'Robot Buddy',
                          asset: 'assets/characters/little_machine.riv',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildAvatarCard(
                          emoji: '🎙️',
                          title: 'Mascot Host',
                          asset: 'assets/characters/lip-sync.riv',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildAvatarCard(
                          emoji: '🐺',
                          title: 'Coyote Pup',
                          asset: 'assets/characters/coyote.riv',
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 22),

                  // Parental Controls & Daily Limits
                  const Text(
                    '🛡️ Parental Controls & Safety',
                    style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xff14102e),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white.withOpacity(0.08)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Daily Screen-Time Limit', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                                SizedBox(height: 2),
                                Text('Recommended for toddlers', style: TextStyle(color: Colors.white54, fontSize: 11)),
                              ],
                            ),
                            DropdownButton<int>(
                              value: _dailyLimitMinutes,
                              dropdownColor: const Color(0xff1e173e),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                              underline: const SizedBox.shrink(),
                              items: const [
                                DropdownMenuItem(value: 15, child: Text('15 mins')),
                                DropdownMenuItem(value: 30, child: Text('30 mins')),
                                DropdownMenuItem(value: 45, child: Text('45 mins')),
                                DropdownMenuItem(value: 60, child: Text('1 hour')),
                              ],
                              onChanged: (v) {
                                if (v != null) setState(() => _dailyLimitMinutes = v);
                              },
                            ),
                          ],
                        ),
                        const Divider(color: Colors.white12, height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Bedtime Safe Mode', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                                SizedBox(height: 2),
                                Text('Soothing night stories & lullabies', style: TextStyle(color: Colors.white54, fontSize: 11)),
                              ],
                            ),
                            Switch(
                              value: _bedtimeFilterEnabled,
                              activeColor: const Color(0xffec4899),
                              onChanged: (v) => setState(() => _bedtimeFilterEnabled = v),
                            ),
                          ],
                        ),
                        const Divider(color: Colors.white12, height: 24),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Kid-Safe AI Filter', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                                SizedBox(height: 2),
                                Text('100% child-friendly curriculum', style: TextStyle(color: Colors.white54, fontSize: 11)),
                              ],
                            ),
                            Icon(Icons.check_circle_rounded, color: Color(0xff10b981), size: 22),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 30),

                  // LOGOUT BUTTON
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xff2a101b),
                        foregroundColor: const Color(0xffef4444),
                        elevation: 0,
                        side: BorderSide(color: const Color(0xffef4444).withOpacity(0.4), width: 1.5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: _confirmLogout,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.logout_rounded, color: Color(0xffef4444), size: 20),
                          SizedBox(width: 8),
                          Text(
                            'Logout from Puruva AI',
                            style: TextStyle(
                              color: Color(0xffef4444),
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),
                  const Center(
                    child: Text(
                      'Puruva AI Kids v2.0 • Made with ❤️ for young learners',
                      style: TextStyle(color: Colors.white30, fontSize: 11),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
    );
  }

  Widget _buildStatTile({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xff14102e),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: Colors.white60, fontSize: 10),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarCard({
    required String emoji,
    required String title,
    required String asset,
  }) {
    final isSelected = _selectedAsset == asset;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedAsset = asset);
        widget.onRiveAssetChanged?.call(asset);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Switched AI Buddy to $title! ✨'), duration: const Duration(seconds: 1)),
        );
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xffec4899).withOpacity(0.22) : const Color(0xff14102e),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? const Color(0xffec4899) : Colors.white.withOpacity(0.08),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 30)),
            const SizedBox(height: 6),
            Text(
              title,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.white70,
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
