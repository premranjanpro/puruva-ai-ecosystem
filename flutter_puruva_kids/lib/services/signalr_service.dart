import 'dart:async';
import 'package:flutter/material.dart';
import 'package:signalr_netcore/signalr_client.dart';
import '../screens/incoming_call_screen.dart';
import '../screens/kids_admin_live_call_screen.dart';
import '../screens/splash_screen.dart';
import '../utils/navigation.dart';
import 'api_client.dart';
import 'kids_app_control_service.dart';
import 'kids_profile_service.dart';

class SignalRService {
  static final SignalRService _instance = SignalRService._internal();
  factory SignalRService() => _instance;
  SignalRService._internal();

  Future<void> acceptCall(String callId) async {
    try {
      await _connection?.invoke('AcceptCall', args: [callId]);
    } catch (_) {}
  }

  Future<void> rejectCall(String callId) async {
    try {
      await _connection?.invoke('RejectCall', args: [callId]);
    } catch (_) {}
  }

  void Function(Map<String, dynamic> data)? onIncomingAdminCall;

  HubConnection? _connection;
  bool _isConnecting = false;

  Function(String userId, String status)? onPresenceChanged;
  Function(Map<String, dynamic> message)? onDirectMessageReceived;
  Function(String senderId, bool isTyping)? onUserTyping;
  final StreamController<Map<String, dynamic>> _kidsTimelineCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _gameInviteCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _gameInviteAcceptedCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _gameInviteDeclinedCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _gameEventCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _kidsMatchFoundCtrl =
      StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<Map<String, dynamic>> _incomingFriendCallCtrl =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get kidsTimelineStream => _kidsTimelineCtrl.stream;
  Stream<Map<String, dynamic>> get gameInviteReceivedStream => _gameInviteCtrl.stream;
  Stream<Map<String, dynamic>> get gameInviteAcceptedStream => _gameInviteAcceptedCtrl.stream;
  Stream<Map<String, dynamic>> get gameInviteDeclinedStream => _gameInviteDeclinedCtrl.stream;
  Stream<Map<String, dynamic>> get gameEventStream => _gameEventCtrl.stream;
  Stream<Map<String, dynamic>> get kidsMatchFoundStream => _kidsMatchFoundCtrl.stream;
  Stream<Map<String, dynamic>> get incomingFriendCallStream => _incomingFriendCallCtrl.stream;

  Future<void> joinGameRoom(String roomId) async {
    try {
      await _connection?.invoke('JoinGameRoom', args: [roomId]);
    } catch (_) {}
  }

  Future<void> leaveGameRoom(String roomId) async {
    try {
      await _connection?.invoke('LeaveGameRoom', args: [roomId]);
    } catch (_) {}
  }

  Future<void> sendGameInvite({
    required String recipientUserId,
    required String gameId,
    required String gameTitle,
    required String roomId,
    required int seed,
  }) async {
    try {
      await _connection?.invoke('SendGameInvite', args: [recipientUserId, gameId, gameTitle, roomId, seed]);
    } catch (_) {}
  }

  Future<void> respondGameInvite({
    required String callerUserId,
    required String roomId,
    required String gameId,
    required int seed,
    required bool accepted,
  }) async {
    try {
      await _connection?.invoke('RespondGameInvite', args: [callerUserId, roomId, gameId, seed, accepted]);
    } catch (_) {}
  }

  Future<void> sendGameEvent({
    required String roomId,
    required String eventType,
    required Map<String, dynamic> payload,
  }) async {
    try {
      await _connection?.invoke('SendGameEvent', args: [roomId, eventType, payload]);
    } catch (_) {}
  }
  bool get isConnected => _connection?.state == HubConnectionState.Connected;

  HubConnection? get connection => _connection;

