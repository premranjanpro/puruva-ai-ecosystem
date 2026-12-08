import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../localization/app_text.dart';
import '../theme/app_theme.dart';
import '../widgets/premium_widgets.dart';
import '../services/api_client.dart';
import 'calling_screen.dart';
import 'wallet_screen.dart';
import 'host_dashboard_screen.dart';
import 'call_history_screen.dart';
import 'ai_talk_screen.dart';
import 'direct_chat_screen.dart';
import '../services/ai_call_service.dart';
import '../features/profile_match/profile_match_setup_screen.dart';
import '../features/profile_match/profile_match_quiz_screen.dart';
import '../games/game_registry.dart';
import '../games/all_games_screen.dart';
import '../services/signalr_service.dart';
import 'profile_setup_screen.dart';

class HostCardData {
  final String id;
  final String phone;
  final String username, gender, category, rate;
  final double rating;
  final bool online;
  final String city;
  final int? age;
  final String languages;
  final bool isHost;
  HostCardData(
    this.id,
    this.phone,
    this.username,
    this.gender,
    this.category,
    this.rate,
    this.rating,
    this.online, {
    this.city = 'Delhi',
    this.age,
    this.languages = 'Hindi, Hinglish',
    this.isHost = true,
  });
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int index = 0;
  List<HostCardData> hosts = [];
  bool isLoading = false;
  bool _isAiVisible = false;
  String _selectedFilter = 'all'; // 'all', 'female', 'male', 'popular', 'top'

  List<dynamic> dashboardCampaigns = [];
  Set<int> dismissedCampaignIds = {};
  double _walletBalance = 0.0;
  bool _isHost = false;

  Future<void> _checkHostStatus() async {
    try {
      final user = ApiClient.user;
      final role = (user?['role'] ?? user?['Role'])?.toString().toLowerCase();
      final isHostLocal = user?['isHost'] == true || user?['is_host'] == true || user?['isHostApproved'] == true || user?['is_host_approved'] == true || role == 'host';
      if (isHostLocal && mounted) {
        setState(() => _isHost = true);
      }

      final res = await ApiClient.get('/api/host/status');
      if (res != null && mounted) {
        setState(() {
          _isHost = res['isHost'] == true || res['isApproved'] == true || res['role'] == 'host';
        });
      }
    } catch (_) {}
  }

  Future<void> _fetchWalletBalance() async {
    try {
      final res = await ApiClient.get('/api/wallet');
      if (res != null && res['wallet'] != null && res['wallet']['balance'] != null) {
        final bal = double.tryParse(res['wallet']['balance'].toString()) ?? 0.0;
        if (mounted) {
          setState(() {
            _walletBalance = bal;
          });
        }
        if (ApiClient.user != null) {
          ApiClient.user!['wallet_balance'] = bal;
        }
      }
    } catch (_) {}
  }

  Future<void> checkAiVisibility() async {
    final visible = await AiCallService.checkAiVisibility();
    if (mounted) {
      setState(() => _isAiVisible = visible);
    }
  }

  @override
  void initState() {
    super.initState();
    checkAiVisibility();
    _fetchWalletBalance();
    _checkHostStatus();
    loadDismissedCampaigns();
    fetchDashboardCampaigns();
    SignalRService().init();
    SignalRService().onPresenceChanged = (userId, status) {
      if (!mounted) return;
      setState(() {
        for (var i = 0; i < hosts.length; i++) {
          if (hosts[i].id == userId) {
            hosts[i] = HostCardData(
              hosts[i].id,
              hosts[i].phone,
              hosts[i].username,
              hosts[i].gender,
              hosts[i].category,
              hosts[i].rate,
              hosts[i].rating,
              status == 'online',
              city: hosts[i].city,
              age: hosts[i].age,
              languages: hosts[i].languages,
            );
          }
        }
      });
    };
    fetchHosts();
  }

