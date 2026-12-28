// Model DesignJob dari backend. Response shape mirror backend GeneratorService.
// Field opsional karena status in-progress nggak include design.

enum DesignJobStatus {
  pending,
  inProgress,
  polledTooEarly,
  completed,
  failed,
  unknown;

  static DesignJobStatus parse(String? raw) {
    switch (raw) {
      case 'pending':
        return DesignJobStatus.pending;
      case 'in_progress':
        return DesignJobStatus.inProgress;
      case 'polled_too_early':
        return DesignJobStatus.polledTooEarly;
      case 'completed':
        return DesignJobStatus.completed;
      case 'failed':
        return DesignJobStatus.failed;
      default:
        return DesignJobStatus.unknown;
    }
  }

  bool get isTerminal =>
      this == DesignJobStatus.completed || this == DesignJobStatus.failed;
}

class DesignPage {
  const DesignPage({
    required this.index,
    required this.thumbnailUrl,
    this.width,
    this.height,
  });

  final int index;
  final String thumbnailUrl;
  final int? width;
  final int? height;

  factory DesignPage.fromJson(Map<String, dynamic> json) {
    final thumb = json['thumbnail'];
    String url = '';
    int? w;
    int? h;
    if (thumb is Map<String, dynamic>) {
      url = (thumb['url'] ?? '').toString();
      w = (thumb['width'] as num?)?.toInt();
      h = (thumb['height'] as num?)?.toInt();
    }
    return DesignPage(
      index: (json['index'] as num?)?.toInt() ?? 0,
      thumbnailUrl: url,
      width: w,
      height: h,
    );
  }
}

class DesignJob {
  const DesignJob({
    required this.jobId,
    required this.status,
    this.editUrl,
    this.viewUrl,
    this.pages = const [],
    this.retryAfterSeconds,
    this.failureReason,
  });

  final String jobId;
  final DesignJobStatus status;
  final String? editUrl;
  final String? viewUrl;
  final List<DesignPage> pages;
  final int? retryAfterSeconds;
  final String? failureReason;

  bool get isDone => status == DesignJobStatus.completed;
  bool get isFailed => status == DesignJobStatus.failed;

  String? get firstThumbnailUrl =>
      pages.isEmpty ? null : pages.first.thumbnailUrl;

  factory DesignJob.fromJson(Map<String, dynamic> json) {
    final design = json['design'];
    List<DesignPage> pages = const [];
    String? editUrl;
    String? viewUrl;
    if (design is Map<String, dynamic>) {
      editUrl = design['edit_url'] as String?;
      viewUrl = design['url'] as String?;
      final rawPages = design['pages'];
      if (rawPages is List) {
        pages = rawPages
            .whereType<Map<String, dynamic>>()
            .map(DesignPage.fromJson)
            .toList(growable: false);
      }
    }
    final failure = json['failure'];
    String? failureReason;
    if (failure is Map && failure['message'] is String) {
      failureReason = failure['message'] as String;
    } else if (failure is String) {
      failureReason = failure;
    }
    final retry = json['retryAfterSeconds'] ??
        (json['polling'] is Map ? (json['polling'] as Map)['waitSeconds'] : null);
    return DesignJob(
      jobId: (json['jobId'] ?? json['id'] ?? '').toString(),
      status: DesignJobStatus.parse(json['status']?.toString()),
      editUrl: editUrl,
      viewUrl: viewUrl,
      pages: pages,
      retryAfterSeconds: (retry as num?)?.toInt(),
      failureReason: failureReason,
    );
  }
}
