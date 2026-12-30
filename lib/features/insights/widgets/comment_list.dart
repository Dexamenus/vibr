import 'package:flutter/material.dart';

import '../../../core/localization/vibr_localizations.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/primary_button.dart';
import '../../../shared/widgets/social_platform_icon.dart';
import '../../../shared/widgets/top_toast.dart';
import '../insights_models.dart';

/// Daftar komentar dengan aksi balas dan tandai selesai.
/// Dipakai di tab Komentar dan di detail postingan.
class CommentList extends StatefulWidget {
  const CommentList({
    super.key,
    required this.comments,
    required this.onToggleResolved,
    required this.onReply,
  });

  final List<InsightsComment> comments;
  final Future<void> Function(InsightsComment comment) onToggleResolved;
  final Future<void> Function(InsightsComment comment, String text) onReply;

  @override
  State<CommentList> createState() => _CommentListState();
}

class _CommentListState extends State<CommentList> {
  final _busy = <String>{};

  // Menjalankan aksi ke server; selama itu tombol komentar tersebut nonaktif.
  Future<bool> _run(String id, Future<void> Function() action) async {
    if (!_busy.add(id)) return false;
    setState(() {});
    String? failure;
    try {
      await action();
    } on ApiException catch (error) {
      failure = error.message;
    } catch (_) {
      failure = 'Terjadi kendala. Coba lagi.';
    }
    if (!mounted) return false;
    setState(() => _busy.remove(id));
    if (failure != null) {
      showTopToast(
        context,
        title: 'Gagal',
        message: failure,
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
    }
    return failure == null;
  }

  Future<void> _showReplyDialog(InsightsComment comment) async {
    var draft = '';
    final reply = await showDialog<String>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
            actionsPadding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            title: Text(
              '${VibrLocalizations.text(context, 'Reply to')} ${comment.handle}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      border: Border.all(color: theme.dividerColor),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${VibrLocalizations.text(context, 'Postingan asal')}'
                          ' · ${comment.platform}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(comment.postTitle),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    maxLines: 3,
                    minLines: 3,
                    onChanged: (value) => setDialogState(() => draft = value),
                    style: theme.textTheme.bodyLarge,
                    decoration: InputDecoration(
                      hintText: VibrLocalizations.text(
                        context,
                        'Write a reply...',
                      ),
                      filled: true,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  VibrLocalizations.text(context, 'Cancel'),
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
              SizedBox(
                width: 142,
                child: PrimaryButton(
                  label: VibrLocalizations.text(context, 'Send reply'),
                  icon: Icons.send_rounded,
                  onPressed: draft.trim().isEmpty
                      ? null
                      : () => Navigator.pop(context, draft.trim()),
                ),
              ),
            ],
          ),
        );
      },
    );
    if (reply == null || !mounted) return;
    final sent = await _run(
      comment.id,
      () => widget.onReply(comment, reply),
    );
    if (sent && mounted) {
      showTopToast(context, message: 'Balasan terkirim.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final comment in widget.comments)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _CommentCard(
              comment: comment,
              onToggleResolved: _busy.contains(comment.id)
                  ? null
                  : () => _run(
                      comment.id,
                      () => widget.onToggleResolved(comment),
                    ),
              onReply: _busy.contains(comment.id)
                  ? null
                  : () => _showReplyDialog(comment),
            ),
          ),
      ],
    );
  }
}

class _CommentCard extends StatelessWidget {
  final InsightsComment comment;
  final VoidCallback? onToggleResolved;
  final VoidCallback? onReply;

  const _CommentCard({
    required this.comment,
    required this.onToggleResolved,
    required this.onReply,
  });

  String _timeLabel(BuildContext context) {
    String t(String value) => VibrLocalizations.text(context, value);
    final age = DateTime.now().difference(comment.commentedAt);
    if (age.inMinutes < 1) return t('Baru saja');
    if (age.inHours < 1) return '${age.inMinutes} ${t('menit')}';
    if (age.inDays < 1) return '${age.inHours} ${t('jam')}';
    return '${age.inDays} ${t('hari')}';
  }

  Widget _tag(BuildContext context, String label, Color color) {
    final background = color.withValues(alpha: 0.12);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          VibrLocalizations.text(context, label),
          style: TextStyle(color: color, fontSize: 10, height: 1),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reply = comment.reply;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
                child: Text(
                  comment.initials,
                  style: TextStyle(
                    color: theme.colorScheme.onSurface,
                    fontSize: 10,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      comment.handle,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Row(
                      children: [
                        SocialPlatformIcon(
                          platform: comment.platform,
                          size: 12,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          comment.platform,
                          style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Text(
                _timeLabel(context),
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            comment.isMedia
                ? VibrLocalizations.text(context, comment.message)
                : comment.message,
            style: TextStyle(
              fontSize: 14,
              height: 1.55,
              fontStyle: comment.isMedia ? FontStyle.italic : null,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 5,
            children: [
              _tag(context, comment.sentimentLabel, comment.sentimentColor),
            ],
          ),
          if (reply != null) ...[
            const SizedBox(height: 9),
            Text(
              '${VibrLocalizations.text(context, 'You replied:')} $reply',
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
            ),
          ],
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: onToggleResolved,
                  child: Row(
                    children: [
                      Icon(
                        comment.isResolved
                            ? Icons.check_circle_outline_rounded
                            : Icons.check_rounded,
                        size: 15,
                        color: comment.isResolved
                            ? AppColors.teal
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        VibrLocalizations.text(
                          context,
                          comment.isResolved ? 'Resolved' : 'Mark as resolved',
                        ),
                        style: TextStyle(
                          color: comment.isResolved
                              ? AppColors.teal
                              : theme.colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              TextButton(
                onPressed: onReply,
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  VibrLocalizations.text(
                    context,
                    reply == null ? 'Reply' : 'Reply again',
                  ),
                  style: TextStyle(
                    color: theme.colorScheme.primary,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
