import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../services/ai_call_service.dart';
import 'ai_calling_screen.dart';
import 'wallet_screen.dart';

class AiTalkScreen extends StatefulWidget {
  const AiTalkScreen({super.key});

  @override
  State<AiTalkScreen> createState() => _AiTalkScreenState();
}

class _AiTalkScreenState extends State<AiTalkScreen> with SingleTickerProviderStateMixin {
  // Language selection
  String _selectedLanguage = 'hinglish';

  // Default neutral voice parameters (gender is acoustically perceived by AI, never queried)
  final String _selectedGender = 'female';
  String _selectedTtsProvider = 'edge';

  bool _isConnecting = false;
  double _walletBalance = 0.0;
  late AnimationController _pulseController;

  final Map<String, dynamic> _globalPersona = {
    'id': 'persona_role_kids_learning',
    'name': 'Puruva AI Kids Companion',
    'subtitle': 'Friend, Teacher, Storyteller & 3D Explorer',
    'description': 'One unified Puruva AI companion for kids — talking, learning ABC/Hindi/Maths, interactive games, stories, and 3D world adventures.',
    'icon': Icons.auto_awesome_rounded,
    'color': const Color(0xff6366f1),
    'rate_per_minute': 2.00,
  };

  final List<Map<String, String>> _languages = [
    {'id': 'hinglish', 'name': 'Hinglish', 'flag': '🗣️'},
    {'id': 'hindi', 'name': 'हिन्दी (Hindi)', 'flag': '🇮🇳'},
    {'id': 'english', 'name': 'English (India)', 'flag': '🇬🇧'},
  ];

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _fetchWalletBalance();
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

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _startAiCall() async {
    setState(() => _isConnecting = true);

    try {
      // 1. Fetch fresh wallet balance from server to avoid false rejections from stale local cache
      double currentBalance = _walletBalance;
      try {
        final wRes = await ApiClient.get('/api/wallet');
        if (wRes != null && wRes['wallet'] != null && wRes['wallet']['balance'] != null) {
          currentBalance = double.tryParse(wRes['wallet']['balance'].toString()) ?? 0.0;
          if (mounted) {
            setState(() => _walletBalance = currentBalance);
          }
          if (ApiClient.user != null) {
            ApiClient.user!['wallet_balance'] = currentBalance;
          }
        }
      } catch (err) {
        debugPrint('[AiTalkScreen] Wallet fetch fallback: $err');
      }

      final ratePerMin = (_globalPersona['rate_per_minute'] as num?)?.toDouble() ?? 2.0;
      final requiredMinBalance = ratePerMin * 2.0;

      if (currentBalance < requiredMinBalance) {
        throw 'LOW_BALANCE';
      }

      final res = await AiCallService.startAiCall(
        personaId: _globalPersona['id'],
        language: _selectedLanguage,
        gender: _selectedGender,
        ttsProvider: _selectedTtsProvider,
      );

      final token = res['token'] as String;
      final liveKitUrl = res['liveKitUrl'] as String;
      final roomName = res['roomName'] as String;
      final persona = res['persona'] ?? _globalPersona;
      final language = res['language'] ?? _selectedLanguage;
      final gender = res['gender'] ?? _selectedGender;
      final callId = res['callId']?.toString();

      if (!mounted) return;
      setState(() => _isConnecting = false);

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => AiCallingScreen(
            token: token,
            liveKitUrl: liveKitUrl,
            roomName: roomName,
            persona: persona,
            language: language,
            gender: gender,
            callId: callId,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isConnecting = false);

      final errStr = e.toString();
      final isBalanceErr = errStr.contains('LOW_BALANCE') ||
          errStr.toLowerCase().contains('insufficient wallet balance') ||
          errStr.toLowerCase().contains('requires at least');

      final ratePerMin = (_globalPersona['rate_per_minute'] as num?)?.toDouble() ?? 2.0;
      final requiredMinBalance = ratePerMin * 2.0;

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xff1e1b38),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Icon(
                isBalanceErr ? Icons.account_balance_wallet_rounded : Icons.error_outline_rounded,
                color: isBalanceErr ? Colors.amberAccent : Colors.redAccent,
              ),
              const SizedBox(width: 8),
              Text(
                isBalanceErr ? 'Recharge Required' : 'Connection Error',
                style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Text(
            isBalanceErr
                ? 'Your wallet balance is ₹${_walletBalance.toStringAsFixed(2)}. A minimum of 2 minutes balance (₹${requiredMinBalance.toStringAsFixed(2)}) is required to talk to the AI companion.\n\nPlease recharge to proceed.'
                : 'Failed to start AI Call.\n\nError: $e',
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          actions: [
            if (isBalanceErr)
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()));
                  _fetchWalletBalance();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff10b981),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Recharge Wallet', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close', style: TextStyle(color: Colors.purpleAccent)),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xff090815),
      appBar: AppBar(
        backgroundColor: const Color(0xff090815),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xff6366f1).withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.auto_awesome_rounded, color: Color(0xff818cf8), size: 18),
            ),
            const SizedBox(width: 8),
            const Text(
              'Pruva AI Companion',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Colors.white),
            ),
          ],
        ),
        actions: [
          Center(
            child: InkWell(
              onTap: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const WalletScreen()));
                _fetchWalletBalance();
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                margin: const EdgeInsets.only(right: 14),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.amber.withOpacity(0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.account_balance_wallet_rounded, size: 15, color: Colors.amberAccent),
                    const SizedBox(width: 5),
                    Text(
                      '₹${_walletBalance.toStringAsFixed(2)}',
                      style: const TextStyle(color: Colors.amberAccent, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Spacer(flex: 1),

              // Animated Glowing AI Centerpiece
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  final scale = 1.0 + (_pulseController.value * 0.06);
                  final glowOpacity = 0.25 + (_pulseController.value * 0.25);
                  return Transform.scale(
                    scale: scale,
                    child: Container(
                      width: 108,
                      height: 108,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const RadialGradient(
                          colors: [Color(0xff818cf8), Color(0xff4f46e5), Color(0xff312e81)],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xff6366f1).withOpacity(glowOpacity),
                            blurRadius: 30,
                            spreadRadius: 8,
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Icon(Icons.mic_rounded, color: Colors.white, size: 44),
                      ),
                    ),
                  );
                },
              ),

              const SizedBox(height: 18),

              // Title & Description
              const Text(
                'Pruva AI Companion',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3.5),
                decoration: BoxDecoration(
                  color: const Color(0xff10b981).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xff10b981).withOpacity(0.3)),
                ),
                child: const Text(
                  '⚡ Voice AI • Matchmaker Bridge • Kids Tutor',
                  style: TextStyle(color: Color(0xff34d399), fontSize: 10.5, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Talk in Hindi, English or Hinglish. Ask to connect with hosts or teach kids moral stories and tables.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.white60, height: 1.35),
              ),

              const Spacer(flex: 1),

              // Language Selection Pills
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xff131127),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.08)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.translate_rounded, color: Color(0xff818cf8), size: 14),
                        SizedBox(width: 6),
                        Text(
                          'Select Language / भाषा',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: _languages.map((lang) {
                        final isSelected = _selectedLanguage == lang['id'];
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedLanguage = lang['id']!),
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: isSelected ? const Color(0xff4f46e5) : Colors.white.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isSelected ? const Color(0xff818cf8) : Colors.transparent,
                                  width: 1.5,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(lang['flag']!, style: const TextStyle(fontSize: 15)),
                                  const SizedBox(height: 2),
                                  Text(
                                    lang['name']!,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                      color: isSelected ? Colors.white : Colors.white70,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // Voice Engine Selector (Edge / Kokoro)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xff131127),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withOpacity(0.08)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.graphic_eq_rounded, color: Color(0xff34d399), size: 16),
                        SizedBox(width: 8),
                        Text(
                          'Neural Voice Engine',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
                        ),
                      ],
                    ),
                    DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedTtsProvider,
                        dropdownColor: const Color(0xff1e1b38),
                        style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
                        items: const [
                          DropdownMenuItem(value: 'edge', child: Text('Edge Cloud (Fast)')),
                          DropdownMenuItem(value: 'kokoro', child: Text('Kokoro (Zero Cost)')),
                          DropdownMenuItem(value: 'sarvam', child: Text('Sarvam (Regional)')),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _selectedTtsProvider = val);
                        },
                      ),
                    ),
                  ],
                ),
              ),

              const Spacer(flex: 2),

              // Big Call Button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isConnecting ? null : _startAiCall,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xff4f46e5),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    elevation: 5,
                    shadowColor: const Color(0xff4f46e5).withOpacity(0.45),
                  ),
                  child: _isConnecting
                      ? const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            ),
                            SizedBox(width: 10),
                            Text('Connecting to AI...', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                          ],
                        )
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.phone_in_talk_rounded, color: Colors.white, size: 20),
                            SizedBox(width: 8),
                            Text(
                              'Start Talking to AI',
                              style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                ),
              ),

              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
