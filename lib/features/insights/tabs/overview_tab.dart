import 'package:flutter/material.dart';

import '../../../core/localization/vibr_localizations.dart';
import '../../../shared/widgets/line_chart_card.dart';
import '../../../shared/widgets/metric_card.dart';
import '../../../shared/widgets/section_heading.dart';
import '../../../shared/widgets/selectable_pill.dart';
import '../../../shared/widgets/social_platform_icon.dart';
import '../insights_demo_data.dart';
import '../insights_models.dart';
import '../widgets/insight_bottom_sheets.dart'; // import file bottom sheet

class OverviewTab extends StatefulWidget {
  const OverviewTab({super.key});

  @override
  State<OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<OverviewTab> {
  int _periodDays = 7;
  String _platform = 'Instagram';
  String _contentType = 'Reels';

  Future<void> _showAnalyticsFilter() async {
    final result = await showModalBottomSheet<({int days, String platform})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => AnalyticsFilterSheet(
        initialDays: _periodDays,
        initialPlatform: _platform,
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _periodDays = result.days;
        _platform = result.platform;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = (String value) => VibrLocalizations.text(context, value);
    final metrics = InsightsDemoData.metrics(
      periodDays: _periodDays,
      platform: _platform,
      contentType: _contentType,
    );
    final topPosts = InsightsDemoData.topPosts(
      platform: _platform,
      contentType: _contentType,
      periodDays: _periodDays,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      children: [
        SectionHeading(
          title: t('Kinerja konten'),
          padding: const EdgeInsets.only(bottom: 16),
          trailing: FilterButton(onTap: _showAnalyticsFilter),
        ),
        Text(
          t('Tipe konten'),
          style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13),
        ),
        const SizedBox(height: 9),
        Row(
          children: [
            SelectablePill(
              label: 'Reels',
              selected: _contentType == 'Reels',
              onTap: () => setState(() => _contentType = 'Reels'),
            ),
            const SizedBox(width: 8),
            SelectablePill(
              label: 'Post',
              selected: _contentType == 'Post',
              onTap: () => setState(() => _contentType = 'Post'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                '${t('Contoh analitik')} · $_platform',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'WIB',
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _MetricGrid(metrics: metrics),
        const SizedBox(height: 20),
        SectionHeading(
          title: t('Postingan dengan engagement tertinggi'),
          padding: const EdgeInsets.only(bottom: 10),
        ),
        for (var index = 0; index < topPosts.length; index++) ...[
          _TopEngagementPostTile(post: topPosts[index], rank: index + 1),
          const SizedBox(height: 8),
        ],
        const SizedBox(height: 16),
        for (final metric in metrics) ...[
          _MetricHeading(metric: metric),
          const SizedBox(height: 8),
          Text(
            '20–26 Jun 2026 · ${t(metric.description)}',
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
          ),
          const SizedBox(height: 8),
          LineChartCard(
            values: metric.points,
            axisLabels: metric.axisLabels
                .map((label) => label.replaceAll('rb', t('rb')))
                .toList(),
            xAxisLabels: const ['20', '21', '22', '23', '24', '25', '26'],
          ),
          const SizedBox(height: 16),
        ],
      ],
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
    String translate(String value) => VibrLocalizations.text(context, value);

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
                  translate(post.title),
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
                    Text(
                      translate(post.platform),
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                    ),
                    Text(
                      '${post.interactions} ${translate('Interaksi')}',
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${post.engagementRate.toStringAsFixed(1)}%',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.primary,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricGrid extends StatelessWidget {
  final List<AnalyticsMetric> metrics;
  const _MetricGrid({required this.metrics});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            MetricCard(
              value: metrics[0].value,
              label: VibrLocalizations.text(context, metrics[0].title),
              caption: VibrLocalizations.text(context, 'Total penayangan'),
            ),
            const SizedBox(width: 12),
            MetricCard(
              value: metrics[1].value,
              label: VibrLocalizations.text(context, metrics[1].title),
              caption: VibrLocalizations.text(context, 'Aksi pada konten'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            MetricCard(
              value: metrics[2].value,
              label: VibrLocalizations.text(context, metrics[2].title),
              caption: VibrLocalizations.text(context, 'Interaksi ÷ tayangan'),
            ),
            const SizedBox(width: 12),
            MetricCard(
              value: metrics[3].value,
              label: VibrLocalizations.text(context, metrics[3].title),
              caption: VibrLocalizations.text(context, 'Rata-rata akun / post'),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricHeading extends StatelessWidget {
  final AnalyticsMetric metric;
  const _MetricHeading({required this.metric});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            VibrLocalizations.text(context, metric.title),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
        Text(
          metric.value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
