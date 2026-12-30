import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/auth_flow.dart';
import 'fcm_push_service.dart';
import 'local_notification_service.dart';
import 'notification_repository.dart';

class NotificationCenterController extends ChangeNotifier {
  NotificationCenterController({
    NotificationRepository? repository,
    DeviceNotificationGateway? deviceGateway,
    PushTokenGateway? pushGateway,
    this.onNewPublishingAlert,
  }) : _repository = repository ?? NotificationRepository(),
       _ownsRepository = repository == null,
       _deviceGateway = deviceGateway ?? LocalNotificationService(),
       _pushGateway = pushGateway ?? FcmPushService();

  static const publishingAlertsPreferenceKey =
      'vibr.notifications.publishing_alerts';
  static const commentAlertsPreferenceKey = 'vibr.notifications.comment_alerts';

  final NotificationRepository _repository;
  final bool _ownsRepository;
  final DeviceNotificationGateway _deviceGateway;
  final PushTokenGateway _pushGateway;
  final ValueChanged<AppNotification>? onNewPublishingAlert;

  bool _publishingAlertsEnabled = true;
  bool _commentAlertsEnabled = false;
  bool? _devicePermissionGranted;
  bool _loading = false;
  Object? _error;
  List<AppNotification> _items = const [];
  int _unreadCount = 0;

  String? _currentPushToken;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<void>? _foregroundPushSub;

  bool _seeded = false;
  bool _refreshInFlight = false;
  bool _disposed = false;
  final Set<String> _knownIds = <String>{};
  Timer? _pollTimer;

  bool get publishingAlertsEnabled => _publishingAlertsEnabled;
  bool get commentAlertsEnabled => _commentAlertsEnabled;
  bool? get devicePermissionGranted => _devicePermissionGranted;
  bool get supportsNativeNotifications =>
      _deviceGateway.supportsNativeNotifications;
  String? get currentPushToken => _currentPushToken;
  bool get loading => _loading;
  Object? get error => _error;
  List<AppNotification> get items => List.unmodifiable(_items);
  List<AppNotification> get publishingItems => List.unmodifiable(
    _items.where((item) => item.isPublishingAlert).toList(growable: false),
  );
  int get unreadCount => _unreadCount;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _publishingAlertsEnabled =
        prefs.getBool(publishingAlertsPreferenceKey) ?? true;
    _commentAlertsEnabled = prefs.getBool(commentAlertsPreferenceKey) ?? false;

    await _deviceGateway.initialize();
    _devicePermissionGranted = await _deviceGateway.areNotificationsEnabled();

    if (_publishingAlertsEnabled &&
        _deviceGateway.supportsNativeNotifications &&
        _devicePermissionGranted == false) {
      _devicePermissionGranted = await _deviceGateway.requestPermission();
    }

