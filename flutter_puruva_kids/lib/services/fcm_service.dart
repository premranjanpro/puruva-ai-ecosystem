import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../screens/kids_admin_live_call_screen.dart';
import '../utils/navigation.dart';
import 'api_client.dart';

class FCMService {
  static final FCMService _instance = FCMService._internal();
  factory FCMService() => _instance;
  FCMService._internal();

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) {
      if (ApiClient.token != null) {
        try {
          final token = await FirebaseMessaging.instance.getToken();
          if (token != null) {
            await registerDevice(token);
          }
          await _subscribeToGenderTopics();
        } catch (e) {
          print('[FCM] Error updating token/subscriptions: $e');
        }
      }
      return;
    }
    _initialized = true;

    try {
      final messaging = FirebaseMessaging.instance;

      // Request notification permissions
      final settings = await messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      print('[FCM] User granted permission: ${settings.authorizationStatus}');

      // Get FCM token
      String? token = await messaging.getToken();
      print('[FCM] Token: $token');

      if (token != null) {
        await registerDevice(token);
      }

      // Handle token refresh
      messaging.onTokenRefresh.listen((newToken) async {
        print('[FCM] Token Refreshed: $newToken');
        await registerDevice(newToken);
      });

      await _subscribeToGenderTopics();

      FirebaseMessaging.onMessage.listen(_handleIncomingAdminCallMessage);
      FirebaseMessaging.onMessageOpenedApp.listen(_handleIncomingAdminCallMessage);
    } catch (e) {
      print('[FCM] Error initializing FCM service: $e');
    }
  }

  void _handleIncomingAdminCallMessage(RemoteMessage message) {
    final data = message.data;
    if (data['type'] == 'admin_incoming_call') {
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
            isRingingFirst: true,
          ),
        ),
      );
    }
  }

  Future<void> _subscribeToGenderTopics() async {
    try {
      final messaging = FirebaseMessaging.instance;
      // Subscribe to general marketing group
      await messaging.subscribeToTopic('hello24_all');
      print('[FCM] Subscribed to topic: hello24_all');

      // Subscribe to gender-specific marketing group
      final userGender = ApiClient.user?['display_gender']?.toString().toLowerCase() ?? 
                          ApiClient.user?['displayGender']?.toString().toLowerCase();

      if (userGender == 'male') {
        await messaging.subscribeToTopic('hello24_male');
        print('[FCM] Subscribed to topic: hello24_male');
        await messaging.unsubscribeFromTopic('hello24_female');
      } else if (userGender == 'female') {
        await messaging.subscribeToTopic('hello24_female');
        print('[FCM] Subscribed to topic: hello24_female');
        await messaging.unsubscribeFromTopic('hello24_male');
      }
    } catch (e) {
      print('[FCM] Error subscribing to gender topics: $e');
    }
  }

  Future<void> registerDevice(String fcmToken) async {
    if (ApiClient.token == null) return;
    try {
      await ApiClient.post('/api/users/device', {
        'deviceId': 'flutter_device_id',
        'fcmToken': fcmToken,
        'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'iOS' : 'Android',
        'appVersion': '1.0.0',
      });
      print('[FCM] Device registered successfully on backend');
    } catch (e) {
      print('[FCM] Failed to register device on backend: $e');
    }
  }

  Future<void> cleanup() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.unsubscribeFromTopic('hello24_all');
      await messaging.unsubscribeFromTopic('hello24_male');
      await messaging.unsubscribeFromTopic('hello24_female');
      print('[FCM] Unsubscribed from all topics on logout');
    } catch (e) {
      print('[FCM] Error unsubscribing from topics: $e');
    } finally {
      _initialized = false;
    }
  }
}