  Future<void> loadDismissedCampaigns() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList('dismissed_campaign_ids') ?? [];
      if (mounted) {
        setState(() {
          dismissedCampaignIds = list.map((e) => int.tryParse(e)).whereType<int>().toSet();
        });
      }
    } catch (e) {
      print('Error loading dismissed campaigns: $e');
    }
  }

  Future<void> dismissCampaign(int id) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      setState(() {
        dismissedCampaignIds.add(id);
      });
      await prefs.setStringList('dismissed_campaign_ids', dismissedCampaignIds.map((e) => e.toString()).toList());
    } catch (e) {
      print('Error dismissing campaign: $e');
    }
  }

  Future<void> fetchDashboardCampaigns() async {
    try {
      final res = await ApiClient.get('/api/admin/dashboard-campaigns');
      if (res is List && mounted) {
        setState(() {
          dashboardCampaigns = res;
        });
      }
    } catch (e) {
      print('Error fetching dashboard campaigns: $e');
    }
  }

  void fetchHosts() async {
    setState(() => isLoading = true);
    try {
      final List<dynamic> data = await ApiClient.get('/api/hosts') as List<dynamic>;
      final myId = ApiClient.user?['id']?.toString();
      
      final mapped = data.map((h) {
        final presence = h['presence'] ?? 'offline';
        final rawAge = h['age'];
        final parsedAge = rawAge != null ? int.tryParse(rawAge.toString()) : null;
        final rawCity = h['city']?.toString()?.trim();
        final usernameStr = (h['username'] ?? '').toString().toLowerCase();
        final city = (rawCity != null && rawCity.isNotEmpty)
            ? rawCity
            : (usernameStr.contains('5542') || usernameStr.contains('priya') ? 'Patna' : 'Delhi');
        final languages = h['languages']?.toString() ?? 'Hindi, English';
        final isHost = h['is_host'] == true;

        return HostCardData(
          h['id']?.toString() ?? '',
          h['phone']?.toString() ?? '',
          '@${h['username'] ?? 'User'}',
          h['display_gender'] ?? 'Neutral',
          h['category'] ?? (isHost ? 'Social' : 'Friend'),
          '₹${h['rate_per_minute'] ?? 5}/min',
          double.tryParse(h['rating_avg']?.toString() ?? '0.0') ?? 4.8,
          presence == 'online',
          city: city,
          age: parsedAge,
          languages: languages,
          isHost: isHost,
        );
      }).toList();

      // Exclude currently logged in user
      final otherProfiles = mapped.where((h) => myId == null || h.id != myId).toList();
      
      // Separate into online (hosts & users) and offline (hosts & users)
      // Online profiles appear first, offline profiles follow
      final onlineProfiles = otherProfiles.where((h) => h.online).toList();
      final offlineProfiles = otherProfiles.where((h) => !h.online).toList();
      
      final sortedHosts = [...onlineProfiles, ...offlineProfiles];

      setState(() {
        hosts = sortedHosts;
        isLoading = false;
      });
    } catch (e) {
      setState(() => isLoading = false);
      print('Error fetching hosts: $e');
    }
  }

  Widget buildDashboardBanners() {
    final activeBanners = dashboardCampaigns.where((c) {
      final id = int.tryParse(c['id']?.toString() ?? '');
      if (id == null) return false;
      return !dismissedCampaignIds.contains(id);
    }).toList();

    if (activeBanners.isEmpty) return const SizedBox.shrink();

    return Column(
      children: activeBanners.map<Widget>((camp) {
        final id = int.tryParse(camp['id']?.toString() ?? '') ?? 0;
        final title = camp['title']?.toString() ?? '';
        final body = camp['body']?.toString() ?? '';
        final imageUrl = camp['image_url']?.toString();
        final isDismissible = camp['is_dismissible'] as bool? ?? true;

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              colors: [Color(0xFF2E0854), Color(0xFF180236)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: Colors.purpleAccent.withOpacity(0.3),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.purpleAccent.withOpacity(0.1),
                blurRadius: 15,
                spreadRadius: 2,
              )
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (imageUrl != null && imageUrl.isNotEmpty)
                      Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                        height: 140,
                        errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 8),
                          HtmlWidget(
                            body,
                            textStyle: TextStyle(
                              color: Colors.white.withOpacity(0.8),
                              fontSize: 13,
                              height: 1.4,
                            ),
                            customStylesBuilder: (element) {
                              if (element.localName == 'a') {
                                return {'color': '#FF00FF', 'text-decoration': 'none'};
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (isDismissible)
                  Positioned(
                    right: 8,
                    top: 8,
                    child: GestureDetector(
                      onTap: () => dismissCampaign(id),
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: Colors.black.withOpacity(0.5),
                        child: Icon(Icons.close, size: 16, color: Colors.white.withOpacity(0.75)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildProfileMatchBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [Color(0xFF3F0A43), Color(0xFF220845)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: Colors.pinkAccent.withOpacity(0.35),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.pinkAccent.withOpacity(0.12),
            blurRadius: 14,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.pinkAccent.withOpacity(0.2),
                ),
                child: const Text('💖', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Who Knows Me Better?',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colors.pinkAccent.withOpacity(0.25),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'MATCH',
                            style: TextStyle(color: Colors.pinkAccent, fontSize: 8, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '10 personal vibe questions for friends to guess!',
                      style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.pinkAccent.shade400,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 0,
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ProfileMatchSetupScreen()),
                    );
                  },
                  icon: const Icon(Icons.edit_note_rounded, size: 16),
                  label: const Text(
                    'Set My Answers',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.white.withOpacity(0.25)),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ProfileMatchQuizScreen(
                          targetUserName: 'Your Friend',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.psychology_rounded, size: 16, color: Colors.white70),
                  label: const Text(
                    'Guess Vibe',
                    style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAiSuperCard() {
    if (!_isAiVisible) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF350B59), Color(0xFF1B143E), Color(0xFF0F172A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.purpleAccent.withOpacity(0.35), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.purpleAccent.withOpacity(0.18),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [Color(0xFF8B5CF6), Color(0xFFEC4899)],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF8B5CF6).withOpacity(0.4),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Pruva Smart AI',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: Colors.greenAccent.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.greenAccent.withOpacity(0.4)),
                          ),
                          child: const Text('ONLINE', style: TextStyle(color: Colors.greenAccent, fontSize: 8, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Voice AI • Matchmaker • Kids Tutor',
                      style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiTalkScreen())),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF6366F1), Color(0xFFA855F7), Color(0xFFEC4899)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFA855F7).withOpacity(0.4),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.phone_in_talk_rounded, color: Colors.white, size: 14),
                      SizedBox(width: 5),
                      Text(
                        'Call AI',
                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildAiPill(
                  icon: Icons.people_alt_rounded,
                  label: 'Girl/Boy Match',
                  color: Colors.pinkAccent,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiTalkScreen())),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildAiPill(
                  icon: Icons.school_rounded,
                  label: 'Kids Tutor 🎓',
                  color: Colors.amberAccent,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiTalkScreen())),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildAiPill(
                  icon: Icons.mic_rounded,
                  label: 'Voice AI 🎙️',
                  color: Colors.cyanAccent,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AiTalkScreen())),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAiPill({required IconData icon, required String label, required Color color, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.35)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileSetupBanner() {
    final user = ApiClient.user;
    final city = user?['city']?.toString();
    if (city != null && city.trim().isNotEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [Colors.purple.shade900.withOpacity(0.65), const Color(0xFF1E1B4B)],
        ),
        border: Border.all(color: Colors.purpleAccent.withOpacity(0.4)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.purpleAccent.withOpacity(0.25),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person_pin_rounded, color: Colors.purpleAccent, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Profile Setup ✨',
                  style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 2),
                Text(
                  'Set your Age, City & Languages (Hindi, English, etc.) for instant matching.',
                  style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileSetupScreen()));
              if (mounted) setState(() {});
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.purpleAccent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Setup', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );
  }

  Widget _buildGameZoneSection() {
    final games = GameRegistry.allGames;
    if (games.isEmpty) return const SizedBox.shrink();

    // Show top 4 featured games on the dashboard
    final featuredGames = games.take(4).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.sports_esports_rounded, color: Colors.cyanAccent, size: 20),
            const SizedBox(width: 8),
            const Text(
              'Game Arcade',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const Spacer(),
            // Clickable badge showing 8 Games Available that opens AllGamesScreen
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AllGamesScreen()),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF8B5CF6), Color(0xFFEC4899)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFEC4899).withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${games.length} Games Available 🎮',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_forward_ios_rounded, size: 10, color: Colors.white),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 120,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            // 4 featured games + 1 "View All 8 Games" card
            itemCount: featuredGames.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (ctx, i) {
              // 5th item: View All 8 Games card
              if (i == featuredGames.length) {
                return GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AllGamesScreen()),
                    );
                  },
                  child: Container(
                    width: 220,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1E1035), Color(0xFF3B1259)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(
                        color: Colors.purpleAccent.withOpacity(0.5),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.purpleAccent.withOpacity(0.2),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.purpleAccent.withOpacity(0.2),
                          ),
                          child: const Icon(Icons.grid_view_rounded, color: Colors.purpleAccent, size: 26),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'View All 8 Games',
                                style: TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.bold),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Couple, Romance & Arcade',
                                style: TextStyle(color: Colors.purpleAccent, fontSize: 10, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.arrow_forward_rounded, color: Colors.white70, size: 20),
                      ],
                    ),
                  ),
                );
              }

              final game = featuredGames[i];
              return GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (c) => game.buildGameScreen(c)),
                  );
                },
                child: Container(
                  width: 260,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                      colors: game.gradient,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: game.gradient.first.withOpacity(0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withOpacity(0.2),
                        ),
                        child: Icon(game.icon, color: Colors.white, size: 26),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.3),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                game.category.toUpperCase(),
                                style: const TextStyle(color: Colors.amberAccent, fontSize: 8.5, fontWeight: FontWeight.bold),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              game.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              game.subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Colors.white.withOpacity(0.85), fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 28),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildFilterChips() {
    final filters = [
      {'key': 'all', 'label': 'All Hosts', 'icon': Icons.public_rounded},
      {'key': 'patna', 'label': 'Patna 📍', 'icon': Icons.location_city_rounded},
      {'key': 'delhi', 'label': 'Delhi 📍', 'icon': Icons.location_on_rounded},
      {'key': 'female', 'label': 'Girls 👧', 'icon': Icons.female_rounded},
      {'key': 'male', 'label': 'Boys 👦', 'icon': Icons.male_rounded},
      {'key': 'top', 'label': '⭐ Top Rated', 'icon': Icons.star_rounded},
    ];

    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: filters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (ctx, i) {
          final f = filters[i];
          final isSelected = _selectedFilter == f['key'];
          return GestureDetector(
            onTap: () {
              setState(() => _selectedFilter = f['key'] as String);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: isSelected
                    ? const LinearGradient(
                        colors: [Color(0xFF9333EA), Color(0xFFC026D3)],
                      )
                    : null,
                color: isSelected ? null : Colors.white.withOpacity(0.06),
                border: Border.all(
                  color: isSelected ? Colors.purpleAccent : Colors.white.withOpacity(0.12),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    f['icon'] as IconData,
                    size: 14,
                    color: isSelected ? Colors.white : Colors.white70,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    f['label'] as String,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white70,
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInteractiveHeader() {
    final user = ApiClient.user;
    final username = user?['username'] ?? user?['display_name'] ?? 'User';
    final gender = (user?['display_gender'] ?? 'neutral').toString().toLowerCase();
    final isFemale = gender == 'female';

    final hour = DateTime.now().hour;
    final String greetingTime;
    if (hour < 12) {
      greetingTime = 'Good Morning ☀️';
    } else if (hour < 17) {
      greetingTime = 'Good Afternoon 🌤️';
    } else {
      greetingTime = 'Good Evening ✨';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF1E1035), Color(0xFF140B24), Color(0xFF0C0717)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.purpleAccent.withOpacity(0.25), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8B5CF6).withOpacity(0.14),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              // User Avatar with animated gradient ring and online pulse dot
              GestureDetector(
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileSetupScreen()));
                  _checkHostStatus();
                  _fetchWalletBalance();
                  if (mounted) setState(() {});
                },
                child: Stack(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFFEC4899), Color(0xFF8B5CF6), Color(0xFF38BDF8)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF8B5CF6).withOpacity(0.35),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: CircleAvatar(
                        radius: 21,
                        backgroundColor: const Color(0xFF1E1435),
                        child: Text(
                          isFemale ? '🌸' : (gender == 'male' ? '⚡' : '👑'),
                          style: const TextStyle(fontSize: 20),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 1,
                      right: 1,
                      child: Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF10B981),
                          border: Border.all(color: const Color(0xFF140B24), width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),

              // Greeting & Username + Dynamic VIP / Host Badge (Overflow-proof)
              Expanded(
                child: GestureDetector(
                  onTap: () async {
                    await Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileSetupScreen()));
                    _checkHostStatus();
                    _fetchWalletBalance();
                    if (mounted) setState(() {});
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              greetingTime,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.72),
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: _isHost ? Colors.pink.withOpacity(0.2) : Colors.amber.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: _isHost ? Colors.pinkAccent.withOpacity(0.6) : Colors.amberAccent.withOpacity(0.5),
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _isHost ? Icons.mic_rounded : Icons.verified_rounded,
                                  size: 8.5,
                                  color: _isHost ? Colors.pinkAccent : Colors.amberAccent,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  _isHost ? 'HOST' : 'VIP',
                                  style: TextStyle(
                                    color: _isHost ? Colors.pinkAccent : Colors.amberAccent,
                                    fontSize: 8,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              '@$username',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 3),
                          Icon(Icons.edit_rounded, size: 11, color: Colors.white.withOpacity(0.4)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(width: 8),

              // Interactive Cyber-Gold Wallet Balance Pill
              GestureDetector(
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()));
                  _fetchWalletBalance();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF382305), Color(0xFF221402)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.amberAccent.withOpacity(0.55), width: 1.1),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.amber.withOpacity(0.22),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('🪙', style: TextStyle(fontSize: 13)),
                      const SizedBox(width: 3.5),
                      Text(
                        '₹${_walletBalance.toStringAsFixed(0)}',
                        style: const TextStyle(
                          color: Colors.amberAccent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(width: 4.5),
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.amberAccent,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.add, size: 8.5, color: Colors.black),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 11),
          // Action Buttons: Call History, Host Mode (Approved Hosts Only), Safe Profile
          Row(
            children: [
              _buildHeaderActionChip(
                icon: Icons.history_rounded,
                label: 'Call History',
                color: Colors.cyanAccent,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CallHistoryScreen())),
              ),
              if (_isHost) ...[
                const SizedBox(width: 7),
                _buildHeaderActionChip(
                  icon: Icons.mic_external_on_rounded,
                  label: 'Host Studio',
                  color: Colors.pinkAccent,
                  isLive: true,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const HostDashboardScreen())),
                ),
              ],
              const SizedBox(width: 7),
              _buildHeaderActionChip(
                icon: Icons.shield_rounded,
                label: 'My Profile',
                color: Colors.purpleAccent,
                onTap: () async {
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileSetupScreen()));
                  _checkHostStatus();
                  _fetchWalletBalance();
                  if (mounted) setState(() {});
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderActionChip({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    bool isLive = false,
  }) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 5),
            decoration: BoxDecoration(
              color: color.withOpacity(0.09),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withOpacity(0.28), width: 0.9),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 13, color: color),
                const SizedBox(width: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.92),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                if (isLive) ...[
                  const SizedBox(width: 3.5),
                  Container(
                    width: 5.5,
                    height: 5.5,
                    decoration: const BoxDecoration(
                      color: Colors.redAccent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const PremiumScaffold(
        child: Center(
          child: CircularProgressIndicator(color: Colors.purpleAccent),
        ),
      );
    }

    final hasHosts = hosts.isNotEmpty;
    final host = hasHosts ? hosts[index % hosts.length] : null;

    // Filter hosts based on selected category chip
    final filteredHosts = hosts.where((h) {
      if (_selectedFilter == 'all') return true;
      if (_selectedFilter == 'patna') return h.city.toLowerCase().contains('patna');
      if (_selectedFilter == 'delhi') return h.city.toLowerCase().contains('delhi');
      if (_selectedFilter == 'female') return h.gender.toLowerCase() == 'female';
      if (_selectedFilter == 'male') return h.gender.toLowerCase() == 'male';
      if (_selectedFilter == 'top') return h.rating >= 4.5;
      return true;
    }).toList();

    return PremiumScaffold(
      child: RefreshIndicator(
        onRefresh: () async {
          checkAiVisibility();
          fetchHosts();
          fetchDashboardCampaigns();
          _fetchWalletBalance();
        },
        color: Colors.purpleAccent,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            // Modern Interactive Header Bar
            _buildInteractiveHeader(),
            const SizedBox(height: 10),

            // Profile Setup Reminder Banner (if city not filled yet)
            _buildProfileSetupBanner(),

            // 1. AI block
            _buildAiSuperCard(),

            // 2. Spotlight Highlight (ai ke baad just niche)
            if (hasHosts && host != null) ...[
              const Text(
                'Spotlight Host',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white),
              ),
              const SizedBox(height: 8),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                child: HostCard(key: ValueKey(host.username), host: host),
              ),
              PremiumButton(
                text: AppText.get('swipeNext'),
                onTap: () => setState(() => index++),
              ),
              const SizedBox(height: 14),
            ] else ...[
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(28),
                decoration: premiumBox(),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.mic_off_rounded, size: 40, color: Colors.white54),
                    SizedBox(height: 12),
                    Text(
                      'No online hosts available right now.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Pull down to refresh.',
                      style: TextStyle(color: Colors.white38, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],

            // 3. Game Arcade
            _buildGameZoneSection(),

            // 4. Who Knows Me Better? Profile Compatibility Match
            _buildProfileMatchBanner(),
            
            const SizedBox(height: 22),

            // Dynamic Filter Chips
            _buildFilterChips(),
            const SizedBox(height: 14),
            
            // Filtered Hosts List
            if (filteredHosts.isNotEmpty)
              ...filteredHosts.map((h) => HostCard(host: h, compact: true))
            else
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text('No hosts found in this filter.', style: TextStyle(color: Colors.white38)),
                ),
              ),
            
            const SizedBox(height: 18),
            buildDashboardBanners(),
          ],
        ),
      ),
    );
  }
}

