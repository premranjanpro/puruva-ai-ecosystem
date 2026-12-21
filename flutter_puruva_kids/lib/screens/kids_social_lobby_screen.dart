import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../games/memory_match/memory_match_game.dart';
import '../services/kids_social_service.dart';
import '../services/signalr_service.dart';
import 'kids_buddy_call_screen.dart';

/// Safe Kids Social Lobby:
/// Tab 1: Random Safe Match (Age-Band Filtered Audio/Video + Online Game)
/// Tab 2: Approved Friends (Add Friend & 1-Tap Audio/Video Call)
class KidsSocialLobbyScreen extends StatefulWidget {
  final int initialTab;
  const KidsSocialLobbyScreen({super.key, this.initialTab = 0});

  @override
  State<KidsSocialLobbyScreen> createState() => _KidsSocialLobbyScreenState();
}

class _KidsSocialLobbyScreenState extends State<KidsSocialLobbyScreen>
    with SingleTickerProviderStateMixin {
  final _service = KidsSocialService.instance;
  final _friendIdCtrl = TextEditingController();
  final _friendNameCtrl = TextEditingController();

  late TabController _tabCtrl;
  String _ageBand = '6-8';
  String _callMode = 'audio_video';
  String _gameId = 'memory_match';
  bool _isSearching = false;
  String _statusMsg = '';
  List<KidsFriend> _friends = [];
  StreamSubscription<Map<String, dynamic>>? _inviteSub;
  StreamSubscription<Map<String, dynamic>>? _acceptSub;
  StreamSubscription<Map<String, dynamic>>? _matchSub;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this, initialIndex: widget.initialTab.clamp(0, 1));
    _loadFriends();
    final sr = SignalRService();
    _inviteSub = sr.gameInviteReceivedStream.listen(_onGameInviteReceived);
    _acceptSub = sr.gameInviteAcceptedStream.listen(_onGameInviteAccepted);
    _matchSub = sr.kidsMatchFoundStream.listen((data) {
      if (!mounted) return;
      final session = KidsMatchResult.fromJson(data);
      Navigator.push(context, MaterialPageRoute(builder: (_) => KidsBuddyCallScreen(session: session)));
    });
  }

  @override
  void dispose() {
    _inviteSub?.cancel();
    _acceptSub?.cancel();
    _matchSub?.cancel();
    _tabCtrl.dispose();
    _friendIdCtrl.dispose();
    _friendNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendGameInvite(KidsFriend f) async {
    final seed = Random().nextInt(999999);
    final roomId = 'game_${DateTime.now().millisecondsSinceEpoch}_$seed';
    await SignalRService().joinGameRoom(roomId);
    await SignalRService().sendGameInvite(
      recipientUserId: f.friendUserId,
      gameId: 'memory_match',
      gameTitle: 'Memory Match',
      roomId: roomId,
      seed: seed,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('🎮 Invite sent to ${f.friendName}! Waiting to accept...')),
      );
    }
  }

  void _onGameInviteReceived(Map<String, dynamic> data) {
    if (!mounted) return;
    final callerId = (data['callerUserId'] ?? '').toString();
    final roomId = (data['roomId'] ?? '').toString();
    final gameId = (data['gameId'] ?? 'memory_match').toString();
    final gameTitle = (data['gameTitle'] ?? 'Memory Match').toString();
    final seed = (data['seed'] is num) ? (data['seed'] as num).toInt() : 42;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('🎮 Game Invite!', style: TextStyle(color: Colors.white)),
        content: Text('Aapka friend $gameTitle khelna chahta hai!', style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              SignalRService().respondGameInvite(callerUserId: callerId, roomId: roomId, gameId: gameId, seed: seed, accepted: false);
            },
            child: const Text('Later', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
            onPressed: () async {
              Navigator.pop(ctx);
              await SignalRService().respondGameInvite(callerUserId: callerId, roomId: roomId, gameId: gameId, seed: seed, accepted: true);
              if (!mounted) return;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MemoryMatchScreen(roomId: roomId, opponentName: 'Buddy', seed: seed),
                ),
              );
            },
            child: const Text('Play Now!'),
          ),
        ],
      ),
    );
  }

  void _onGameInviteAccepted(Map<String, dynamic> data) {
    if (!mounted) return;
    final roomId = (data['roomId'] ?? '').toString();
    final seed = (data['seed'] is num) ? (data['seed'] as num).toInt() : 42;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MemoryMatchScreen(roomId: roomId, opponentName: 'Buddy', seed: seed),
      ),
    );
  }

  Future<void> _loadFriends() async {
    final list = await _service.getFriends();
    if (mounted) setState(() => _friends = list);
  }

  Future<void> _findRandomBuddy() async {
    setState(() {
      _isSearching = true;
      _statusMsg = 'Finding a safe buddy in age group $_ageBand...';
    });
    try {
      final res = await _service.joinMatchmaking(
        ageBand: _ageBand,
        gameId: _gameId,
        callMode: _callMode,
      );
      if (!mounted) return;
      if (res.matched && res.token.isNotEmpty) {
        setState(() => _isSearching = false);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => KidsBuddyCallScreen(session: res)),
        );
      } else {
        setState(() {
          _statusMsg = 'Finding buddy in $_ageBand... AI Bot joins in 8s if no buddy is online!';
        });
        Future.delayed(const Duration(seconds: 8), () {
          if (!mounted || !_isSearching) return;
          setState(() => _isSearching = false);
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MemoryMatchScreen(
                roomId: 'bot_${DateTime.now().millisecondsSinceEpoch}',
                opponentName: 'Puruva Bot',
                seed: DateTime.now().millisecond,
              ),
            ),
          );
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSearching = false;
          _statusMsg = 'Could not join matchmaking: $e';
        });
      }
    }
  }

  Future<void> _addFriend() async {
    final ok = await _service.addFriend(
      friendUserId: _friendIdCtrl.text,
      friendName: _friendNameCtrl.text,
    );
    if (ok) {
      _friendIdCtrl.clear();
      _friendNameCtrl.clear();
      await _loadFriends();
    }
  }

  Future<void> _callFriend(KidsFriend friend) async {
    final session = await _service.startFriendCall(
      friendUserId: friend.friendUserId,
      friendName: friend.friendName,
      callMode: _callMode,
      gameId: _gameId,
    );
    if (!mounted || session.token.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => KidsBuddyCallScreen(session: session)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xff0b091a),
      appBar: AppBar(
        backgroundColor: const Color(0xff14102e),
        title: const Text('Safe Kids Play & Call'),
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: const [
            Tab(icon: Icon(Icons.shuffle_rounded), text: 'Safe Match'),
            Tab(icon: Icon(Icons.group_rounded), text: 'My Friends'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          ListView(
            padding: const EdgeInsets.all(18),
            children: [
              const Text('Age Group', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: ['5-7', '8-10', '11-12'].map((band) {
                  return ChoiceChip(
                    label: Text('$band yrs'),
                    selected: _ageBand == band,
                    onSelected: (_) => setState(() => _ageBand = band),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              const Text('Call Mode', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Audio + Video'),
                    selected: _callMode == 'audio_video',
                    onSelected: (_) => setState(() => _callMode = 'audio_video'),
                  ),
                  ChoiceChip(
                    label: const Text('Audio Only'),
                    selected: _callMode == 'audio',
                    onSelected: (_) => setState(() => _callMode = 'audio'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text('Online Game', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: const [
                  ('memory_match', 'Memory Match'),
                  ('trivia_rush', 'Trivia Rush'),
                  ('speak_shine', 'Speak & Shine'),
                  ('math_balloon', 'Math Balloon'),
                  ('animal_sound', 'Animal Sound'),
                  ('word_builder', 'Word Builder'),
                ].map((pair) {
                  return ChoiceChip(
                    label: Text(pair.$2),
                    selected: _gameId == pair.$1,
                    onSelected: (_) => setState(() => _gameId = pair.$1),
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _isSearching ? null : _findRandomBuddy,
                icon: const Icon(Icons.videocam_rounded),
                label: Text(_isSearching ? 'Searching...' : 'Find Safe Buddy & Play'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff10b981),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              if (_statusMsg.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(_statusMsg, style: const TextStyle(color: Color(0xfffbbf24), fontSize: 13)),
              ],
            ],
          ),
          ListView(
            padding: const EdgeInsets.all(18),
            children: [
              TextField(
                controller: _friendIdCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Friend User ID / Code',
                  labelStyle: TextStyle(color: Colors.white60),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _friendNameCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Friend Name',
                  labelStyle: TextStyle(color: Colors.white60),
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _addFriend,
                icon: const Icon(Icons.person_add_rounded),
                label: const Text('Add Friend'),
              ),
              const Divider(height: 28, color: Colors.white12),
              if (_friends.isEmpty)
                const Text('No friends added yet.', style: TextStyle(color: Colors.white54)),
              ..._friends.map((f) => ListTile(
                    leading: const CircleAvatar(child: Text('🧸')),
                    title: Text(f.friendName, style: const TextStyle(color: Colors.white)),
                    subtitle: Text(f.friendUserId, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Play 2-Player Game',
                          icon: const Icon(Icons.sports_esports_rounded, color: Color(0xfffbbf24)),
                          onPressed: () => _sendGameInvite(f),
                        ),
                        IconButton(
                          tooltip: 'Video Call',
                          icon: const Icon(Icons.videocam_rounded, color: Color(0xff34d399)),
                          onPressed: () => _callFriend(f),
                        ),
                      ],
                    ),
                  )),
            ],
          ),
        ],
      ),
    );
  }
}
