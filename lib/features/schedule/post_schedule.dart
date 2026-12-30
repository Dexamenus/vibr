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
    this.publishedPostId,
    this.commentCount,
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
  final String? publishedPostId;
  final int? commentCount; // dari statistik terakhir posting yang tayang

  bool get hasRenderableContent {
    final hasCaption = (caption?.trim().isNotEmpty ?? false);
    final hasTitle = title.trim().isNotEmpty;
    final hasThumb = (thumbnailUrl?.trim().isNotEmpty ?? false);
    return hasCaption || hasTitle || hasThumb || media.isNotEmpty;
  }

  PostScheduleBrief mergeWithPublished(PostScheduleBrief published) {
    final mergedCaption = (caption?.trim().isNotEmpty ?? false)
        ? caption
        : published.caption;
    final mergedTitle = title.trim().isNotEmpty ? title : published.title;
    final mergedThumb = (thumbnailUrl?.trim().isNotEmpty ?? false)
        ? thumbnailUrl
        : published.thumbnailUrl;
    final mergedPlatform = (platform?.trim().isNotEmpty ?? false)
        ? platform
        : published.platform;
    final mergedAccount = (accountName?.trim().isNotEmpty ?? false)
        ? accountName
        : published.accountName;
    final mergedMedia = media.isNotEmpty ? media : published.media;

    return PostScheduleBrief(
      id: id,
      title: mergedTitle,
      status: PostScheduleStatus.published,
      postType: postType ?? published.postType,
      scheduledAt: scheduledAt ?? published.scheduledAt,
      publishedAt: published.publishedAt ?? publishedAt,
      caption: mergedCaption,
      thumbnailUrl: mergedThumb,
      platform: mergedPlatform,
      accountName: mergedAccount,
      media: mergedMedia,
      publishedPostId: published.publishedPostId ?? publishedPostId,
      commentCount: published.commentCount ?? commentCount,
    );
  }

  factory PostScheduleBrief.fromJson(Map<String, dynamic> json) {
    // Endpoint /brands/:brandId/published-posts membungkus detail jadwal di
    // dalam field nested `schedule` ({ id, publishedAt, schedule: { ... } }).
    // Unwrap agar platform (termasuk Threads), caption, media, dan schedule.id
    // terbaca utuh dan tidak menghasilkan duplikat kosong.
    final nestedSchedule = json['schedule'];
    final source = nestedSchedule is Map
        ? Map<String, dynamic>.from(nestedSchedule)
        : json;
    final publishedPostId = nestedSchedule is Map
        ? json['id']?.toString()
        : null;

    // Backend return 2 shape: brief flat (toScheduleBrief) atau full entity
    // (list schedules). caption bisa String atau nested {caption:...}.
    String? captionStr;
    final rawCaption = source['caption'] ?? json['caption'];
    if (rawCaption is String) {
      captionStr = rawCaption;
    } else if (rawCaption is Map) {
      captionStr = rawCaption['caption']?.toString();
    }

    // media list + thumbnailUrl: flat atau dari media[].mediaAsset
    final mediaItems = <PostScheduleMediaBrief>[];
    final rawMedia = source['media'] ?? json['media'];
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

    String? thumb =
        (source['thumbnailUrl'] ?? json['thumbnailUrl'])?.toString();
    if ((thumb == null || thumb.isEmpty) && mediaItems.isNotEmpty) {
      thumb = mediaItems.first.thumbnailUrl ?? mediaItems.first.url;
    }

    // platform & accountName: flat atau dari socialAccount nested
    String? platform = (source['platform'] ?? json['platform'])?.toString();
    String? accountName =
        (source['accountName'] ?? json['accountName'])?.toString();
    final socialAccount = source['socialAccount'] ?? json['socialAccount'];
    if (socialAccount is Map) {
      platform ??= socialAccount['platform']?.toString();
      accountName ??= socialAccount['accountName']?.toString();
    }

    final resolvedId =
        (source['id'] ?? json['id'] ?? '').toString();
    final resolvedStatus = nestedSchedule is Map && source['status'] == null
        ? PostScheduleStatus.published
        : PostScheduleStatus.parse(
            (source['status'] ?? json['status'])?.toString(),
          );
    final resolvedPublishedAt =
        _parseDate(json['publishedAt']) ?? _parseDate(source['publishedAt']);

    return PostScheduleBrief(
      id: resolvedId,
      title: (source['title'] ?? json['title'] ?? '').toString(),
      status: resolvedStatus,
      postType: (source['postType'] ?? json['postType'])?.toString(),
      scheduledAt:
          _parseDate(source['scheduledAt']) ?? _parseDate(json['scheduledAt']),
      publishedAt: resolvedPublishedAt,
      caption: captionStr,
      thumbnailUrl: thumb,
      platform: platform?.trim().toLowerCase(),
      accountName: accountName,
      media: mediaItems,
      publishedPostId: publishedPostId,
      commentCount: switch (json['latestSnapshot']) {
        {'comments': final num count} => count.toInt(),
        _ => null,
      },
    );
  }

  static DateTime? _parseDate(dynamic raw) {
    if (raw is! String || raw.isEmpty) return null;
    // Backend simpan UTC. UI (jam, kalender, perbandingan DateTime.now())
    // selalu pakai jam lokal user, jadi langsung convert ke local di sini.
    return DateTime.tryParse(raw)?.toLocal();
  }
}
