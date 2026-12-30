import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibr/core/theme/app_theme.dart';
import 'package:vibr/features/auth/auth_flow.dart';
import 'package:vibr/features/notifications/fcm_push_service.dart';
import 'package:vibr/features/notifications/local_notification_service.dart';
import 'package:vibr/features/notifications/notification_center_controller.dart';
import 'package:vibr/features/notifications/notification_repository.dart';
import 'package:vibr/features/profile/notifications/notifications_screen.dart';

class _FakeNotificationRepository extends NotificationRepository {
  _FakeNotificationRepository(this._pages);

  final List<NotificationPage> _pages;
  int _callCount = 0;
  final List<String> markedReadIds = [];
  int markAllReadCalls = 0;
  final List<String> deletedIds = [];
  final List<({String token, String platform, bool publishing, bool comment})>
  registeredTokens = [];
  final List<String> removedTokens = [];
  final List<({String? token, bool? publishing, bool? comment})>
  updatedPreferences = [];

  @override
  Future<void> registerDeviceToken({
    required String token,
    required String platform,
    required bool publishingAlertsEnabled,
    required bool commentAlertsEnabled,
  }) async {
    registeredTokens.add((
      token: token,
      platform: platform,
      publishing: publishingAlertsEnabled,
      comment: commentAlertsEnabled,
    ));
  }

  @override
  Future<void> removeDeviceToken(String token) async {
    removedTokens.add(token);
  }

  @override
  Future<void> updatePreferences({
    String? token,
    bool? publishingAlertsEnabled,
    bool? commentAlertsEnabled,
  }) async {
    updatedPreferences.add((
      token: token,
      publishing: publishingAlertsEnabled,
      comment: commentAlertsEnabled,
    ));
  }

  @override
  Future<NotificationPage> list({
    int page = 1,
    int limit = 20,
    bool unreadOnly = false,
  }) async {
    final index = _callCount < _pages.length ? _callCount : _pages.length - 1;
    _callCount++;
    return _pages[index];
  }

  @override
  Future<void> markRead(String id) async {
    markedReadIds.add(id);
  }

  @override
  Future<void> markAllRead() async {
    markAllReadCalls++;
  }

  @override
  Future<void> delete(String id) async {
    deletedIds.add(id);
  }

  @override
  void close() {}
}

class _FakeDeviceGateway implements DeviceNotificationGateway {
  _FakeDeviceGateway({
    this.supportsNativeNotifications = true,
    this.enabled = true,
    this.requestResult = true,
  });

  @override
  final bool supportsNativeNotifications;

  bool? enabled;
  bool? requestResult;
  int initCalls = 0;
  int requestCalls = 0;
  final List<({int id, String title, String body, bool isFailure})> shown = [];

  @override
  Future<void> initialize() async {
    initCalls++;
  }

  @override
  Future<bool?> areNotificationsEnabled() async => enabled;

  @override
  Future<bool?> requestPermission() async {
    requestCalls++;
    enabled = requestResult;
    return requestResult;
  }

  @override
  Future<void> showPublishingAlert({
    required int id,
    required String title,
    required String body,
    bool isFailure = false,
  }) async {
    shown.add((id: id, title: title, body: body, isFailure: isFailure));
  }
}

class _FakePushGateway implements PushTokenGateway {
  _FakePushGateway({
    this.isSupported = true,
    this.platformName = 'android',
    this.initialToken = 'fcm-test-token-1',
  });

  @override
  final bool isSupported;

  @override
  final String platformName;

  final String? initialToken;
  final tokenRefreshController = StreamController<String>.broadcast();
  final foregroundController = StreamController<void>.broadcast();

  @override
  Future<String?> initializeAndGetToken() async => initialToken;

  @override
  Stream<String> get onTokenRefresh => tokenRefreshController.stream;

  @override
  Stream<void> get onForegroundMessage => foregroundController.stream;

  void dispose() {
    tokenRefreshController.close();
    foregroundController.close();
  }
}

