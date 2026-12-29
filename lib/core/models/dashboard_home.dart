// Payload layar Beranda dari GET /brands/:brandId/dashboard/home.
class DashboardHome {
  const DashboardHome({
    required this.greeting,
    required this.date,
    required this.brandId,
    required this.brandName,
    this.brandLogoUrl,
    required this.scheduledCount,
    required this.publishedThisWeek,
    required this.needReplyCount,
    this.newComments,
    required this.tools,
  });

  final String greeting;
  final String date;
  final String brandId;
  final String brandName;
  final String? brandLogoUrl;
  final int scheduledCount;
  final int publishedThisWeek;
  final int needReplyCount;
  // null kalau server versi lama belum mengirimnya.
  final int? newComments;
  final List<String> tools;

  factory DashboardHome.fromJson(Map<String, dynamic> json) {
    final brand = json['brand'] as Map<String, dynamic>? ?? const {};
    final stats = json['stats'] as Map<String, dynamic>? ?? const {};
    final tools = json['tools'];
    return DashboardHome(
      greeting: json['greeting']?.toString() ?? '',
      date: json['date']?.toString() ?? '',
      brandId: brand['id']?.toString() ?? '',
      brandName: brand['name']?.toString() ?? '',
      brandLogoUrl: brand['logoUrl'] as String?,
      scheduledCount: (stats['scheduled'] as num?)?.toInt() ?? 0,
      publishedThisWeek: (stats['publishedThisWeek'] as num?)?.toInt() ?? 0,
      needReplyCount: (stats['needReply'] as num?)?.toInt() ?? 0,
      newComments: (stats['newComments'] as num?)?.toInt(),
      tools: tools is List
          ? tools.map((e) => e.toString()).toList(growable: false)
          : const <String>[],
    );
  }
}
