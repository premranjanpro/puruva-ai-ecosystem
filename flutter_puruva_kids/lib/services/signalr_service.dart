import 'package:flutter/material.dart';
import 'package:signalr_netcore/signalr_client.dart';
import '../screens/incoming_call_screen.dart';
import '../screens/kids_admin_live_call_screen.dart';
import '../utils/navigation.dart';
import 'api_client.dart';
import 'kids_app_control_service.dart';

class SignalRService {
  static final SignalRService _instance = SignalRService._internal();
  factory SignalRService() => _instance;
  SignalRService._internal();

  HubConnection? _connection;
  bool _isConnecting = false;

  Function(String userId, String status)? onPresenceChanged;
  Function(Map<String, dynamic> message)? onDirectMessageReceived;
  Function(String senderId, bool isTyping)? onUserTyping;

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

      _connection!.on('AdminDirectCall', (arguments) {
        if (arguments == null || arguments.isEmpty) return;
        final data = Map<String, dynamic>.from(arguments.first as Map);
        final nav = navigatorKey.currentState;
        if (nav == null) return;
        nav.push(
          MaterialPageRoute(
            builder: (_) => KidsAdminLiveCallScreen(
              roomName: (data['room_name'] ?? '').toString(),
              liveKitUrl: (data['livekit_url'] ?? '').toString(),
              token: (data['token'] ?? '').toString(),
              callMode: (data['call_mode'] ?? 'video').toString(),
              callerName: (data['caller_name'] ?? 'Puruva Admin').toString(),
              isRingingFirst: false,
            ),
          ),
        );
      });

      await _connection!.start();
      print('[SignalR] Connected successfully to CallHub.');

      // If user is a host, immediately notify online status
      if (ApiClient.user != null && (ApiClient.user!['is_host'] == true || ApiClient.user!['isHost'] == true || ApiClient.user!['role'] == 'host')) {
        await setHostOnline();
      }
    } catch (e) {
      print('[SignalR] Connection failed: $e');
    } finally {
      _isConnecting = false;
    }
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