  Future<void> init() async {
    if (ApiClient.token == null) return;
    if (_connection != null && _connection!.state == HubConnectionState.Connected) return;
    if (_isConnecting) return;

    _isConnecting = true;
    final serverUrl = '${ApiClient.baseUrl}/hubs/calls';

    try {
      _connection = HubConnectionBuilder()
          .withUrl(
            serverUrl,
            options: HttpConnectionOptions(
              accessTokenFactory: () async => ApiClient.token ?? '',
            ),
          )
          .withAutomaticReconnect()
          .build();

      _connection!.onclose(({error}) {
        print('[SignalR] Connection closed: $error');
      });

      // Register Incoming Call Listener
      _connection!.on('incomingCall', (arguments) {
        if (arguments == null || arguments.isEmpty) return;
        final data = arguments.first as Map<String, dynamic>;
        final callId = data['callId']?.toString() ?? '';
        final callerUsername = data['callerUsername']?.toString() ?? 'Caller';

        print('[SignalR] Incoming call received: $callId from $callerUsername');

        if (onIncomingAdminCall != null) {
          onIncomingAdminCall!(data);
          return;
        }

        // Navigate to Incoming Call Screen Overlay
        final context = navigatorKey.currentContext;
        if (context != null) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => IncomingCallScreen(
                callId: callId,
                callerUsername: callerUsername,
              ),
            ),
          );
        }
      });

      _connection!.on('presenceChanged', (arguments) {
        if (arguments == null || arguments.isEmpty) return;
        final data = arguments.first as Map<String, dynamic>;
        final userId = data['userId']?.toString() ?? '';
        final status = data['status']?.toString() ?? 'offline';
        print('[SignalR] Presence changed callback trigger: $userId is $status');
        if (onPresenceChanged != null) {
          onPresenceChanged!(userId, status);
        }
      });

      _connection!.on('receiveDirectMessage', (arguments) {
        if (arguments == null || arguments.isEmpty) return;
        final data = arguments.first as Map<String, dynamic>;
        print('[SignalR] Direct message received: ${data['text']} from ${data['senderId']}');
        if (onDirectMessageReceived != null) {
          onDirectMessageReceived!(data);
        }
      });

      _connection!.on('userTyping', (arguments) {
        if (arguments == null || arguments.isEmpty) return;
        final data = arguments.first as Map<String, dynamic>;
        final senderId = data['senderId']?.toString() ?? '';
        final isTyping = data['isTyping'] == true;
        if (onUserTyping != null) {
          onUserTyping!(senderId, isTyping);
        }
      });

      _connection!.on('KidsAppControlUpdated', (arguments) {
        if (arguments == null || arguments.isEmpty) return;
        final data = Map<String, dynamic>.from(arguments.first as Map);
        KidsAppControlService.instance.applyConfig(data);
      });

      _connection!.on('KidsTimelineMessage', (arguments) {
        if (arguments == null || arguments.isEmpty) return;
        if (arguments.first is Map) {
          _kidsTimelineCtrl.add(Map<String, dynamic>.from(arguments.first as Map));
        }
      });

      _connection!.on('gameInviteReceived', (arguments) {
        if (arguments == null || arguments.isEmpty || arguments.first is! Map) return;
        _gameInviteCtrl.add(Map<String, dynamic>.from(arguments.first as Map));
      });

      _connection!.on('gameInviteAccepted', (arguments) {
        if (arguments == null || arguments.isEmpty || arguments.first is! Map) return;
        _gameInviteAcceptedCtrl.add(Map<String, dynamic>.from(arguments.first as Map));
      });

      _connection!.on('gameInviteDeclined', (arguments) {
        if (arguments == null || arguments.isEmpty || arguments.first is! Map) return;
        _gameInviteDeclinedCtrl.add(Map<String, dynamic>.from(arguments.first as Map));
      });

      _connection!.on('gameEvent', (arguments) {
        if (arguments == null || arguments.isEmpty || arguments.first is! Map) return;
        _gameEventCtrl.add(Map<String, dynamic>.from(arguments.first as Map));
      });

      _connection!.on('KidsMatchFound', (arguments) {
        if (arguments == null || arguments.isEmpty || arguments.first is! Map) return;
        _kidsMatchFoundCtrl.add(Map<String, dynamic>.from(arguments.first as Map));
      });

      _connection!.on('IncomingFriendCall', (arguments) {
        if (arguments == null || arguments.isEmpty || arguments.first is! Map) return;
        _incomingFriendCallCtrl.add(Map<String, dynamic>.from(arguments.first as Map));
      });

      _connection!.on('AccountStatusChanged', (arguments) async {
        if (arguments == null || arguments.isEmpty) return;
        final data = Map<String, dynamic>.from(arguments.first as Map);
        final isActive = data['isActive'] != false && (data['status']?.toString().toLowerCase() ?? 'active') == 'active';
        if (!isActive) {
          await _handleAccountDeactivated();
        }
      });

      _connection!.on('ProfileUpdatedByAdmin', (arguments) async {
        if (arguments == null || arguments.isEmpty) return;
        final data = Map<String, dynamic>.from(arguments.first as Map);
        final p = KidsProfileService.instance;
        await p.load();
        await p.save(
          name: (data['name'] ?? p.name).toString(),
          age: (data['age'] is num) ? (data['age'] as num).toInt() : (p.age ?? 6),
          city: (data['city'] ?? p.city).toString(),
          gender: (data['gender'] ?? p.gender).toString(),
          language: (data['language'] ?? p.language).toString(),
        );
      });

      _connection!.on('AdminDirectCall', (arguments) {
        if (arguments == null || arguments.isEmpty) return;
        final data = Map<String, dynamic>.from(arguments.first as Map);
        final nav = navigatorKey.currentState;
        if (nav == null) return;
        var lkUrl = (data['livekit_url'] ?? '').toString();
        try {
          final parsed = Uri.parse(lkUrl);
          final apiHost = Uri.parse(ApiClient.baseUrl).host;
          if ((parsed.host == 'localhost' || parsed.host == '127.0.0.1' || parsed.host == 'livekit') && apiHost.isNotEmpty) {
            lkUrl = parsed.replace(host: apiHost).toString();
          }
        } catch (_) {}
        nav.push(
          MaterialPageRoute(
            builder: (_) => KidsAdminLiveCallScreen(
              roomName: (data['room_name'] ?? '').toString(),
              liveKitUrl: lkUrl,
              token: (data['token'] ?? '').toString(),
              callMode: (data['call_mode'] ?? 'video').toString(),
              callerName: (data['caller_name'] ?? 'Puruva Admin').toString(),
              isRingingFirst: false,
            ),
          ),
        );
      });

      _connection!.onreconnected(({connectionId}) async {
        print('[SignalR] Reconnected to CallHub.');
        await setHostOnline();
      });

      await _connection!.start();
      print('[SignalR] Connected successfully to CallHub.');

      // Mark EVERY signed-in kid/host online in user_presence & join user:{id} SignalR group
      if (ApiClient.user != null && ApiClient.user!['id'] != null) {
        await setHostOnline();
        await sendHttpHeartbeat();
      }
    } catch (e) {
      print('[SignalR] Connection failed: $e');
      // Still mark HTTP presence online even if WebSocket SignalR temporarily failed
      await sendHttpHeartbeat();
    } finally {
      _isConnecting = false;
    }
  }

  Future<void> _handleAccountDeactivated() async {
    await disconnect();
    await ApiClient.clearSession();
    final nav = navigatorKey.currentState;
    if (nav != null) {
      nav.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const SplashScreen()),
        (route) => false,
      );
    }
    final ctx = navigatorKey.currentContext;
    if (ctx != null) {
      ScaffoldMessenger.of(ctx).showSnackBar(
        const SnackBar(
          content: Text('Your account has been deactivated by Admin.'),
          backgroundColor: Color(0xffef4444),
          duration: Duration(seconds: 4),
        ),
      );
    }
  }

  Future<void> sendHttpHeartbeat() async {
    final userId = ApiClient.user?['id']?.toString();
    if (userId == null || userId.isEmpty) return;
    try {
      final p = KidsProfileService.instance;
      if (!p.isLoaded) await p.load();
      final res = await ApiClient.post('/api/kids/presence/heartbeat', {
        'userId': userId,
        'status': 'online',
        ...p.toPayload(),
      });
      if (res['deactivated'] == true || res['status'] == 'deactivated') {
        await _handleAccountDeactivated();
      }
    } catch (_) {}
  }

  Future<bool> sendDirectMessage(String recipientUserId, String text, {String messageType = 'text'}) async {
    if (_connection == null || _connection!.state != HubConnectionState.Connected) return false;
    try {
      await _connection!.invoke('SendDirectMessage', args: [recipientUserId, text, messageType]);
      return true;
    } catch (e) {
      print('[SignalR] Error sending direct message: $e');
      return false;
    }
  }

  Future<void> sendTyping(String recipientUserId, bool isTyping) async {
    if (_connection == null || _connection!.state != HubConnectionState.Connected) return;
    try {
      await _connection!.invoke('SendTypingIndicator', args: [recipientUserId, isTyping]);
    } catch (e) {
      print('[SignalR] Error sending typing indicator: $e');
    }
  }

  Future<void> setHostOnline() async {
    if (_connection == null || _connection!.state != HubConnectionState.Connected) return;
    final userId = ApiClient.user?['id']?.toString();
    if (userId == null) return;

    try {
      await _connection!.invoke('HostOnline', args: [userId]);
      print('[SignalR] Invoked HostOnline for user: $userId');
    } catch (e) {
      print('[SignalR] Error invoking HostOnline: $e');
    }
  }

  Future<void> disconnect() async {
    if (_connection != null) {
      await _connection!.stop();
      _connection = null;
      print('[SignalR] Stopped and cleared connection.');
    }
  }
}