AppNotification _sampleNotification({
  required String id,
  String title = 'Posting berhasil tayang',
  String message = '"Promo Kopi" sudah tayang di instagram.',
  DateTime? readAt,
}) {
  return AppNotification(
    id: id,
    title: title,
    message: message,
    createdAt: DateTime(2026, 12, 30, 12, 0),
    readAt: readAt,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      AuthFlow.backendSessionPreferenceKey: true,
    });
  });

  test(
    'emits device and in-app alerts only for new unread publishing notifications when enabled',
    () async {
      final first = _sampleNotification(id: 'n-1');
      final second = _sampleNotification(
        id: 'n-2',
        title: 'Posting gagal tayang',
        message: '"Promo Kopi" gagal tayang di instagram: token expired',
      );
      final repo = _FakeNotificationRepository([
        NotificationPage(
          items: [first],
          total: 1,
          unread: 1,
          page: 1,
          limit: 30,
        ),
        NotificationPage(
          items: [second, first],
          total: 2,
          unread: 2,
          page: 1,
          limit: 30,
        ),
      ]);
      final gateway = _FakeDeviceGateway(enabled: true);
      final inAppAlerts = <AppNotification>[];

      final controller = NotificationCenterController(
        repository: repo,
        deviceGateway: gateway,
        pushGateway: _FakePushGateway(isSupported: false),
        onNewPublishingAlert: inAppAlerts.add,
      );
      addTearDown(controller.dispose);

      // Initial seed must NOT spam alerts for already-existing items.
      await controller.init();
      expect(controller.unreadCount, 1);
      expect(gateway.shown, isEmpty);
      expect(inAppAlerts, isEmpty);

      // Next refresh discovers n-2 -> fires OS + in-app alert!
      await controller.refresh(emitAlertsForNew: true);
      expect(controller.unreadCount, 2);
      expect(gateway.shown, hasLength(1));
      expect(gateway.shown.first.title, 'Posting gagal tayang');
      expect(gateway.shown.first.isFailure, isTrue);
      expect(inAppAlerts.map((n) => n.id), ['n-2']);
    },
  );

  test(
    'disabling publishing alerts persists preference and suppresses new OS/in-app alerts',
    () async {
      final first = _sampleNotification(id: 'n-1');
      final second = _sampleNotification(id: 'n-2');
      final repo = _FakeNotificationRepository([
        NotificationPage(
          items: [first],
          total: 1,
          unread: 1,
          page: 1,
          limit: 30,
        ),
        NotificationPage(
          items: [second, first],
          total: 2,
          unread: 2,
          page: 1,
          limit: 30,
        ),
      ]);
      final gateway = _FakeDeviceGateway(enabled: true);
      final inAppAlerts = <AppNotification>[];

      final controller = NotificationCenterController(
        repository: repo,
        deviceGateway: gateway,
        pushGateway: _FakePushGateway(isSupported: false),
        onNewPublishingAlert: inAppAlerts.add,
      );
      addTearDown(controller.dispose);

      await controller.init();
      await controller.setPublishingAlertsEnabled(false);

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getBool(
          NotificationCenterController.publishingAlertsPreferenceKey,
        ),
        isFalse,
      );
      expect(repo.updatedPreferences.last.publishing, isFalse);

      await controller.refresh(emitAlertsForNew: true);
      expect(controller.items, hasLength(2));
      expect(gateway.shown, isEmpty);
      expect(inAppAlerts, isEmpty);
    },
  );

  test(
    'registers FCM token, syncs preferences, refreshes on foreground push, and unregisters on sign out',
    () async {
      final first = _sampleNotification(id: 'n-1');
      final second = _sampleNotification(id: 'n-2');
      final repo = _FakeNotificationRepository([
        NotificationPage(
          items: [first],
          total: 1,
          unread: 1,
          page: 1,
          limit: 30,
        ),
        NotificationPage(
          items: [second, first],
          total: 2,
          unread: 2,
          page: 1,
          limit: 30,
        ),
      ]);
      final deviceGateway = _FakeDeviceGateway(enabled: true);
      final pushGateway = _FakePushGateway(initialToken: 'fcm-device-123');
      addTearDown(pushGateway.dispose);

      final controller = NotificationCenterController(
        repository: repo,
        deviceGateway: deviceGateway,
        pushGateway: pushGateway,
      );
      addTearDown(controller.dispose);

      await controller.init();
      expect(repo.registeredTokens, hasLength(1));
      expect(repo.registeredTokens.first.token, 'fcm-device-123');
      expect(repo.registeredTokens.first.publishing, isTrue);

      // Foreground FCM push triggers refresh & alert.
      pushGateway.foregroundController.add(null);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(deviceGateway.shown, hasLength(1));

      // Sign-out unregisters device token.
      await controller.unregisterDeviceToken();
      expect(repo.removedTokens, ['fcm-device-123']);
    },
  );

  testWidgets(
    'NotificationsScreen shows publishing alert history, permission action, and read/delete controls',
    (WidgetTester tester) async {
      final notif = _sampleNotification(id: 'n-10');
      final repo = _FakeNotificationRepository([
        NotificationPage(
          items: [notif],
          total: 1,
          unread: 1,
          page: 1,
          limit: 30,
        ),
      ]);
      final gateway = _FakeDeviceGateway(enabled: false, requestResult: true);
      final controller = NotificationCenterController(
        repository: repo,
        deviceGateway: gateway,
      );
      addTearDown(controller.dispose);

      await controller.refresh(emitAlertsForNew: false);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('id', 'ID'),
          supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: NotificationsScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('request-notification-permission')),
        findsOneWidget,
      );

      // Grant device permission via button.
      await tester.tap(
        find.byKey(const ValueKey('request-notification-permission')),
      );
      await tester.pumpAndSettle();
      expect(gateway.requestCalls, 1);
      // Dismiss top toast timer cleanly.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      // Scroll down to publishing alert history section.
      await tester.scrollUntilVisible(
        find.text('Posting berhasil tayang'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Posting berhasil tayang'), findsOneWidget);

      // Mark all read.
      await tester.ensureVisible(
        find.byKey(const ValueKey('mark-all-notifications-read')),
      );
      await tester.tap(
        find.byKey(const ValueKey('mark-all-notifications-read')),
      );
      await tester.pumpAndSettle();
      expect(repo.markAllReadCalls, 1);
      expect(controller.unreadCount, 0);

      // Delete notification.
      await tester.ensureVisible(
        find.byKey(const ValueKey('delete-notification-n-10')),
      );
      await tester.tap(find.byKey(const ValueKey('delete-notification-n-10')));
      await tester.pumpAndSettle();
      expect(repo.deletedIds, ['n-10']);
      expect(find.text('Posting berhasil tayang'), findsNothing);
    },
  );
}
