import 'package:flutter/material.dart';

enum InsightsSentiment { positive, question, negative, neutral }

/// Nama platform dari server ('instagram') menjadi nama tampilan.
String platformLabel(Object? raw) => switch (raw?.toString()) {
  'instagram' => 'Instagram',
  'facebook' => 'Facebook',
  'threads' => 'Threads',
  final other => other ?? '',
};

class InsightsComment {
  const InsightsComment({
    required this.id,
    required this.handle,
    required this.message,
    required this.postTitle,
    required this.platform,
    required this.commentedAt,
    this.sentiment,
    this.isResolved = false,
    this.reply,
  });

  final String id;
  final String handle;
  final String message;
  final String postTitle;
  final String platform;
  final DateTime commentedAt;

  /// null = belum dianalisis AI.
  final InsightsSentiment? sentiment;
  final bool isResolved;
  final String? reply;

  factory InsightsComment.fromJson(Map<String, dynamic> json) {
    final label = json['label'];
    final replies = json['replies'];
    return InsightsComment(
      id: json['id'].toString(),
      handle: (json['authorName'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      postTitle: (json['postTitle'] ?? '').toString(),
      platform: platformLabel(json['platform']),
      commentedAt:
          DateTime.tryParse('${json['commentedAt']}')?.toLocal() ??
          DateTime.now(),
      sentiment: label is Map
          ? InsightsSentiment.values.asNameMap()[label['label']]
          : null,
      isResolved: json['resolved'] == true,
      reply: replies is List && replies.isNotEmpty && replies.last is Map
          ? (replies.last as Map)['replyText']?.toString()
          : null,
    );
  }

  /// Teks dari server untuk komentar yang hanya berisi stiker atau gambar.
  static const mediaMessage = '[Stiker atau gambar]';

  bool get isMedia => message == mediaMessage;

  String get initials {
    final letters = handle.replaceAll(RegExp(r'[^A-Za-z0-9 ]'), '').trim();
    if (letters.isEmpty) return '?';
    final words = letters.split(RegExp(r'\s+'));
    final text = words.length > 1
        ? words[0][0] + words[1][0]
        : letters.substring(0, letters.length < 2 ? 1 : 2);
    return text.toUpperCase();
  }

  Color get sentimentColor => switch (sentiment) {
    InsightsSentiment.positive => const Color(0xFF00D6A5),
    InsightsSentiment.question => const Color(0xFFFFB648),
    InsightsSentiment.negative => const Color(0xFFFF5268),
    InsightsSentiment.neutral => const Color(0xFF6FA8FF),
    null => const Color(0xFF8E8C99),
  };

  String get sentimentLabel => switch (sentiment) {
    InsightsSentiment.positive => 'Positif',
    InsightsSentiment.question => 'Pertanyaan',
    InsightsSentiment.negative => 'Negatif',
    InsightsSentiment.neutral => 'Netral',
    null => 'Belum dianalisis',
  };

  InsightsComment copyWith({bool? isResolved, String? reply}) =>
      InsightsComment(
        id: id,
        handle: handle,
        message: message,
        postTitle: postTitle,
        platform: platform,
        commentedAt: commentedAt,
        sentiment: sentiment,
        isResolved: isResolved ?? this.isResolved,
        reply: reply ?? this.reply,
      );
}

/// Angka terakhir satu postingan yang sudah tayang.
class PostStatistics {
  const PostStatistics({
    required this.views,
    required this.reach,
    required this.likes,
    required this.comments,
    required this.shares,
    required this.saves,
  });

  final int views;
  final int reach;
  final int likes;
  final int comments;
  final int shares;
  final int saves;

  factory PostStatistics.fromJson(Map<String, dynamic> json) {
    int count(String key) => (json[key] as num?)?.toInt() ?? 0;
    return PostStatistics(
      views: count('impressions'),
      reach: count('reach'),
      likes: count('likes'),
      comments: count('comments'),
      shares: count('shares'),
      saves: count('saves'),
    );
  }
}

/// Angka satu periode atau satu tanggal. null = tidak diberikan platform.
class PerformanceTotals {
  const PerformanceTotals({
    this.views = 0,
    this.interactions = 0,
    this.engagementRate,
    this.avgReachPerPost,
  });

  final int views;
  final int interactions;
  final double? engagementRate;
  final double? avgReachPerPost;

  factory PerformanceTotals.fromJson(Map<String, dynamic> json) =>
      PerformanceTotals(
        views: (json['views'] as num?)?.toInt() ?? 0,
        interactions: (json['interactions'] as num?)?.toInt() ?? 0,
        engagementRate: (json['engagementRate'] as num?)?.toDouble(),
        avgReachPerPost: (json['avgReachPerPost'] as num?)?.toDouble(),
      );
}

class TopEngagementPost {
  const TopEngagementPost({
    required this.title,
    required this.platform,
    required this.interactions,
    this.engagementRate,
  });

  final String title;
  final String platform;
  final int interactions;
  final double? engagementRate;

  factory TopEngagementPost.fromJson(Map<String, dynamic> json) =>
      TopEngagementPost(
        title: (json['title'] ?? '').toString(),
        platform: platformLabel(json['platform']),
        interactions: (json['interactions'] as num?)?.toInt() ?? 0,
        engagementRate: (json['engagementRate'] as num?)?.toDouble(),
      );
}

/// Akun yang datanya tidak bisa diambil lengkap.
class InsightsIssue {
  const InsightsIssue({
    required this.platform,
    required this.accountName,
    required this.issue,
  });

  final String platform;
  final String accountName;
  final String issue;

  factory InsightsIssue.fromJson(Map<String, dynamic> json) => InsightsIssue(
    platform: platformLabel(json['platform']),
    accountName: (json['accountName'] ?? '').toString(),
    issue: (json['issue'] ?? '').toString(),
  );

  String get explanation => switch (issue) {
    'permission' => 'Izin membaca statistik atau komentar belum diberikan.',
    'expired' => 'Koneksi berakhir. Hubungkan ulang akun ini di Profil.',
    _ => 'Sebagian data belum bisa diambil. Akan dicoba lagi otomatis.',
  };
}

class InsightsPerformance {
  const InsightsPerformance({
    required this.postCount,
    required this.trackedCount,
    required this.totals,
    this.series = const [],
    this.topPosts = const [],
    this.issues = const [],
  });

  final int postCount;
  final int trackedCount;
  final PerformanceTotals totals;
  final List<({DateTime date, PerformanceTotals totals})> series;
  final List<TopEngagementPost> topPosts;
  final List<InsightsIssue> issues;

  factory InsightsPerformance.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> rows(Object? value) => value is List
        ? value.whereType<Map<String, dynamic>>().toList()
        : const [];
    final sync = json['sync'];
    final totals = json['totals'];
    return InsightsPerformance(
      postCount: (json['postCount'] as num?)?.toInt() ?? 0,
      trackedCount: (json['trackedCount'] as num?)?.toInt() ?? 0,
      totals: totals is Map<String, dynamic>
          ? PerformanceTotals.fromJson(totals)
          : const PerformanceTotals(),
      series: [
        for (final row in rows(json['series']))
          if (DateTime.tryParse('${row['date']}') case final date?)
            (date: date, totals: PerformanceTotals.fromJson(row)),
      ],
      topPosts: rows(json['topPosts']).map(TopEngagementPost.fromJson).toList(),
      issues: rows(sync is Map ? sync['issues'] : null)
          .map(InsightsIssue.fromJson)
          .toList(),
    );
  }
}
