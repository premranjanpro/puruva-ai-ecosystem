import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/premium_widgets.dart';
import '../services/api_client.dart';
import 'withdrawal_screen.dart';
import 'login_screen.dart';

class HostDashboardScreen extends StatefulWidget {
  const HostDashboardScreen({super.key});

  @override
  State<HostDashboardScreen> createState() => _HostDashboardScreenState();
}

class _HostDashboardScreenState extends State<HostDashboardScreen> with SingleTickerProviderStateMixin {
  bool isLoading = false;
  bool isCheckingHost = true;
  bool isApprovedHost = false;
  String presenceStatus = 'offline';
  String? scheduledOnlineTime;
  String? scheduledOfflineTime;
  double availableEarnings = 0.0;
  double pendingWithdrawals = 0.0;
  double totalEarnings = 0.0;

  // Referral & Rewards State
  String referralCode = '';
  String shareLink = '';
  String shareMessage = '';
  double rewardAmount = 10.0;
  int totalInvited = 0;
  double totalEarned = 0.0;
  bool isCodeCopied = false;

  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    verifyHostAndLoad();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void verifyHostAndLoad() async {
    setState(() => isCheckingHost = true);
    try {
      final user = ApiClient.user;
      final role = (user?['role'] ?? user?['Role'])?.toString().toLowerCase();
      final isHLocal = user?['isHost'] == true ||
          user?['is_host'] == true ||
          user?['isHostApproved'] == true ||
          user?['is_host_approved'] == true ||
          role == 'host';
      if (isHLocal && mounted) {
        setState(() => isApprovedHost = true);
      }

      final statusRes = await ApiClient.get('/api/host/status');
      if (statusRes != null && mounted) {
        final approved = statusRes['isHost'] == true ||
            statusRes['isApproved'] == true ||
            statusRes['role'] == 'host';
        setState(() {
          isApprovedHost = approved;
          isCheckingHost = false;
        });

        if (approved) {
          fetchPresence();
          fetchEarnings();
          fetchReferralInfo();
        }
      } else {
        if (mounted) setState(() => isCheckingHost = false);
      }
    } catch (_) {
      if (mounted) setState(() => isCheckingHost = false);
    }
  }

  void fetchEarnings() async {
    try {
      final res = await ApiClient.get('/api/host/earnings');
      if (res != null && mounted) {
        setState(() {
          availableEarnings = double.tryParse(res['available']?.toString() ?? '0') ?? 0.0;
          pendingWithdrawals = double.tryParse(res['pendingWithdrawals']?.toString() ?? '0') ?? 0.0;
          totalEarnings = double.tryParse(res['total']?.toString() ?? '0') ?? 0.0;
        });
      }
    } catch (_) {}
  }

  void fetchPresence() async {
    if (ApiClient.user == null) return;
    setState(() => isLoading = true);
    try {
      final res = await ApiClient.get('/api/hosts/${ApiClient.user!['id']}/availability');
      if (mounted) {
        setState(() {
          presenceStatus = res['status'] ?? 'offline';
          scheduledOnlineTime = res['scheduleOnlineAt'];
          scheduledOfflineTime = res['scheduleOfflineAt'];
          isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  void fetchReferralInfo() async {
    try {
      final res = await ApiClient.get('/api/referral/my-info');
      if (res != null && mounted) {
        setState(() {
          referralCode = res['referral_code']?.toString() ?? '';
          shareLink = res['share_link']?.toString() ?? 'https://pruva.app/join?ref=$referralCode';
          shareMessage = res['share_message']?.toString() ??
              'Hey! Join Pruva Voice App using my referral code $referralCode to get instant bonus wallet balance! Download now: $shareLink';
          rewardAmount = double.tryParse(res['reward_per_referral']?.toString() ?? '10') ?? 10.0;
          totalInvited = int.tryParse(res['total_invited']?.toString() ?? '0') ?? 0;
          totalEarned = double.tryParse(res['total_earned']?.toString() ?? '0') ?? 0.0;
        });
      }
    } catch (_) {}
  }

  void updatePresence({
    required String status,
    DateTime? onlineAt,
    DateTime? offlineAt,
  }) async {
    setState(() => isLoading = true);
    try {
      await ApiClient.post('/api/hosts/presence', {
        'status': status,
        'scheduleOnlineAt': onlineAt?.toUtc().toIso8601String(),
        'scheduleOfflineAt': offlineAt?.toUtc().toIso8601String(),
      });
      fetchPresence();
    } catch (e) {
      if (mounted) {
        setState(() => isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update presence: $e')),
        );
      }
    }
  }

  DateTime getTargetTime(int hour, int minute) {
    final now = DateTime.now();
    var target = DateTime(now.year, now.month, now.day, hour, minute);
    if (target.isBefore(now)) {
      target = target.add(const Duration(days: 1));
    }
    return target;
  }

  void _copyReferralCode() {
    if (referralCode.isEmpty) return;
    Clipboard.setData(ClipboardData(text: referralCode));
    setState(() => isCodeCopied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.greenAccent),
            const SizedBox(width: 8),
            Text('Referral code $referralCode copied to clipboard!'),
          ],
        ),
        backgroundColor: const Color(0xff1e1a38),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => isCodeCopied = false);
    });
  }

