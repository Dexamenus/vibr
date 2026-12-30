import 'package:flutter/material.dart';

import '../../../core/localization/vibr_localizations.dart';
import '../../../shared/widgets/section_heading.dart';
import '../../../shared/widgets/selectable_pill.dart';
import '../insights_controller.dart';
import '../insights_models.dart';
import '../widgets/comment_list.dart';
import '../widgets/insight_bottom_sheets.dart';
import '../widgets/insights_status.dart';

class CommentsTab extends StatefulWidget {
  final InsightsController controller;
  const CommentsTab({super.key, required this.controller});

  @override
  State<CommentsTab> createState() => _CommentsTabState();
}

class _CommentsTabState extends State<CommentsTab> {
  List<InsightsComment> get _comments => widget.controller.comments ?? const [];
  String? _commentPlatform;
  String _commentFilter = 'All';

  Future<void> _showCommentFilter() async {
    final platform = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) =>
          CommentPlatformSheet(initialPlatform: _commentPlatform),
    );
    if (platform != null && mounted) {
      setState(() => _commentPlatform = platform == 'All' ? null : platform);
    }
  }

  int _countFor(InsightsSentiment sentiment) => _comments
      .where(
        (comment) =>
            comment.sentiment == sentiment &&
            (_commentPlatform == null || comment.platform == _commentPlatform),
      )
      .length;

  @override
  Widget build(BuildContext context) {
    final visibleComments = _comments.where((comment) {
      final sentimentMatches = switch (_commentFilter) {
        'Positive' => comment.sentiment == InsightsSentiment.positive,
        'Questions' => comment.sentiment == InsightsSentiment.question,
        'Negative' => comment.sentiment == InsightsSentiment.negative,
        'Neutral' => comment.sentiment == InsightsSentiment.neutral,
        _ => true,
      };
      return sentimentMatches &&
          (_commentPlatform == null || comment.platform == _commentPlatform);
    }).toList();
    final count = _comments
        .where(
          (comment) =>
              _commentPlatform == null || comment.platform == _commentPlatform,
        )
        .length;

    return RefreshIndicator(
      onRefresh: widget.controller.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 110),
        children: [
          SectionHeading(
            title: VibrLocalizations.text(context, 'Komentar'),
            padding: const EdgeInsets.only(bottom: 16),
            trailing: FilterButton(onTap: _showCommentFilter),
          ),
          Wrap(
            spacing: 7,
            runSpacing: 0,
            children: [
              _CommentFilterChip(
                label: VibrLocalizations.text(context, 'Semua'),
                count: count,
                selected: _commentFilter == 'All',
                onTap: () => setState(() => _commentFilter = 'All'),
              ),
              _CommentFilterChip(
                label: VibrLocalizations.text(context, 'Positif'),
                count: _countFor(InsightsSentiment.positive),
                selected: _commentFilter == 'Positive',
                onTap: () => setState(() => _commentFilter = 'Positive'),
              ),
              _CommentFilterChip(
                label: VibrLocalizations.text(context, 'Pertanyaan'),
                count: _countFor(InsightsSentiment.question),
                selected: _commentFilter == 'Questions',
                onTap: () => setState(() => _commentFilter = 'Questions'),
              ),
              _CommentFilterChip(
                label: VibrLocalizations.text(context, 'Negatif'),
                count: _countFor(InsightsSentiment.negative),
                selected: _commentFilter == 'Negative',
                onTap: () => setState(() => _commentFilter = 'Negative'),
              ),
              _CommentFilterChip(
                label: VibrLocalizations.text(context, 'Netral'),
                count: _countFor(InsightsSentiment.neutral),
                selected: _commentFilter == 'Neutral',
                onTap: () => setState(() => _commentFilter = 'Neutral'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (widget.controller.comments == null)
            InsightsPlaceholder(controller: widget.controller)
          else if (visibleComments.isEmpty)
            const InsightsMessage(
              icon: Icons.chat_bubble_outline_rounded,
              title: 'Belum ada komentar',
              message: 'Komentar baru akan muncul di sini.',
            )
          else ...[
            SectionHeading(
              title: VibrLocalizations.text(context, 'Komentar terbaru'),
              actionLabel:
                  '${VibrLocalizations.text(context, 'Menampilkan')} ${visibleComments.length} ${VibrLocalizations.text(context, 'dari')} $count',
              padding: const EdgeInsets.only(top: 2, bottom: 10),
            ),
            CommentList(
              comments: visibleComments,
              onToggleResolved: widget.controller.toggleResolved,
              onReply: widget.controller.reply,
            ),
          ],
        ],
      ),
    );
  }
}

class _CommentFilterChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _CommentFilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SelectablePill(
      label: label,
      count: count,
      selected: selected,
      onTap: onTap,
    );
  }
}
