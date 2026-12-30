import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Top-level background handler required by firebase_messaging when the app is
/// in background or terminated. Android automatically renders the notification
/// payload using the default `vibr_publishing_alerts` channel declared in
/// AndroidManifest.xml.
@pragma('vm:entry-point')
Future<void> vibrFirebaseBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (error) {
    debugPrint('FCM background init skipped: $error');
  }
}

/// Registers the background FCM handler safely on mobile platforms.
Future<void> registerVibrFirebaseBackgroundHandler() async {
  if (kIsWeb) return;
  if (defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS) {
    return;
  }
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    FirebaseMessaging.onBackgroundMessage(vibrFirebaseBackgroundHandler);
  } catch (error) {
    // Graceful fallback when google-services.json has not been added yet.
    debugPrint('FCM startup skipped (Firebase belum dikonfigurasi): $error');
  }
}

abstract interface class PushTokenGateway {
  bool get isSupported;

  String get platformName;

  Future<String?> initializeAndGetToken();

  Stream<String> get onTokenRefresh;

  Stream<void> get onForegroundMessage;
}

class FcmPushService implements PushTokenGateway {
  bool _ready = false;

  @override
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  String get platformName =>
      defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

  @override
  Future<String?> initializeAndGetToken() async {
    if (!isSupported) return null;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
            alert: true,
            badge: true,
            sound: true,
          );
      _ready = true;
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.trim().isEmpty) return null;
      return token.trim();
    } catch (error) {
      debugPrint('FcmPushService token unavailable: $error');
      return null;
    }
  }

  @override
  Stream<String> get onTokenRefresh =>
      _ready ? FirebaseMessaging.instance.onTokenRefresh : const Stream.empty();

  @override
  Stream<void> get onForegroundMessage => _ready
      ? FirebaseMessaging.onMessage.map((_) {})
      : const Stream.empty();
}
