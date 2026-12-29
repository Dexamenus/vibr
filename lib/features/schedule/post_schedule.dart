// Model PostSchedule — mirror shape dari backend's toScheduleBrief() mapper.
// Dipakai di schedule list + calendar view.

enum PostScheduleStatus {
  draft,
  scheduled,
  publishing,
  published,
  failed,
  canceled,
  unknown;

  static PostScheduleStatus parse(String? raw) {
    switch (raw) {
      case 'draft':
        return PostScheduleStatus.draft;
      case 'scheduled':
        return PostScheduleStatus.scheduled;
      case 'publishing':
        return PostScheduleStatus.publishing;
      case 'published':
        return PostScheduleStatus.published;
      case 'failed':
        return PostScheduleStatus.failed;
      case 'canceled':
      case 'cancelled':
        return PostScheduleStatus.canceled;
      default:
        return PostScheduleStatus.unknown;
    }
  }
}

class PostScheduleBrief {
  const PostScheduleBrief({
    required this.id,
    required this.title,
    required this.status,
    this.postType,
    this.scheduledAt,
    this.publishedAt,
    this.caption,
    this.thumbnailUrl,
    this.platform,
    this.accountName,
  });

  final String id;
  final String title;
  final PostScheduleStatus status;
  final String? postType; // 'post' | 'story' | 'reel'
  final DateTime? scheduledAt;
  final DateTime? publishedAt;
  final String? caption;
  final String? thumbnailUrl;
  final String? platform; // 'facebook' | 'instagram' | 'threads'
  final String? accountName;

  factory PostScheduleBrief.fromJson(Map<String, dynamic> json) {
    // Backend return 2 shape: brief flat (list endpoint lama) atau full entity
    // (list endpoint sekarang). caption bisa String atau nested {caption:...}.
    String? captionStr;
    final rawCaption = json['caption'];
    if (rawCaption is String) {
      captionStr = rawCaption;
    } else if (rawCaption is Map) {
      captionStr = rawCaption['caption']?.toString();
    }

    // thumbnailUrl: flat atau dari media[0].mediaAsset.url
    String? thumb = json['thumbnailUrl'] as String?;
    if (thumb == null) {
      final media = json['media'];
      if (media is List && media.isNotEmpty) {
        final first = media.first;
        if (first is Map) {
          final asset = first['mediaAsset'];
          if (asset is Map) {
            thumb = (asset['thumbnailUrl'] ?? asset['url'])?.toString();
          }
        }
      }
    }

    // platform & accountName: flat atau dari socialAccount nested
    String? platform = json['platform'] as String?;
    String? accountName = json['accountName'] as String?;
    final socialAccount = json['socialAccount'];
    if (socialAccount is Map) {
      platform ??= socialAccount['platform']?.toString();
      accountName ??= socialAccount['accountName']?.toString();
    }

    return PostScheduleBrief(
      id: json['id'] as String,
      title: (json['title'] ?? '') as String,
      status: PostScheduleStatus.parse(json['status']?.toString()),
      postType: json['postType'] as String?,
      scheduledAt: _parseDate(json['scheduledAt']),
      publishedAt: _parseDate(json['publishedAt']),
      caption: captionStr,
      thumbnailUrl: thumb,
      platform: platform,
      accountName: accountName,
    );
  }

  static DateTime? _parseDate(dynamic raw) {
    if (raw is! String || raw.isEmpty) return null;
    // Backend simpan UTC. UI (jam, kalender, perbandingan DateTime.now())
    // selalu pakai jam lokal user, jadi langsung convert ke local di sini.
    return DateTime.tryParse(raw)?.toLocal();
  }
}