    _notify();
    await _syncPushRegistration();
    await refresh(emitAlertsForNew: false);
  }

  Future<bool> _hasBackendSession() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AuthFlow.backendSessionPreferenceKey) ?? false;
  }

  Future<void> _syncPushRegistration() async {
    if (_disposed || !_pushGateway.isSupported) return;
    if (!await _hasBackendSession()) return;

    final token = await _pushGateway.initializeAndGetToken();
    if (_disposed) return;

    if (token != null && token.isNotEmpty) {
      _currentPushToken = token;
      await _registerTokenOnBackend(token);
    }

    _tokenRefreshSub?.cancel();
    _tokenRefreshSub = _pushGateway.onTokenRefresh.listen((newToken) {
      if (_disposed || newToken.trim().isEmpty) return;
      _currentPushToken = newToken.trim();
      _registerTokenOnBackend(_currentPushToken!);
    });

    _foregroundPushSub?.cancel();
    _foregroundPushSub = _pushGateway.onForegroundMessage.listen((_) {
      if (_disposed) return;
      refresh(emitAlertsForNew: true);
    });
  }

  Future<void> _registerTokenOnBackend(String token) async {
    if (!await _hasBackendSession()) return;
    try {
      await _repository.registerDeviceToken(
        token: token,
        platform: _pushGateway.platformName,
        publishingAlertsEnabled: _publishingAlertsEnabled,
        commentAlertsEnabled: _commentAlertsEnabled,
      );
    } catch (error) {
      debugPrint('Gagal mendaftarkan FCM token ke backend: $error');
    }
  }

  Future<void> unregisterDeviceToken() async {
    final token = _currentPushToken;
    _currentPushToken = null;
    if (token == null || token.isEmpty) return;
    if (!await _hasBackendSession()) return;
    try {
      await _repository.removeDeviceToken(token);
    } catch (error) {
      debugPrint('Gagal menghapus FCM token dari backend: $error');
    }
  }

  void startPolling({Duration interval = const Duration(seconds: 20)}) {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(interval, (_) {
      refresh(emitAlertsForNew: true);
    });
  }

  void stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> setPublishingAlertsEnabled(bool value) async {
    _publishingAlertsEnabled = value;
    _notify();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(publishingAlertsPreferenceKey, value);

    if (value && _deviceGateway.supportsNativeNotifications) {
      final enabled = await _deviceGateway.areNotificationsEnabled();
      if (enabled != true) {
        _devicePermissionGranted = await _deviceGateway.requestPermission();
      } else {
        _devicePermissionGranted = true;
      }
      _notify();
    }

    await _syncPreferencesToBackend();
  }

  Future<void> setCommentAlertsEnabled(bool value) async {
    _commentAlertsEnabled = value;
    _notify();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(commentAlertsPreferenceKey, value);

    await _syncPreferencesToBackend();
  }

  Future<void> _syncPreferencesToBackend() async {
    if (!await _hasBackendSession()) return;
    try {
      await _repository.updatePreferences(
        token: _currentPushToken,
        publishingAlertsEnabled: _publishingAlertsEnabled,
        commentAlertsEnabled: _commentAlertsEnabled,
      );
    } catch (error) {
      debugPrint('Gagal menyinkronkan preferensi notifikasi: $error');
    }
  }

  Future<bool?> requestDevicePermission() async {
    final granted = await _deviceGateway.requestPermission();
    _devicePermissionGranted =
        granted ?? await _deviceGateway.areNotificationsEnabled();
    _notify();
    return _devicePermissionGranted;
  }

  Future<void> refresh({
    bool emitAlertsForNew = true,
    bool showLoading = false,
  }) async {
    if (_disposed || _refreshInFlight) return;
    if (!await _hasBackendSession()) return;

    _refreshInFlight = true;
    if (showLoading) {
      _loading = true;
      _error = null;
      _notify();
    }

    try {
      final page = await _repository.list(page: 1, limit: 30);
      if (_disposed) return;

      final newlyArrived = <AppNotification>[];
      if (_seeded && emitAlertsForNew) {
        for (final item in page.items) {
          if (!_knownIds.contains(item.id) &&
              !item.isRead &&
              item.isPublishingAlert) {
            newlyArrived.add(item);
          }
        }
      }

      for (final item in page.items) {
        _knownIds.add(item.id);
      }
      _seeded = true;
      _items = page.items;
      _unreadCount = page.unread;
      _error = null;
      _notify();

      if (_publishingAlertsEnabled && newlyArrived.isNotEmpty) {
        for (final item in newlyArrived.reversed) {
          await _deviceGateway.showPublishingAlert(
            id: item.id.hashCode & 0x7fffffff,
            title: item.title,
            body: item.message,
            isFailure: item.isFailure,
          );
          onNewPublishingAlert?.call(item);
        }
      }
    } catch (error) {
      if (!_disposed && showLoading) {
        _error = error;
      }
    } finally {
      _refreshInFlight = false;
      if (!_disposed && showLoading) {
        _loading = false;
      }
      _notify();
    }
  }

  Future<void> markRead(String id) async {
    final index = _items.indexWhere((item) => item.id == id);
    if (index == -1 || _items[index].isRead) return;

    final updated = List<AppNotification>.from(_items);
    updated[index] = updated[index].copyWith(readAt: DateTime.now());
    _items = updated;
    _unreadCount = (_unreadCount - 1).clamp(0, _items.length);
    _notify();

    try {
      await _repository.markRead(id);
    } catch (_) {
      await refresh(emitAlertsForNew: false);
    }
  }

  Future<void> markAllRead() async {
    if (_unreadCount == 0 && _items.every((item) => item.isRead)) return;
    final now = DateTime.now();
    _items = _items
        .map((item) => item.isRead ? item : item.copyWith(readAt: now))
        .toList(growable: false);
    _unreadCount = 0;
    _notify();

    try {
      await _repository.markAllRead();
    } catch (_) {
      await refresh(emitAlertsForNew: false);
    }
  }

  Future<void> deleteNotification(String id) async {
    final targetIndex = _items.indexWhere((item) => item.id == id);
    if (targetIndex == -1) return;

    final wasUnread = !_items[targetIndex].isRead;
    _items = _items.where((item) => item.id != id).toList(growable: false);
    if (wasUnread && _unreadCount > 0) _unreadCount--;
    _notify();

    try {
      await _repository.delete(id);
    } catch (_) {
      await refresh(emitAlertsForNew: false);
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    stopPolling();
    _tokenRefreshSub?.cancel();
    _foregroundPushSub?.cancel();
    if (_ownsRepository) _repository.close();
    super.dispose();
  }
}