  void _openShareSheet() {
    final msg = shareMessage.isNotEmpty
        ? shareMessage
        : 'Hey! Join Pruva Voice App using my referral code $referralCode to get instant bonus wallet balance! Download now: $shareLink';

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xff120e24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Share Referral Link',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white54),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Share with friends and earn ₹${rewardAmount.toStringAsFixed(0)} cash directly in your wallet on every sign-up!',
              style: const TextStyle(fontSize: 13, color: Colors.white70, height: 1.4),
            ),
            const SizedBox(height: 20),

            // WhatsApp Share Option
            ListTile(
              onTap: () {
                Clipboard.setData(ClipboardData(text: msg));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Invite message copied! Open WhatsApp & paste into any chat or status.'),
                    backgroundColor: Color(0xff059669),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              tileColor: const Color(0xff25D366).withOpacity(0.15),
              leading: const CircleAvatar(
                backgroundColor: Color(0xff25D366),
                child: Icon(Icons.chat, color: Colors.white, size: 20),
              ),
              title: const Text('Share on WhatsApp', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              subtitle: const Text('Copies message ready to paste in WhatsApp', style: TextStyle(color: Colors.white60, fontSize: 11)),
              trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white54, size: 14),
            ),
            const SizedBox(height: 10),

            // Copy Link Option
            ListTile(
              onTap: () {
                Clipboard.setData(ClipboardData(text: shareLink));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Referral link copied to clipboard!'),
                    backgroundColor: Color(0xff6366f1),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              tileColor: Colors.white.withOpacity(0.06),
              leading: const CircleAvatar(
                backgroundColor: Color(0xff6366f1),
                child: Icon(Icons.link_rounded, color: Colors.white, size: 20),
              ),
              title: const Text('Copy Referral Link', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              subtitle: Text(shareLink, style: const TextStyle(color: Colors.white60, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.copy_rounded, color: Colors.white54, size: 16),
            ),
            const SizedBox(height: 10),

            // Copy Invite Code Only
            ListTile(
              onTap: () {
                Clipboard.setData(ClipboardData(text: referralCode));
                Navigator.pop(ctx);
                _copyReferralCode();
              },
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              tileColor: Colors.white.withOpacity(0.06),
              leading: const CircleAvatar(
                backgroundColor: Color(0xfff59e0b),
                child: Icon(Icons.confirmation_number_rounded, color: Colors.white, size: 20),
              ),
              title: const Text('Copy Invite Code Only', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              subtitle: Text('Code: $referralCode', style: const TextStyle(color: Colors.amberAccent, fontSize: 11, fontWeight: FontWeight.w700)),
              trailing: const Icon(Icons.copy_rounded, color: Colors.white54, size: 16),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isCheckingHost) {
      return const PremiumScaffold(
        child: Center(
          child: CircularProgressIndicator(color: Colors.purpleAccent),
        ),
      );
    }

    if (!isApprovedHost) {
      return PremiumScaffold(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.pinkAccent.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.lock_person_rounded, size: 60, color: Colors.pinkAccent),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Host Studio Only',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.white),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Host Studio and Withdrawal features are exclusively restricted to verified hosts. Regular caller accounts cannot access host earnings or payouts.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white60, fontSize: 14, height: 1.4),
                ),
                const SizedBox(height: 28),
                PremiumButton(
                  text: 'Return to Home',
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final hasScheduled = scheduledOnlineTime != null || scheduledOfflineTime != null;
    final isOnline = presenceStatus == 'online';
    final user = ApiClient.user;
    final hostUsername = user?['username'] ?? user?['Username'] ?? 'Host';

    return PremiumScaffold(
      child: RefreshIndicator(
        onRefresh: () async {
          fetchPresence();
          fetchEarnings();
          fetchReferralInfo();
        },
        color: const Color(0xffa855f7),
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          children: [
            // Top Header: Title, Host Badge & Logout
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Host Studio',
                          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -0.5, color: Colors.white),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xff8b5cf6), Color(0xffd946ef)],
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.verified_rounded, color: Colors.white, size: 12),
                              SizedBox(width: 4),
                              Text('PRO HOST', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Welcome back, @$hostUsername',
                      style: const TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                  ],
                ),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
                      onPressed: () {
                        fetchPresence();
                        fetchEarnings();
                        fetchReferralInfo();
                      },
                      tooltip: 'Refresh Stats',
                    ),
                    IconButton(
                      onPressed: () async {
                        await ApiClient.clearSession();
                        if (context.mounted) {
                          Navigator.pushAndRemoveUntil(
                            context,
                            MaterialPageRoute(builder: (_) => const LoginScreen()),
                            (route) => false,
                          );
                        }
                      },
                      icon: const Icon(Icons.logout_rounded, color: Colors.redAccent),
                      tooltip: 'Logout',
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 1. Availability Status Card (Hero with glow)
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isOnline
                      ? [const Color(0xff064e3b).withOpacity(0.7), const Color(0xff022c22).withOpacity(0.7)]
                      : [const Color(0xff450a0a).withOpacity(0.7), const Color(0xff180505).withOpacity(0.7)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isOnline ? const Color(0xff10b981).withOpacity(0.4) : const Color(0xffef4444).withOpacity(0.4),
                ),
                boxShadow: [
                  BoxShadow(
                    color: isOnline ? const Color(0xff10b981).withOpacity(0.15) : const Color(0xffef4444).withOpacity(0.15),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(18.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          AnimatedBuilder(
                            animation: _pulseController,
                            builder: (context, child) {
                              return Container(
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isOnline ? const Color(0xff34d399) : const Color(0xfff87171),
                                  boxShadow: [
                                    BoxShadow(
                                      color: isOnline
                                          ? const Color(0xff34d399).withOpacity(0.3 + 0.5 * _pulseController.value)
                                          : const Color(0xfff87171).withOpacity(0.2),
                                      blurRadius: 10 * _pulseController.value + 4,
                                      spreadRadius: 2 * _pulseController.value,
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isOnline ? 'You are Online' : 'You are Offline',
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
                              ),
                              Text(
                                isOnline ? 'Receiving caller connection requests' : 'Switch ON to start receiving calls',
                                style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 11.5),
                              ),
                            ],
                          ),
                        ],
                      ),
                      isLoading
                          ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Switch(
                              value: isOnline,
                              activeColor: const Color(0xff34d399),
                              inactiveThumbColor: Colors.white54,
                              inactiveTrackColor: Colors.white12,
                              onChanged: (val) {
                                updatePresence(status: val ? 'online' : 'offline');
                              },
                            ),
                    ],
                  ),
                  if (hasScheduled) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(10)),
                      child: Row(
                        children: [
                          const Icon(Icons.alarm_rounded, color: Colors.cyanAccent, size: 16),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              scheduledOnlineTime != null
                                  ? 'Scheduled to go Online at: ${DateTime.parse(scheduledOnlineTime!).toLocal().toString().substring(11, 16)}'
                                  : 'Scheduled to go Offline at: ${DateTime.parse(scheduledOfflineTime!).toLocal().toString().substring(11, 16)}',
                              style: const TextStyle(color: Colors.cyanAccent, fontSize: 12, fontWeight: FontWeight.w700),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.cancel, color: Colors.white38, size: 16),
                            onPressed: () {
                              updatePresence(status: presenceStatus);
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 2. REFER & EARN ₹10 CASH HUB (The User's Core Request)
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xff431407), Color(0xff1e1b4b), Color(0xff311042)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: const Color(0xfff59e0b).withOpacity(0.5),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xfff59e0b).withOpacity(0.15),
                    blurRadius: 18,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Badge & Title
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xfff59e0b).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xfff59e0b)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.card_giftcard_rounded, color: Color(0xfffbbf24), size: 14),
                            const SizedBox(width: 4),
                            Text(
                              '₹${rewardAmount.toStringAsFixed(0)} CASH PER REFERRAL',
                              style: const TextStyle(
                                color: Color(0xfffbbf24),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xff10b981).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          '⚡ INSTANT WALLET CREDIT',
                          style: TextStyle(color: Color(0xff34d399), fontSize: 9.5, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  const Text(
                    'Refer Friends & Earn ₹10 Cash!',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Apne doston ko apna referral link share karein. Jaise hi wo join karenge, aapke wallet me seedha ₹10 credit ho jayega!',
                    style: TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.35),
                  ),
                  const SizedBox(height: 14),

                  // Referral Code Container with 1-Tap Copy
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withOpacity(0.12)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'YOUR REFERRAL CODE',
                              style: TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              referralCode.isNotEmpty ? referralCode : 'LOADING...',
                              style: const TextStyle(
                                color: Color(0xfffcd34d),
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                        GestureDetector(
                          onTap: _copyReferralCode,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: isCodeCopied ? const Color(0xff10b981) : const Color(0xff6366f1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(isCodeCopied ? Icons.check_rounded : Icons.copy_rounded, color: Colors.white, size: 15),
                                const SizedBox(width: 5),
                                Text(
                                  isCodeCopied ? 'COPIED!' : 'COPY CODE',
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Share Buttons (WhatsApp & Link Share)
                  Row(
                    children: [
                      // WhatsApp Share Button
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            final msg = shareMessage.isNotEmpty
                                ? shareMessage
                                : 'Hey! Join Pruva Voice App using my referral code $referralCode to get instant bonus wallet balance! Download now: $shareLink';
                            Clipboard.setData(ClipboardData(text: msg));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Invite text copied! Open WhatsApp & paste in chat/status.'),
                                backgroundColor: Color(0xff059669),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                          child: Container(
                            height: 44,
                            decoration: BoxDecoration(
                              color: const Color(0xff25D366),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xff25D366).withOpacity(0.35),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.chat_bubble_rounded, color: Colors.white, size: 16),
                                SizedBox(width: 6),
                                Text(
                                  'Share on WhatsApp',
                                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12.5),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),

                      // More Share Options
                      GestureDetector(
                        onTap: _openShareSheet,
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withOpacity(0.15)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.share_rounded, color: Colors.white, size: 16),
                              SizedBox(width: 6),
                              Text(
                                'More',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Referral Live Stats Row
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.25),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Friends Joined', style: TextStyle(color: Colors.white54, fontSize: 11)),
                              const SizedBox(height: 2),
                              Text(
                                '$totalInvited Friends',
                                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                        Container(width: 1, height: 28, color: Colors.white24),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Wallet Cash Earned', style: TextStyle(color: Colors.white54, fontSize: 11)),
                              const SizedBox(height: 2),
                              Text(
                                '₹${totalEarned.toStringAsFixed(2)}',
                                style: const TextStyle(color: Color(0xff34d399), fontSize: 16, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // 3. Host Earnings Card
            PremiumCard(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.greenAccent.withOpacity(0.15),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.currency_rupee_rounded, color: Colors.greenAccent, size: 20),
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'Host Call Earnings',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
                            ),
                          ],
                        ),
                        Text(
                          '₹${availableEarnings.toStringAsFixed(2)}',
                          style: const TextStyle(color: Colors.greenAccent, fontSize: 18, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Pending Payout: ₹${pendingWithdrawals.toStringAsFixed(2)}',
                          style: const TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                        Text(
                          'Total Earned: ₹${totalEarnings.toStringAsFixed(2)}',
                          style: const TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            PremiumButton(
              text: 'Withdraw via UPI / QR',
              onTap: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const WithdrawalScreen()));
                fetchEarnings();
              },
            ),
            const SizedBox(height: 16),

            // 4. Scheduling Options Card
            PremiumCard(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Scheduler Actions', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
                    const SizedBox(height: 4),
                    const Text('Set automated schedules to control when you receive calls.', style: TextStyle(fontSize: 12, color: Colors.white54)),
                    const SizedBox(height: 14),
                    if (isOnline) ...[
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white10,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          updatePresence(
                            status: 'online',
                            offlineAt: DateTime.now().add(const Duration(minutes: 30)),
                          );
                        },
                        child: const ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.timer_outlined, color: Colors.purpleAccent),
                          title: Text('Go Offline after 30 Mins', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white10,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          updatePresence(
                            status: 'online',
                            offlineAt: getTargetTime(22, 0),
                          );
                        },
                        child: const ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.nights_stay_rounded, color: Colors.purpleAccent),
                          title: Text('Go Offline at 10:00 PM', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ] else ...[
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white10,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          updatePresence(
                            status: 'offline',
                            onlineAt: DateTime.now().add(const Duration(hours: 1)),
                          );
                        },
                        child: const ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.hourglass_top_rounded, color: Colors.purpleAccent),
                          title: Text('Go Online after 1 Hour', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white10,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          updatePresence(
                            status: 'offline',
                            onlineAt: getTargetTime(14, 0),
                          );
                        },
                        child: const ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.wb_sunny_rounded, color: Colors.purpleAccent),
                          title: Text('Go Online at 2:00 PM', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