class HostCard extends StatelessWidget {
  final HostCardData host;
  final bool compact;
  const HostCard({super.key, required this.host, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final isFemale = host.gender.toLowerCase() == 'female';
    final isMale = host.gender.toLowerCase() == 'male';
    final genderColor = isFemale 
        ? Colors.pinkAccent 
        : isMale 
            ? Colors.cyanAccent 
            : Colors.purpleAccent;

    final icon = isFemale 
        ? Icons.female_rounded 
        : isMale 
            ? Icons.male_rounded 
            : Icons.person_rounded;

    final decoration = compact
        ? BoxDecoration(
            color: Colors.white.withOpacity(.04),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: genderColor.withOpacity(.25), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: genderColor.withOpacity(.05),
                blurRadius: 15,
                spreadRadius: 2,
              )
            ],
          )
        : BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isFemale 
                  ? [const Color(0xff7c3aed), const Color(0xffec4899)] 
                  : [const Color(0xff06b6d4), const Color(0xff3b82f6)],
            ),
            boxShadow: [
              BoxShadow(
                color: genderColor.withOpacity(.25),
                blurRadius: 25,
                offset: const Offset(0, 8),
              )
            ],
          );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16, vertical: compact ? 10 : 14),
      decoration: decoration,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: compact ? genderColor : Colors.white, width: 2),
            ),
            child: CircleAvatar(
              radius: compact ? 18 : 22,
              backgroundColor: Colors.black26,
              child: Icon(icon, size: compact ? 20 : 24, color: compact ? genderColor : Colors.white),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        host.username,
                        style: TextStyle(
                          fontSize: compact ? 14 : 16,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: host.online ? const Color(0xFF064E3B) : Colors.white.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: host.online ? const Color(0xFF10B981) : Colors.white24,
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: host.online ? const Color(0xFF10B981) : Colors.white38,
                              boxShadow: [
                                if (host.online)
                                  BoxShadow(
                                    color: const Color(0xFF10B981).withOpacity(0.8),
                                    blurRadius: 4,
                                    spreadRadius: 1,
                                  )
                              ],
                            ),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            host.online ? 'ONLINE' : 'OFFLINE',
                            style: TextStyle(
                              color: host.online ? const Color(0xFF34D399) : Colors.white38,
                              fontSize: 7.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Text(
                      host.rate,
                      style: TextStyle(
                        color: compact ? Colors.amberAccent : Colors.amber.shade200,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.star_rounded, size: 13, color: Colors.amberAccent),
                    const SizedBox(width: 2),
                    Text(
                      host.rating.toStringAsFixed(1),
                      style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '📍 ${host.city}${host.age != null ? ' • ${host.age}y' : ''}',
                        style: TextStyle(
                          color: compact ? Colors.white60 : Colors.white.withOpacity(0.85),
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Direct Text Chat Button (Always Active)
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DirectChatScreen(
                    hostUserId: host.id,
                    hostUsername: host.username,
                    hostGender: host.gender,
                    hostRate: host.rate,
                    isHostOnline: host.online,
                  ),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.12),
                border: Border.all(color: Colors.purpleAccent.withOpacity(0.4)),
              ),
              child: const Icon(
                Icons.chat_bubble_rounded,
                color: Colors.white,
                size: 17,
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Voice Call Button (Only connects if online; if offline guides to chat)
          GestureDetector(
            onTap: host.online 
                ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => CallingScreen(hostUserId: host.id, username: host.username, rate: host.rate))) 
                : () {
                    ScaffoldMessenger.of(context).clearSnackBars();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Row(
                          children: [
                            const Icon(Icons.info_outline_rounded, color: Colors.amberAccent, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${host.username} is offline right now. You can chat with them directly! 💬',
                                style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                        action: SnackBarAction(
                          label: 'Chat Now',
                          textColor: Colors.cyanAccent,
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DirectChatScreen(
                                  hostUserId: host.id,
                                  hostUsername: host.username,
                                  hostGender: host.gender,
                                  hostRate: host.rate,
                                  isHostOnline: host.online,
                                ),
                              ),
                            );
                          },
                        ),
                        backgroundColor: const Color(0xFF22113D),
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        duration: const Duration(seconds: 4),
                      ),
                    );
                  },
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: host.online
                    ? const LinearGradient(
                        colors: [Color(0xff10b981), Color(0xff059669)],
                      )
                    : null,
                color: host.online ? null : Colors.white.withOpacity(0.08),
                border: host.online ? null : Border.all(color: Colors.white12),
                boxShadow: [
                  if (host.online)
                    BoxShadow(
                      color: const Color(0xff10b981).withOpacity(0.4),
                      blurRadius: 12,
                      spreadRadius: 1,
                    )
                ],
              ),
              child: Icon(
                host.online ? Icons.phone_in_talk_rounded : Icons.phone_disabled_rounded,
                color: host.online ? Colors.white : Colors.white38,
                size: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

