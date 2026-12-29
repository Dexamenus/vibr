import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/localization/vibr_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/line_chart_card.dart';
import '../../../shared/widgets/metric_card.dart';
import '../../../shared/widgets/section_heading.dart';
import '../../../shared/widgets/selectable_pill.dart';
import '../../../shared/widgets/social_platform_icon.dart';
import '../insights_controller.dart';
import '../insights_models.dart';
import '../widgets/insight_bottom_sheets.dart';
import '../widgets/insights_status.dart';

class OverviewTab extends StatelessWidget {
  const OverviewTab({super.key, required this.controller});

  final InsightsController controller;

  static const _postTypes = [
    (label: 'Semua', value: null),
    (label: 'Post', value: 'post'),
    (label: 'Reels', value: 'reel'),
  ];

  Future<void> _showFilter(BuildContext context) async {
    final result = await showModalBottomSheet<({int days, String? platform})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => AnalyticsFilterSheet(
        initialDays: controller.days,
        initialPlatform: controller.platform,
      ),
    );
    if (result == null) return;
    await controller.setFilter(
      days: result.days,
      platform: result.platform,
      postType: controller.postType,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String t(String value) => VibrLocalizations.text(context, value);
    final data = controller.performance;

    return RefreshIndicator(
      onRefresh: controller.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 110),
        children: [
          SectionHeading(
            title: t('Kinerja konten'),
            padding: const EdgeInsets.only(bottom: 16),
            trailing: FilterButton(onTap: () => _showFilter(context)),
          ),
          Text(
            t('Tipe konten'),
            style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 8,
            children: [
              for (final type in _postTypes)
                SelectablePill(
                  label: t(type.label),
                  selected: controller.postType == type.value,
                  onTap: () => controller.setFilter(
                    days: controller.days,
                    platform: controller.platform,
                    postType: type.value,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${t(controller.platform ?? 'Semua platform')} · '
            '${controller.days} ${t('hari')}'
            '${data == null ? '' : ' · ${data.postCount} ${t('postingan')}'}',
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
          ),
          const SizedBox(height: 14),
          if (data == null)
            InsightsPlaceholder(controller: controller)
          else ...[
            for (final issue in data.issues) _IssueNotice(issue: issue),
            if (data.postCount == 0)
              const InsightsMessage(
                icon: Icons.insights_outlined,
                title: 'Belum ada postingan',
                message: 'Statistik muncul setelah ada postingan yang tayang dalam periode ini.',
              )
            else if (data.trackedCount == 0)
              InsightsMessage(
                icon: Icons.hourglass_empty_rounded,
                title: controller.refreshing
                    ? 'Mengambil data terbaru...'
                    : 'Statistik belum tersedia',
                message: 'Data dari platform biasanya baru muncul beberapa saat setelah postingan tayang.',
              )
            else
              ..._content(context, data),
          ],
        ],
      ),
    );
  }

  List<Widget> _content(BuildContext context, InsightsPerformance data) {
    final theme = Theme.of(context);
    String t(String value) => VibrLocalizations.text(context, value);
    final totals = data.totals;

    // Titik grafik; tanggal yang datanya tidak ada dilewati.
    List<({DateTime date, double value})> points(
      double? Function(PerformanceTotals totals) read,
    ) => [
      for (final day in data.series)
        if (read(day.totals) case final value?) (date: day.date, value: value),
    ];

    final metrics = [
      (
        title: 'Tayangan',
        caption: 'Total penayangan',
        value: totals.engagementRate == null ? '–' : formatCount(totals.views),
        percent: false,
        points: points(
          (day) => day.engagementRate == null ? null : day.views.toDouble(),
        ),
      ),
      (
        title: 'Interaksi',
        caption: 'Aksi pada konten',
        value: formatCount(totals.interactions),
        percent: false,
        points: points((day) => day.interactions.toDouble()),
      ),
      (
        title: 'Tingkat interaksi',
        caption: 'Interaksi ÷ tayangan',
        value: totals.engagementRate == null
            ? '–'
            : '${totals.engagementRate!.toStringAsFixed(1)}%',
        percent: true,
        points: points((day) => day.engagementRate),
      ),
      (
        title: 'Rata-rata jangkauan per unggahan',
        caption: 'Rata-rata akun / post',
        value: totals.avgReachPerPost == null
            ? '–'
            : formatCount(totals.avgReachPerPost!.round()),
        percent: false,
        points: points((day) => day.avgReachPerPost),
      ),
    ];

    return [
      for (var row = 0; row < metrics.length; row += 2) ...[
        Row(
          children: [
            for (var i = row; i < row + 2; i++) ...[
              if (i > row) const SizedBox(width: 12),
              MetricCard(
                value: metrics[i].value,
                label: t(metrics[i].title),
                caption: t(metrics[i].caption),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
      ],
      if (data.topPosts.isNotEmpty) ...[
        const SizedBox(height: 8),
        SectionHeading(
          title: t('Postingan dengan engagement tertinggi'),
          padding: const EdgeInsets.only(bottom: 10),
        ),
        for (final (index, post) in data.topPosts.indexed) ...[
          _TopEngagementPostTile(post: post, rank: index + 1),
          const SizedBox(height: 8),
        ],
      ],
      const SizedBox(height: 16),
      for (final metric in metrics)
        if (metric.points.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  t(metric.title),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                metric.value,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            t('Total sampai tanggal tersebut'),
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
          ),
          const SizedBox(height: 8),
          _chart(metric.points, percent: metric.percent),
          const SizedBox(height: 16),
        ],
    ];
  }

  Widget _chart(
    List<({DateTime date, double value})> points, {
    required bool percent,
  }) {
    final highest = points.map((point) => point.value).reduce(math.max);
    final top = highest <= 0 ? 1.0 : highest;
    String axis(double value) => percent
        ? '${value.toStringAsFixed(1)}%'
        : value == value.roundToDouble()
        ? formatCompact(value.round())
        : value.toStringAsFixed(1);
    // Paling banyak 6 label tanggal supaya tidak bertumpuk.
    final step = math.max(1, (points.length / 6).ceil());
    return LineChartCard(
      values: [for (final point in points) point.value],
      maxValue: top,
      axisLabels: [axis(top), axis(top / 2), '0'],
      xAxisLabels: [
        for (var i = 0; i < points.length; i += step)
          '${points[i].date.day}/${points[i].date.month}',
      ],
    );
  }
}

/// 17052 -> "17.052"
String formatCount(int value) => value.toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (match) => '.',
);

/// Label sumbu grafik yang pendek: 17052 -> "17K"
String formatCompact(int value) => switch (value) {
  >= 1000000 => '${(value / 1000000).toStringAsFixed(1)}M',
  >= 10000 => '${(value / 1000).round()}K',
  _ => formatCount(value),
};

class _IssueNotice extends StatelessWidget {
  const _IssueNotice({required this.issue});

  final InsightsIssue issue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 17,
            color: AppColors.amber,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              '${issue.accountName} (${issue.platform}): '
              '${VibrLocalizations.text(context, issue.explanation)}',
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopEngagementPostTile extends StatelessWidget {
  const _TopEngagementPostTile({required this.post, required this.rank});

  final TopEngagementPost post;
  final int rank;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall?.copyWith(fontSize: 11);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '#$rank',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  post.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SocialPlatformIcon(platform: post.platform, size: 13),
                    Text(post.platform, style: small),
                    Text(
                      '${formatCount(post.interactions)} '
                      '${VibrLocalizations.text(context, 'Interaksi')}',
                      style: small,
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (post.engagementRate != null) ...[
            const SizedBox(width: 8),
            Text(
              '${post.engagementRate!.toStringAsFixed(1)}%',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontSize: 15,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
