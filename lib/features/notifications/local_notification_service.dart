import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

abstract interface class DeviceNotificationGateway {
  bool get supportsNativeNotifications;

  Future<void> initialize();

  Future<bool?> areNotificationsEnabled();

  Future<bool?> requestPermission();

  Future<void> showPublishingAlert({
    required int id,
    required String title,
    required String body,
    bool isFailure = false,
  });
}

class LocalNotificationService implements DeviceNotificationGateway {
  LocalNotificationService({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _publishingChannelId = 'vibr_publishing_alerts';
  static const _publishingChannelName = 'Peringatan Publikasi';
  static const _publishingChannelDescription =
      'Notifikasi saat postingan terjadwal berhasil atau gagal tayang.';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  @override
  bool get supportsNativeNotifications =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<void> initialize() async {
    if (_initialized || !supportsNativeNotifications) return;
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );
      await _plugin.initialize(settings: settings);
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        await android?.createNotificationChannel(
          const AndroidNotificationChannel(
            _publishingChannelId,
            _publishingChannelName,
            description: _publishingChannelDescription,
            importance: Importance.high,
          ),
        );
      }
      _initialized = true;
    } catch (error) {
      debugPrint('LocalNotificationService initialize skipped: $error');
    }
  }

  @override
  Future<bool?> areNotificationsEnabled() async {
    if (!supportsNativeNotifications) return true;
    await initialize();
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return await android?.areNotificationsEnabled();
      }
      return true;
    } catch (error) {
      debugPrint('LocalNotificationService permission check failed: $error');
      return null;
    }
  }

  @override
  Future<bool?> requestPermission() async {
    if (!supportsNativeNotifications) return true;
    await initialize();
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return await android?.requestNotificationsPermission();
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final ios = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        return await ios?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
      }
      return true;
    } catch (error) {
      debugPrint('LocalNotificationService permission request failed: $error');
      return null;
    }
  }

  @override
  Future<void> showPublishingAlert({
    required int id,
    required String title,
    required String body,
    bool isFailure = false,
  }) async {
    if (!supportsNativeNotifications) return;
    await initialize();
    try {
      final androidDetails = AndroidNotificationDetails(
        _publishingChannelId,
        _publishingChannelName,
        channelDescription: _publishingChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
        styleInformation: BigTextStyleInformation(body),
      );
      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: androidDetails,
          iOS: iosDetails,
        ),
      );
    } catch (error) {
      debugPrint('LocalNotificationService show failed: $error');
    }
  }
}
