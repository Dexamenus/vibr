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

class PostScheduleMediaBrief {
  const PostScheduleMediaBrief({
    required this.id,
    required this.url,
    this.thumbnailUrl,
    this.filename,
    this.mimeType,
  });

  final String id;
  final String url;
  final String? thumbnailUrl;
  final String? filename;
  final String? mimeType;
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
    this.media = const [],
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
  final List<PostScheduleMediaBrief> media;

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

    // media list + thumbnailUrl: flat atau dari media[].mediaAsset
    final mediaItems = <PostScheduleMediaBrief>[];
    final rawMedia = json['media'];
    if (rawMedia is List) {
      for (final entry in rawMedia) {
        if (entry is! Map) continue;
        final asset = entry['mediaAsset'];
        if (asset is! Map) continue;
        final id = asset['id']?.toString() ?? '';
        final url = (asset['url'] ?? asset['thumbnailUrl'])?.toString() ?? '';
        if (id.isEmpty && url.isEmpty) continue;
        mediaItems.add(
          PostScheduleMediaBrief(
            id: id,
            url: url,
            thumbnailUrl: asset['thumbnailUrl']?.toString(),
            filename: asset['filename']?.toString(),
            mimeType: (asset['mimeType'] ?? asset['mime_type'])?.toString(),
          ),
        );
      }
    }

    String? thumb = json['thumbnailUrl'] as String?;
    if (thumb == null && mediaItems.isNotEmpty) {
      thumb = mediaItems.first.thumbnailUrl ?? mediaItems.first.url;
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
      media: mediaItems,
    );
  }

  static DateTime? _parseDate(dynamic raw) {
    if (raw is! String || raw.isEmpty) return null;
    // Backend simpan UTC. UI (jam, kalender, perbandingan DateTime.now())
    // selalu pakai jam lokal user, jadi langsung convert ke local di sini.
    return DateTime.tryParse(raw)?.toLocal();
  }
}
