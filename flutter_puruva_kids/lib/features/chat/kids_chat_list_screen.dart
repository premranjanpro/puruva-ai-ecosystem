import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../services/api_client.dart';
import '../../screens/kids_social_lobby_screen.dart';
import 'kids_chat_room_screen.dart';

class KidsChatListScreen extends StatefulWidget {
  final String apiBaseUrl;
  final String userId;

  const KidsChatListScreen({
    super.key,
    required this.apiBaseUrl,
    required this.userId,
  });

  @override
  State<KidsChatListScreen> createState() => _KidsChatListScreenState();
}

class _KidsChatListScreenState extends State<KidsChatListScreen> {
  Map<String, dynamic>? _mysteryBox;
  List<Map<String, dynamic>> _acceptedFriends = [];
  List<Map<String, dynamic>> _pendingRequests = [];
  bool _claiming = false;

  String get _myFriendCode {
    final phone = ApiClient.user?['phone']?.toString() ?? '';
    if (phone.length >= 4) {
      return 'PK-${phone.substring(phone.length - 4)}';
    }
    final clean = widget.userId.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    final tail = clean.length >= 4 ? clean.substring(0, 4).toUpperCase() : 'KIDS';
    return 'PK-$tail';
  }

  @override
  void initState() {
    super.initState();
    _loadMysteryBox();
    _loadFriends();
  }

