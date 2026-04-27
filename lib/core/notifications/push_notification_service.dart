import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../supabase/supabase_service.dart';

Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Firebase config may be missing on local/dev environments.
  }
}

class PushNotificationService {
  static StreamSubscription<String>? _tokenRefreshSubscription;
  static StreamSubscription<RemoteMessage>? _openedAppSubscription;
  static bool _initialized = false;
  static bool _firebaseReady = false;

  static bool get firebaseReady => _firebaseReady;

  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    try {
      await Firebase.initializeApp();
      _firebaseReady = true;
    } catch (_) {
      _firebaseReady = false;
      return;
    }

    final messaging = FirebaseMessaging.instance;
    await messaging.setAutoInitEnabled(true);

    _tokenRefreshSubscription = messaging.onTokenRefresh.listen((token) {
      unawaited(_registerToken(token));
    });

    _openedAppSubscription = FirebaseMessaging.onMessageOpenedApp.listen((_) {});
    await messaging.getInitialMessage();

    await _registerCurrentToken();
  }

  static Future<void> requestPermissions() async {
    if (!_firebaseReady) return;
    final settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      announcement: false,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
    );
    if (settings.authorizationStatus == AuthorizationStatus.denied) return;
    await _registerCurrentToken();
  }

  static Future<void> _registerCurrentToken() async {
    if (!_firebaseReady) return;
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null || token.isEmpty) return;
    await _registerToken(token);
  }

  static Future<void> _registerToken(String token) async {
    if (token.trim().isEmpty) return;
    await SupabaseService.upsertDevicePushToken(
      token: token,
      platform: _platformLabel(),
      enabled: true,
    );
  }

  static String _platformLabel() {
    if (kIsWeb) return 'web';
    if (Platform.isIOS) return 'ios';
    if (Platform.isAndroid) return 'android';
    if (Platform.isMacOS) return 'macos';
    if (Platform.isWindows) return 'windows';
    if (Platform.isLinux) return 'linux';
    return 'unknown';
  }

  static Future<void> disableForCurrentUser() async {
    await SupabaseService.disableDevicePushTokensForCurrentUser();
  }

  static Future<void> dispose() async {
    await _tokenRefreshSubscription?.cancel();
    await _openedAppSubscription?.cancel();
    _tokenRefreshSubscription = null;
    _openedAppSubscription = null;
    _initialized = false;
  }
}
