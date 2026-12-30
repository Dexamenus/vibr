import 'package:flutter/material.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/models/app_models.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/user_error_message.dart';
import '../insights/insights_models.dart';
import '../insights/insights_repository.dart';
import '../insights/tabs/overview_tab.dart' show formatCount;
import '../insights/widgets/comment_list.dart';
import '../insights/widgets/insights_status.dart';

/// Statistik dan komentar asli satu postingan yang sudah tayang: tampilkan data
/// yang tersimpan di server dulu, lalu perbarui dari platform.
class PostInsightsSection extends StatefulWidget {
  const PostInsightsSection({super.key, required this.post, this.repository});

  final SocialPost post;
  final InsightsRepository? repository;

  @override
  State<PostInsightsSection> createState() => _PostInsightsSectionState();
}

class _PostInsightsSectionState extends State<PostInsightsSection> {
  late final _repository = widget.repository ?? InsightsRepository();

  PostStatistics? _statistics;
  List<InsightsComment>? _comments; // null = belum pernah termuat
  List<InsightsIssue> _issues = const [];
  String? _error;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    if (widget.post.publishedPostId != null) _refresh();
  }

  @override
  void dispose() {
    if (widget.repository == null) _repository.close();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() {
      _refreshing = true;
      _error = null;
    });
    try {
      await _load();
      if (!mounted) return;
      try {
        final issues = await _repository.sync();
        if (!mounted) return;
        _issues = [
          for (final issue in issues)
            if (widget.post.targetPlatforms.contains(issue.platform)) issue,
        ];
        await _load();
      } on ApiException {
        // Data tersimpan sudah tampil; pembaruan dicoba lagi lain kali.
      }
    } catch (error) {
      _error = formatUserError(error, fallback: 'Statistik belum bisa dimuat.');
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _load() async {
    final id = widget.post.publishedPostId!;
    PostStatistics? statistics;
    var comments = const <InsightsComment>[];
    // Future.wait meneruskan ApiException apa adanya.
    await Future.wait([
      _repository.postStatistics(id).then((value) => statistics = value),
      _repository
          .comments(publishedPostId: id)
          .then((value) => comments = value),
    ]);
    if (!mounted) return;
    setState(() {
      _statistics = statistics;
      _comments = comments;
    });
  }

  Future<void> _toggleResolved(InsightsComment comment) async {
    final resolved = !comment.isResolved;
    await _repository.setResolved(comment.id, resolved);
    _replace(comment.id, (item) => item.copyWith(isResolved: resolved));
  }

  Future<void> _reply(InsightsComment comment, String text) async {
    await _repository.reply(comment.id, text);
    _replace(
      comment.id,
      (item) => item.copyWith(isResolved: true, reply: text),
    );
  }

  void _replace(
    String id,
    InsightsComment Function(InsightsComment item) change,
  ) {
    if (!mounted) return;
    setState(() {
      _comments = [
        for (final item in _comments ?? const <InsightsComment>[])
          item.id == id ? change(item) : item,
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String t(String value) => VibrLocalizations.text(context, value);
    final comments = _comments;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(t('Performa'), style: theme.textTheme.titleMedium),
            ),
            if (_refreshing && comments != null)
              Text(
                t('Mengambil data terbaru...'),
                style: theme.textTheme.bodySmall,
              )
            else if (comments != null)
              IconButton(
                key: const ValueKey('refresh-post-insights'),
                tooltip: t('Perbarui statistik'),
                onPressed: _refresh,
                icon: const Icon(Icons.refresh_rounded, size: 20),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (widget.post.publishedPostId == null)
          const _StatisticsUnavailable()
        else if (comments == null)
          if (_error case final error?)
            InsightsMessage(
              icon: Icons.cloud_off_rounded,
              title: 'Statistik belum bisa dimuat',
              message: error,
              onRetry: _refresh,
            )
          else
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
        else ...[
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(t(error), style: theme.textTheme.bodySmall),
            ),
          for (final issue in _issues) InsightsIssueNotice(issue: issue),
          if (_statistics case final statistics?)
            _StatisticsGrid(
              statistics: statistics,
              platform: widget.post.platform,
            )
          else
            const _StatisticsUnavailable(),
          const SizedBox(height: 20),
          Text(
            '${t('Komentar pada postingan')} · ${comments.length}',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          if (comments.isEmpty)
            Text(
              t('Belum ada komentar untuk postingan ini.'),
              style: theme.textTheme.bodyMedium,
            )
          else
            CommentList(
              comments: comments,
              onToggleResolved: _toggleResolved,
              onReply: _reply,
            ),
        ],
      ],
    );
  }
}

class _StatisticsUnavailable extends StatelessWidget {
  const _StatisticsUnavailable();

  @override
  Widget build(BuildContext context) => const InsightsMessage(
    icon: Icons.hourglass_empty_rounded,
    title: 'Statistik belum tersedia',
    message: 'Data dari platform biasanya baru muncul beberapa saat setelah postingan tayang.',
  );
}

class _StatisticsGrid extends StatelessWidget {
  const _StatisticsGrid({required this.statistics, required this.platform});

  final PostStatistics statistics;
  final String platform;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Tayangan dan jangkauan 0 berarti platform belum memberikan angkanya.
    String orDash(int value) => value == 0 ? '–' : formatCount(value);
    final tiles = [
      (label: 'Tayangan', value: orDash(statistics.views)),
      // Threads tidak menyediakan jangkauan; simpanan hanya ada di Instagram.
      if (platform != 'Threads')
        (label: 'Jangkauan', value: orDash(statistics.reach)),
      (label: 'Suka', value: formatCount(statistics.likes)),
      (label: 'Komentar', value: formatCount(statistics.comments)),
      (label: 'Dibagikan', value: formatCount(statistics.shares)),
      if (platform == 'Instagram')
        (label: 'Disimpan', value: formatCount(statistics.saves)),
    ];
    return LayoutBuilder(
      builder: (context, constraints) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final tile in tiles)
            Container(
              key: ValueKey('post-stat-${tile.label}'),
              width: ((constraints.maxWidth - 16) / 3).floorToDouble(),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: theme.dividerColor.withValues(alpha: 0.65),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(tile.value, style: theme.textTheme.titleLarge),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    VibrLocalizations.text(context, tile.label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