  Future<void> _loadFriends() async {
    try {
      final res = await http.get(
        Uri.parse('${widget.apiBaseUrl}/api/kids/friends?userId=${Uri.encodeComponent(_myFriendCode)}'),
        headers: ApiClient.headers,
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        if (!mounted) return;
        setState(() {
          _acceptedFriends = ((data['accepted'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
          _pendingRequests = ((data['pending'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _respondFriendRequest(int requestId, bool accept) async {
    try {
      await http.post(
        Uri.parse('${widget.apiBaseUrl}/api/kids/friends/respond'),
        headers: ApiClient.headers,
        body: jsonEncode({'requestId': requestId, 'accept': accept}),
      );
      await _loadFriends();
    } catch (_) {}
  }

  Future<void> _loadMysteryBox() async {
    try {
      final res = await http.get(
        Uri.parse('${widget.apiBaseUrl}/api/kids/mystery-boxes/next?userId=${Uri.encodeComponent(widget.userId)}'),
        headers: ApiClient.headers,
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (mounted && data['available'] == true) {
          setState(() => _mysteryBox = Map<String, dynamic>.from(data['box']));
        }
      }
    } catch (_) {}
  }

  Future<void> _claimMysteryBox() async {
    if (_mysteryBox == null || _claiming) return;
    setState(() => _claiming = true);
    try {
      final box = _mysteryBox!;
      await http.post(
        Uri.parse('${widget.apiBaseUrl}/api/kids/mystery-boxes/claim'),
        headers: ApiClient.headers,
        body: jsonEncode({'userId': widget.userId, 'mysteryBoxId': box['id']}),
      );
      if (mounted) {
        await showDialog(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: const Color(0xFF1E1B4B),
            title: Text('🎆 ${box['badgeEmoji'] ?? '🎁'} ${box['title']}', style: const TextStyle(color: Colors.amber)),
            content: Text('${box['surpriseMessage']}\n\n+${box['rewardStars']} ⭐ Added!', style: const TextStyle(color: Colors.white)),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Awesome!'))],
          ),
        );
        setState(() => _mysteryBox = null);
        _loadMysteryBox();
      }
    } finally {
      if (mounted) setState(() => _claiming = false);
    }
  }

  Future<void> _shareFriendCode() async {
    final msg = 'Hey! Add me on Puruva Kids using my Friend Code: $_myFriendCode 🎉';
    await Clipboard.setData(ClipboardData(text: msg));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('📲 Copied for WhatsApp: $_myFriendCode — Paste & send to your friend!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E1B4B),
        title: const Text('💬 Puruva Kids Chat'),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_2),
            tooltip: 'My QR Code',
            onPressed: () => showDialog(
              context: context,
              builder: (_) => AlertDialog(
                backgroundColor: const Color(0xFF1E1B4B),
                title: const Text('📱 My Friend QR & Code', style: TextStyle(color: Colors.white)),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.qr_code_2, size: 140, color: Colors.amber),
                    const SizedBox(height: 8),
                    Text('Code: $_myFriendCode', style: const TextStyle(color: Colors.amber, fontSize: 18, fontWeight: FontWeight.bold)),
                  ],
                ),
                actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.person_add),
            tooltip: 'Add Friend by Code',
            onPressed: () {
              final ctrl = TextEditingController();
              showDialog(
                context: context,
                builder: (_) => AlertDialog(
                  backgroundColor: const Color(0xFF1E1B4B),
                  title: const Text('➕ Add Friend by Code', style: TextStyle(color: Colors.white)),
                  content: TextField(
                    controller: ctrl,
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(hintText: 'Enter Friend Code (e.g. PK-1234)', hintStyle: TextStyle(color: Colors.white54)),
                  ),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                    ElevatedButton(
                      onPressed: () async {
                        final code = ctrl.text.trim().toUpperCase();
                        if (code.isNotEmpty) {
                          try {
                            await http.post(
                              Uri.parse('${widget.apiBaseUrl}/api/kids/friends/request'),
                              headers: ApiClient.headers,
                              body: jsonEncode({'fromUserId': _myFriendCode, 'friendCode': code}),
                            );
                            await _loadFriends();
                          } catch (_) {}
                        }
                        if (context.mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('✅ Friend Request sent to $code!')));
                        }
                      },
                      child: const Text('Send Request'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await _loadMysteryBox();
          await _loadFriends();
        },
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1E293B),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.indigoAccent.withOpacity(0.4)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('🔥 My Friend Code', style: TextStyle(color: Colors.white70, fontSize: 12)),
                      const SizedBox(height: 2),
                      Text(_myFriendCode, style: const TextStyle(color: Colors.amber, fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                    ],
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
                    icon: const Icon(Icons.share, size: 16, color: Colors.white),
                    label: const Text('WhatsApp Share', style: TextStyle(color: Colors.white, fontSize: 12)),
                    onPressed: _shareFriendCode,
                  ),
                ],
              ),
            ),
            if (_mysteryBox != null)
              GestureDetector(
                onTap: _claimMysteryBox,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFD97706)]),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(child: Text('${_mysteryBox!['badgeEmoji'] ?? '🎁'} ${_mysteryBox!['title']} — Tap to Open!', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold))),
                      Text('+${_mysteryBox!['rewardStars']} ⭐', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
              ),
            ListTile(
              tileColor: const Color(0xFF312E81),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              leading: const CircleAvatar(backgroundColor: Color(0xFF4F46E5), child: Text('🤖')),
              title: const Text('Puruva AI (Pinned)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              subtitle: const Text('Tap to start greeting, puzzles & chat history!', style: TextStyle(color: Colors.white70)),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => KidsChatRoomScreen(apiBaseUrl: widget.apiBaseUrl, userId: widget.userId, title: '🤖 Puruva AI', isPuruvaAi: true),
                ),
              ),
            ),
            if (_pendingRequests.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.only(top: 14, bottom: 6, left: 4),
                child: Text('📩 Pending Friend Requests', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 13)),
              ),
              ..._pendingRequests.map((req) => Card(
                    color: const Color(0xFF1E293B),
                    child: ListTile(
                      leading: const CircleAvatar(backgroundColor: Colors.amber, child: Text('👋')),
                      title: Text(req['fromUserId']?.toString() ?? 'Friend', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(icon: const Icon(Icons.check_circle, color: Colors.greenAccent), onPressed: () => _respondFriendRequest(req['id'] as int, true)),
                          IconButton(icon: const Icon(Icons.cancel, color: Colors.redAccent), onPressed: () => _respondFriendRequest(req['id'] as int, false)),
                        ],
                      ),
                    ),
                  )),
            ],
            const Padding(
              padding: EdgeInsets.only(top: 14, bottom: 6, left: 4),
              child: Text('👥 My Friends', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 13)),
            ),
            if (_acceptedFriends.isEmpty)
              ListTile(
                tileColor: const Color(0xFF1E293B),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                leading: const CircleAvatar(backgroundColor: Color(0xFF0284C7), child: Icon(Icons.group_add, color: Colors.white)),
                title: const Text('No friends yet — Tap + above to add by Code!', style: TextStyle(color: Colors.white, fontSize: 13.5)),
                subtitle: const Text('Or open Friends & Buddy Call Lobby', style: TextStyle(color: Colors.white60, fontSize: 12)),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KidsSocialLobbyScreen())),
              )
            else
              ..._acceptedFriends.map((f) {
                final friendName = (f['fromUserId']?.toString() == _myFriendCode)
                    ? (f['toCode']?.toString() ?? 'Friend')
                    : (f['fromUserId']?.toString() ?? 'Friend');
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    tileColor: const Color(0xFF1E293B),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    leading: const CircleAvatar(backgroundColor: Color(0xFF0284C7), child: Text('👦')),
                    title: Text(friendName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    subtitle: const Text('Tap to Chat or Audio/Video Call', style: TextStyle(color: Colors.white60)),
                    trailing: IconButton(
                      icon: const Icon(Icons.call, color: Colors.greenAccent),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KidsSocialLobbyScreen())),
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => KidsChatRoomScreen(apiBaseUrl: widget.apiBaseUrl, userId: widget.userId, title: friendName, isPuruvaAi: false),
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
