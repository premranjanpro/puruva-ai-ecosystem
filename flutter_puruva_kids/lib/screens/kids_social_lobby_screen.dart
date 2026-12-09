import 'package:flutter/material.dart';
import '../services/kids_social_service.dart';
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

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this, initialIndex: widget.initialTab.clamp(0, 1));
    _loadFriends();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _friendIdCtrl.dispose();
    _friendNameCtrl.dispose();
    super.dispose();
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
          _isSearching = false;
          _statusMsg = 'You are in the safe queue! Ask a friend to join $_ageBand or try again in a moment.';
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
                    trailing: IconButton(
                      icon: const Icon(Icons.videocam_rounded, color: Color(0xff34d399)),
                      onPressed: () => _callFriend(f),
                    ),
                  )),
            ],
          ),
        ],
      ),
    );
  }
}
