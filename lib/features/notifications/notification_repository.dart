import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../auth/auth_repository.dart';

class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.createdAt,
    this.readAt,
  });

  final String id;
  final String title;
  final String message;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isRead => readAt != null;

  bool get isPublishingAlert {
    final text = '${title.toLowerCase()} ${message.toLowerCase()}';
    return text.contains('posting') ||
        text.contains('publikasi') ||
        text.contains('tayang') ||
        text.contains('publish') ||
        text.contains('jadwal');
  }

  bool get isFailure {
    final text = '${title.toLowerCase()} ${message.toLowerCase()}';
    return text.contains('gagal') || text.contains('fail');
  }

  AppNotification copyWith({DateTime? readAt}) {
    return AppNotification(
      id: id,
      title: title,
      message: message,
      createdAt: createdAt,
      readAt: readAt ?? this.readAt,
    );
  }

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final createdRaw = json['createdAt']?.toString();
    final readRaw = json['readAt']?.toString();
    return AppNotification(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      createdAt:
          (createdRaw != null ? DateTime.tryParse(createdRaw)?.toLocal() : null) ??
          DateTime.now(),
      readAt: readRaw != null ? DateTime.tryParse(readRaw)?.toLocal() : null,
    );
  }
}

class NotificationPage {
  const NotificationPage({
    required this.items,
    required this.total,
    required this.unread,
    required this.page,
    required this.limit,
  });

  final List<AppNotification> items;
  final int total;
  final int unread;
  final int page;
  final int limit;
}

class NotificationRepository {
  NotificationRepository({ApiClient? apiClient})
    : _apiClient =
          apiClient ?? ApiClient(tokenProvider: SecureAccessTokenStore().read);

  final ApiClient _apiClient;

  Future<NotificationPage> list({
    int page = 1,
    int limit = 20,
    bool unreadOnly = false,
  }) async {
    final response = await _apiClient.get(
      'notifications',
      query: {
        'page': page,
        'limit': limit,
        if (unreadOnly) 'unreadOnly': true,
      },
    );

    if (response is! Map<String, dynamic>) {
      throw const ApiException(
        message: 'Server mengirim data notifikasi yang tidak valid.',
      );
    }

    final rawItems = response['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map<String, dynamic>>()
              .map(AppNotification.fromJson)
              .toList(growable: false)
        : const <AppNotification>[];

    return NotificationPage(
      items: items,
      total: _asInt(response['total'], items.length),
      unread: _asInt(
        response['unread'],
        items.where((item) => !item.isRead).length,
      ),
      page: _asInt(response['page'], page),
      limit: _asInt(response['limit'], limit),
    );
  }

  Future<void> markRead(String id) async {
    await _apiClient.post('notifications/$id/read');
  }

  Future<void> markAllRead() async {
    await _apiClient.post('notifications/read-all');
  }

  Future<void> delete(String id) async {
    await _apiClient.delete('notifications/$id');
  }

  Future<void> registerDeviceToken({
    required String token,
    required String platform,
    required bool publishingAlertsEnabled,
    required bool commentAlertsEnabled,
  }) async {
    await _apiClient.post(
      'notifications/device-token',
      body: {
        'token': token,
        'platform': platform,
        'publishingAlertsEnabled': publishingAlertsEnabled,
        'commentAlertsEnabled': commentAlertsEnabled,
      },
    );
  }

  Future<void> removeDeviceToken(String token) async {
    await _apiClient.post(
      'notifications/device-token/remove',
      body: {'token': token},
    );
  }

  Future<void> updatePreferences({
    String? token,
    bool? publishingAlertsEnabled,
    bool? commentAlertsEnabled,
  }) async {
    await _apiClient.patch(
      'notifications/preferences',
      body: {
        if (token != null && token.isNotEmpty) 'token': token,
        if (publishingAlertsEnabled != null)
          'publishingAlertsEnabled': publishingAlertsEnabled,
        if (commentAlertsEnabled != null)
          'commentAlertsEnabled': commentAlertsEnabled,
      },
    );
  }

  int _asInt(Object? raw, int fallback) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    return int.tryParse(raw?.toString() ?? '') ?? fallback;
  }

  void close() => _apiClient.close();
}
