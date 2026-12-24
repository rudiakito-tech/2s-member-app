import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

class FcmNotificationService {
  static String? currentToken;
  static Future<void> Function(String token)? onTokenUpdated;
  static bool _initialized = false;
  static final StreamController<RemoteMessage> foregroundMessages =
      StreamController<RemoteMessage>.broadcast();
  static final StreamController<RemoteMessage> notificationOpenMessages =
      StreamController<RemoteMessage>.broadcast();
  static RemoteMessage? initialOpenMessage;

  static Future<void> initialize({
    required Future<void> Function(String token) onToken,
  }) async {
    onTokenUpdated = onToken;
    if (!_initialized) {
      _initialized = true;
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      FirebaseMessaging.onMessage.listen((message) {
        foregroundMessages.add(message);
      });
      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        notificationOpenMessages.add(message);
      });
      FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
        currentToken = token;
        await onTokenUpdated?.call(token);
      });
    }

    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (kIsWeb) {
      return;
    }
    final initialMessage = await FirebaseMessaging.instance.getInitialMessage();
    if (initialMessage != null) {
      initialOpenMessage = initialMessage;
      notificationOpenMessages.add(initialMessage);
    }
    final token = await FirebaseMessaging.instance.getToken();
    if (token != null && token.isNotEmpty) {
      currentToken = token;
      await onTokenUpdated?.call(token);
    }
  }

  static Future<void> deleteToken() async {
    await FirebaseMessaging.instance.deleteToken();
    currentToken = null;
  }
}
