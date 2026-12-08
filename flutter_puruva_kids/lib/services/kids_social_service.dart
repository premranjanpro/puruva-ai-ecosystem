import 'api_client.dart';

class KidsMatchResult {
  final bool matched;
  final String roomName;
  final String liveKitUrl;
  final String token;
  final String peerName;
  final String gameId;
  final String callMode;

  const KidsMatchResult({
    required this.matched,
    this.roomName = '',
    this.liveKitUrl = '',
    this.token = '',
    this.peerName = 'Buddy',
    this.gameId = 'memory_match',
    this.callMode = 'audio_video',
  });

  factory KidsMatchResult.fromJson(Map<String, dynamic> json) {
    return KidsMatchResult(
      matched: json['matched'] == true,
      roomName: json['room_name']?.toString() ?? '',
      liveKitUrl: json['livekit_url']?.toString() ?? '',
      token: json['token']?.toString() ?? '',
      peerName: json['peer_name']?.toString() ?? 'Buddy',
      gameId: json['game_id']?.toString() ?? 'memory_match',
      callMode: json['call_mode']?.toString() ?? 'audio_video',
    );
  }
}

class KidsFriend {
  final String friendUserId;
  final String friendName;
  final bool parentApproved;

  const KidsFriend({
    required this.friendUserId,
    required this.friendName,
    required this.parentApproved,
  });

  factory KidsFriend.fromJson(Map<String, dynamic> json) {
    return KidsFriend(
      friendUserId: json['friend_user_id']?.toString() ?? '',
      friendName: json['friend_name']?.toString() ?? 'Buddy',
      parentApproved: json['parent_approved'] != false,
    );
  }
}

/// Decoupled service for Kids Safe Matchmaking, Friend Audio/Video Calls, and Progress Rewards.
class KidsSocialService {
  KidsSocialService._();
  static final KidsSocialService instance = KidsSocialService._();

  String get _currentUserId => ApiClient.user?['id']?.toString() ?? '';
  String get _currentUserName => ApiClient.user?['name']?.toString() ?? 'Champion';

  Future<KidsMatchResult> joinMatchmaking({
    required String ageBand,
    required String gameId,
    required String callMode,
  }) async {
    final res = await ApiClient.post('/api/kids/matchmaking/join', {
      'userId': _currentUserId,
      'childName': _currentUserName,
      'ageBand': ageBand,
      'gameId': gameId,
      'callMode': callMode,
    });
    return KidsMatchResult.fromJson(res);
  }

  Future<List<KidsFriend>> getFriends() async {
    if (_currentUserId.isEmpty) return [];
    final res = await ApiClient.get('/api/kids/friends/$_currentUserId');
    final raw = res['friends'];
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((e) => KidsFriend.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<bool> addFriend({required String friendUserId, String friendName = 'Buddy'}) async {
    if (_currentUserId.isEmpty || friendUserId.trim().isEmpty) return false;
    final res = await ApiClient.post('/api/kids/friends/add', {
      'userId': _currentUserId,
      'friendUserId': friendUserId.trim(),
      'friendName': friendName.trim().isEmpty ? 'Buddy' : friendName.trim(),
    });
    return res['success'] == true;
  }

  Future<KidsMatchResult> startFriendCall({
    required String friendUserId,
    required String friendName,
    String callMode = 'audio_video',
    String gameId = 'memory_match',
  }) async {
    final res = await ApiClient.post('/api/kids/friends/call', {
      'userId': _currentUserId,
      'friendUserId': friendUserId,
      'callMode': callMode,
      'gameId': gameId,
    });
    return KidsMatchResult(
      matched: res['success'] == true,
      roomName: res['room_name']?.toString() ?? '',
      liveKitUrl: res['livekit_url']?.toString() ?? '',
      token: res['token']?.toString() ?? '',
      peerName: friendName,
      gameId: res['game_id']?.toString() ?? gameId,
      callMode: res['call_mode']?.toString() ?? callMode,
    );
  }

  Future<bool> recordStarsReward({
    required int starsDelta,
    String world = 'dashboard',
    String nextRecommendation = '',
    String? idempotencyKey,
  }) async {
    if (_currentUserId.isEmpty || starsDelta <= 0) return false;
    try {
      final res = await ApiClient.post('/api/kids/progress/upsert', {
        'userId': _currentUserId,
        'childName': _currentUserName,
        'starsDelta': starsDelta,
        'favoriteWorld': world,
        'nextRecommendation': nextRecommendation,
        if (idempotencyKey != null && idempotencyKey.isNotEmpty)
          'idempotencyKey': idempotencyKey,
      });
      return res['success'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>?> fetchAdaptiveRecommendation() async {
    if (_currentUserId.isEmpty) return null;
    try {
      final res = await ApiClient.get('/api/kids/recommend/$_currentUserId');
      if (res['success'] == true) {
        return Map<String, dynamic>.from(res);
      }
    } catch (_) {}
    return null;
  }
}
