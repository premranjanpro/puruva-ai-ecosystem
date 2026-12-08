import 'dart:math';
import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../widgets/premium_widgets.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();

  int _age = 24;
  String _gender = 'female';
  String _selectedAvatar = '👑';
  final List<String> _avatarChoices = [
    '👑', '🌸', '⚡', '🦊', '🐱', '💎', '🔥', '🦋', '🌙', '🦄', '🎧', '🚀'
  ];
  final Set<String> _selectedLanguages = {'Hindi', 'Hinglish'};

  bool _isSaving = false;

  final List<String> _popularCities = [
    'Patna',
    'Delhi',
    'Mumbai',
    'Bengaluru',
    'Kolkata',
    'Pune',
    'Hyderabad',
    'Chennai',
    'Jaipur',
    'Chandigarh',
    'Lucknow',
  ];

  final List<Map<String, String>> _languageOptions = [
    {'key': 'Hindi', 'label': 'हिन्दी (Hindi)', 'icon': '🇮🇳'},
    {'key': 'English', 'label': 'English', 'icon': '🇬🇧'},
    {'key': 'Hinglish', 'label': 'Hinglish', 'icon': '🗣️'},
    {'key': 'Bengali', 'label': 'বাংলা (Bengali)', 'icon': '🌸'},
    {'key': 'Marathi', 'label': 'मराठी (Marathi)', 'icon': '🚩'},
  ];

  @override
  void initState() {
    super.initState();
    _loadCurrentProfile();
  }

  void _loadCurrentProfile() {
    final user = ApiClient.user;
    if (user != null) {
      _usernameController.text = (user['username'] as String?) ?? (user['display_name'] as String?) ?? '';
      _gender = (user['display_gender'] as String?) ?? 'female';
      _cityController.text = (user['city'] as String?) ?? '';
      _selectedAvatar = (user['profile_icon'] as String?) ?? (user['profileIcon'] as String?) ?? (_gender == 'female' ? '🌸' : '⚡');
      
      final rawAge = user['age'];
      if (rawAge != null) {
        _age = int.tryParse(rawAge.toString()) ?? 24;
      }

      final rawLanguages = user['languages'] as String?;
      if (rawLanguages != null && rawLanguages.isNotEmpty) {
        _selectedLanguages.clear();
        _selectedLanguages.addAll(rawLanguages.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty));
      }
    }

    if (_usernameController.text.isEmpty) {
      _generateRandomAlias();
    }
  }

  void _generateRandomAlias() {
    final prefixes = ['Delhi', 'Star', 'Neon', 'Cool', 'Royal', 'Mystery', 'Dream', 'Swift', 'Sunny', 'Urban'];
    final suffixes = ['Rider', 'Angel', 'Friend', 'Vibe', 'Spark', 'Hero', 'Glow', 'Heart', 'Echo', 'Knight'];
    final rng = Random();
    final randomNum = rng.nextInt(900) + 100;
    final alias = '${prefixes[rng.nextInt(prefixes.length)]}_${suffixes[rng.nextInt(suffixes.length)]}_$randomNum';
    setState(() {
      _usernameController.text = alias;
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final username = _usernameController.text.trim();
    if (username.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an anonymous alias (min 3 characters).')),
      );
      return;
    }

    final city = _cityController.text.trim();
    if (city.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select or enter your city (e.g. Delhi).')),
      );
      return;
    }

    if (_selectedLanguages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one language.')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final languagesStr = _selectedLanguages.join(',');

      await ApiClient.post('/api/users/profile', {
        'username': username,
        'displayName': username,
        'displayGender': _gender,
        'profileIcon': _selectedAvatar,
        'age': _age,
        'city': city,
        'languages': languagesStr,
      });

      // Update in-memory session
      if (ApiClient.user != null) {
        ApiClient.user!['username'] = username;
        ApiClient.user!['display_name'] = username;
        ApiClient.user!['display_gender'] = _gender;
        ApiClient.user!['profile_icon'] = _selectedAvatar;
        ApiClient.user!['age'] = _age;
        ApiClient.user!['city'] = city;
        ApiClient.user!['languages'] = languagesStr;
        await ApiClient.saveSession(ApiClient.token ?? '', ApiClient.user!);
      }

      if (!mounted) return;
      setState(() => _isSaving = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.green,
          content: Text('Profile saved successfully! Your identity remains 100% private.'),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save profile: ${e.toString().replaceAll('Exception: ', '')}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      child: Column(
        children: [
          // Header Bar
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
              ),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Profile Customizer ✨',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white),
                    ),
                    Text(
                      '100% Anonymous • Smart Matchmaking',
                      style: TextStyle(fontSize: 11, color: Colors.white54),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          Expanded(
            child: ListView(
              children: [
                // 1. Live Hero Avatar Preview & Aura Selector
                _buildHeroAvatarPreview(),

                // 2. Anonymous Alias & Screen Name Card
                _buildSectionCard(
                  title: 'Anonymous Alias / Screen Name',
                  icon: Icons.badge_rounded,
                  iconColor: Colors.purpleAccent,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.06),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.white12),
                              ),
                              child: TextField(
                                controller: _usernameController,
                                onChanged: (_) => setState(() {}),
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                                decoration: const InputDecoration(
                                  border: InputBorder.none,
                                  hintText: 'e.g. Delhi_Star_99',
                                  hintStyle: TextStyle(color: Colors.white30),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton.icon(
                            onPressed: _generateRandomAlias,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.purpleAccent.withOpacity(0.2),
                              foregroundColor: Colors.purpleAccent,
                              side: BorderSide(color: Colors.purpleAccent.withOpacity(0.4)),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            ),
                            icon: const Icon(Icons.shuffle_rounded, size: 18),
                            label: const Text('Random', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Your real name and phone are hidden. This alias is what callers will see.',
                        style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 3. Gender Selection Card
                _buildSectionCard(
                  title: 'Gender Identity',
                  icon: Icons.wc_rounded,
                  iconColor: Colors.pinkAccent,
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildGenderCard(
                          label: 'Female',
                          icon: Icons.female_rounded,
                          color: Colors.pinkAccent,
                          isSelected: _gender == 'female',
                          onTap: () => setState(() => _gender = 'female'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildGenderCard(
                          label: 'Male',
                          icon: Icons.male_rounded,
                          color: Colors.cyanAccent,
                          isSelected: _gender == 'male',
                          onTap: () => setState(() => _gender = 'male'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildGenderCard(
                          label: 'Other',
                          icon: Icons.person_rounded,
                          color: Colors.purpleAccent,
                          isSelected: _gender == 'other' || _gender == 'neutral',
                          onTap: () => setState(() => _gender = 'other'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 4. Age Selector Card
                _buildSectionCard(
                  title: 'Age',
                  icon: Icons.cake_rounded,
                  iconColor: Colors.amberAccent,
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.amber.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.amberAccent.withOpacity(0.4)),
                    ),
                    child: Text(
                      '$_age Years Old',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.amberAccent),
                    ),
                  ),
                  child: Column(
                    children: [
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: Colors.amberAccent,
                          inactiveTrackColor: Colors.white12,
                          thumbColor: Colors.white,
                          overlayColor: Colors.amberAccent.withOpacity(0.2),
                          trackHeight: 6,
                        ),
                        child: Slider(
                          value: _age.toDouble(),
                          min: 18,
                          max: 75,
                          divisions: 57,
                          onChanged: (val) {
                            setState(() {
                              _age = val.round();
                            });
                          },
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [19, 21, 24, 28, 32, 40].map((quickAge) {
                          final isSelected = _age == quickAge;
                          return GestureDetector(
                            onTap: () => setState(() => _age = quickAge),
                            child: Chip(
                              label: Text('$quickAge'),
                              backgroundColor: isSelected ? Colors.amberAccent : Colors.white.withOpacity(0.06),
                              labelStyle: TextStyle(
                                color: isSelected ? Colors.black : Colors.white70,
                                fontWeight: isSelected ? FontWeight.w900 : FontWeight.normal,
                                fontSize: 12,
                              ),
                              side: BorderSide(color: isSelected ? Colors.amberAccent : Colors.white12),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 5. City Selection Card
                _buildSectionCard(
                  title: 'City / Location (For Matchmaking)',
                  icon: Icons.location_on_rounded,
                  iconColor: Colors.cyanAccent,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: TextField(
                          controller: _cityController,
                          onChanged: (_) => setState(() {}),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            prefixIcon: Icon(Icons.near_me_rounded, color: Colors.cyanAccent, size: 20),
                            hintText: 'e.g. Delhi, Mumbai, Kolkata, Pune',
                            hintStyle: TextStyle(color: Colors.white30),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _popularCities.map((c) {
                          final isSelected = _cityController.text.trim().toLowerCase() == c.toLowerCase();
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                _cityController.text = c;
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(
                                color: isSelected ? Colors.cyanAccent.withOpacity(0.25) : Colors.white.withOpacity(0.06),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: isSelected ? Colors.cyanAccent : Colors.white12),
                              ),
                              child: Text(
                                c,
                                style: TextStyle(
                                  color: isSelected ? Colors.cyanAccent : Colors.white70,
                                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 6. Languages Spoken Card
                _buildSectionCard(
                  title: 'Languages Spoken',
                  icon: Icons.record_voice_over_rounded,
                  iconColor: Colors.pinkAccent,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Select languages you speak comfortably (caller matching filter):',
                        style: TextStyle(fontSize: 11.5, color: Colors.white.withOpacity(0.6)),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _languageOptions.map((lang) {
                          final key = lang['key']!;
                          final isSelected = _selectedLanguages.contains(key);
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                if (isSelected) {
                                  if (_selectedLanguages.length > 1) {
                                    _selectedLanguages.remove(key);
                                  }
                                } else {
                                  _selectedLanguages.add(key);
                                }
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                gradient: isSelected
                                    ? const LinearGradient(colors: [Color(0xFFEC4899), Color(0xFF8B5CF6)])
                                    : null,
                                color: isSelected ? null : Colors.white.withOpacity(0.06),
                                border: Border.all(
                                  color: isSelected ? Colors.pinkAccent : Colors.white.withOpacity(0.12),
                                  width: 1.2,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(lang['icon']!, style: const TextStyle(fontSize: 14)),
                                  const SizedBox(width: 6),
                                  Text(
                                    lang['label']!,
                                    style: TextStyle(
                                      color: isSelected ? Colors.white : Colors.white70,
                                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if (isSelected) ...[
                                    const SizedBox(width: 5),
                                    const Icon(Icons.check_rounded, size: 14, color: Colors.white),
                                  ]
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Save Profile Button with glowing gradient
                GestureDetector(
                  onTap: _isSaving ? null : _saveProfile,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF8B5CF6), Color(0xFFEC4899), Color(0xFFF43F5E)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFEC4899).withOpacity(0.4),
                          blurRadius: 18,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        _isSaving ? 'Saving Profile...' : 'Save Profile 🚀',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 30),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroAvatarPreview() {
    final alias = _usernameController.text.trim().isEmpty ? 'Your_Alias' : _usernameController.text.trim();
    final city = _cityController.text.trim().isEmpty ? 'Delhi' : _cityController.text.trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [Color(0xFF2C1045), Color(0xFF1B0F33), Color(0xFF110B22)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.purpleAccent.withOpacity(0.35), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF9333EA).withOpacity(0.2),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          // Live Avatar Circle with pulsing gradient border
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 86,
                height: 86,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFFEC4899), Color(0xFF8B5CF6), Color(0xFF06B6D4)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFEC4899).withOpacity(0.4),
                      blurRadius: 18,
                      spreadRadius: 2,
                    ),
                  ],
                ),
              ),
              Container(
                width: 78,
                height: 78,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFF160E2A),
                ),
                child: Center(
                  child: Text(
                    _selectedAvatar,
                    style: const TextStyle(fontSize: 40),
                  ),
                ),
              ),
              Positioned(
                bottom: 2,
                right: 2,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF10B981),
                    border: Border.all(color: const Color(0xFF160E2A), width: 2.5),
                  ),
                  child: const Icon(Icons.check, size: 10, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Alias & Identity Pill
          Text(
            '@$alias',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),

          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _buildPreviewChip(Icons.location_on_rounded, city, Colors.purpleAccent),
              _buildPreviewChip(Icons.cake_rounded, '$_age Yrs', Colors.pinkAccent),
              _buildPreviewChip(Icons.person_rounded, _gender.toUpperCase(), Colors.cyanAccent),
              _buildPreviewChip(Icons.verified_user_rounded, '100% Private', Colors.amberAccent),
            ],
          ),
          const SizedBox(height: 16),

          // Horizontal Avatar Selector
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Choose Your Avatar Aura ✨',
              style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _avatarChoices.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final av = _avatarChoices[i];
                final isSelected = _selectedAvatar == av;
                return GestureDetector(
                  onTap: () => setState(() => _selectedAvatar = av),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected ? Colors.purpleAccent.withOpacity(0.3) : Colors.white.withOpacity(0.06),
                      border: Border.all(
                        color: isSelected ? Colors.purpleAccent : Colors.white12,
                        width: isSelected ? 2 : 1,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: Colors.purpleAccent.withOpacity(0.4),
                                blurRadius: 10,
                                spreadRadius: 1,
                              ),
                            ]
                          : null,
                    ),
                    child: Center(
                      child: Text(av, style: const TextStyle(fontSize: 22)),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewChip(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.3), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Color iconColor,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.white.withOpacity(0.04),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildGenderCard({
    required String label,
    required IconData icon,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 78,
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.2) : Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: isSelected ? color : Colors.white12, width: isSelected ? 2 : 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 28, color: isSelected ? color : Colors.white60),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.white70,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w900 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
