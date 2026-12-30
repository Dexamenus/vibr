import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_controller.dart';
import '../../shared/widgets/social_platform_icon.dart';
import '../insights/insights_repository.dart';
import 'post_insights_section.dart';

class PostDetailScreen extends StatelessWidget {
  const PostDetailScreen({
    super.key,
    required this.post,
    required this.controller,
    this.insightsRepository,
  });

  final SocialPost post;
  final AppController controller;
  final InsightsRepository? insightsRepository;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: VibrLocalizations.text(context, 'Kembali'),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      VibrLocalizations.text(context, 'Detail Postingan'),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final platform in post.targetPlatforms) ...[
                    SocialPlatformIcon(platform: platform, size: 15),
                    const SizedBox(width: 5),
                  ],
                  Expanded(
                    child: Text(
                      '${post.targetPlatforms.join(' · ')} · ${VibrLocalizations.text(context, post.format)}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: post.status.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      VibrLocalizations.text(context, post.status.label),
                      style: TextStyle(
                        color: post.status.color,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                DateFormat(
                  'd MMMM yyyy · HH.mm',
                  Localizations.localeOf(context).toString(),
                ).format(post.scheduledAt),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: _buildImage(post),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                post.caption,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface,
                  height: 1.5,
                ),
              ),
              if (post.isFromBackend) ...[
                if (post.status == PostStatus.published) ...[
                  const SizedBox(height: 20),
                  PostInsightsSection(
                    post: post,
                    repository: insightsRepository,
                  ),
                ],
              ] else ...[
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        VibrLocalizations.text(context, 'Performa'),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    Text(
                      VibrLocalizations.text(context, 'Analitik demo'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _MetricTile(
                        value: '312',
                        label: VibrLocalizations.text(context, 'Suka'),
                      ),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: _MetricTile(
                        value: '28',
                        label: VibrLocalizations.text(context, 'Komentar'),
                      ),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: _MetricTile(
                        value: '42',
                        label: VibrLocalizations.text(context, 'Dibagikan'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  VibrLocalizations.text(
                    context,
                    'Contoh analitik · Bukan data langsung dari platform',
                  ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                PostCommentsSection(post: post, controller: controller),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Widget _buildImage(SocialPost post) {
  if (post.imageBytes != null) {
    return Image.memory(
      post.imageBytes!,
      width: 250,
      height: 250,
      fit: BoxFit.cover,
    );
  }
  if (post.imageUrl != null && post.imageUrl!.isNotEmpty) {
    return Image.network(
      post.imageUrl!,
      width: 250,
      height: 250,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => const SizedBox(
        width: 250,
        height: 250,
        child: Center(child: Icon(Icons.broken_image_outlined, size: 48)),
      ),
    );
  }
  // Post tanpa foto (text-only) — tampilkan placeholder kosong, bukan asset mock.
  if (post.isFromBackend) {
    return Container(
      width: 250,
      height: 250,
      color: const Color(0x11FFFFFF),
      child: const Center(
        child: Icon(Icons.text_fields_rounded, size: 48, color: Color(0x66FFFFFF)),
      ),
    );
  }
  return Image.asset(
    'assets/img/Violet orbits artwork.png',
    width: 250,
    height: 250,
    fit: BoxFit.cover,
  );
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.65),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class PostCommentsSection extends StatefulWidget {
  const PostCommentsSection({
    super.key,
    required this.post,
    required this.controller,
  });

  final SocialPost post;
  final AppController controller;

  @override
  State<PostCommentsSection> createState() => _PostCommentsSectionState();
}

class _PostCommentsSectionState extends State<PostCommentsSection> {
  final _commentController = TextEditingController();

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  void _addComment() {
    final message = _commentController.text.trim();
    if (message.isEmpty) return;
    widget.controller.addPostComment(
      postId: widget.post.id,
      author: VibrLocalizations.text(context, 'Anda'),
      handle:
          '@${widget.controller.brandName.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '.')}',
      message: message,
    );
    _commentController.clear();
    FocusScope.of(context).unfocus();
    setState(() {});
  }

  Future<void> _replyToComment(PostComment comment) async {
    final message = await showDialog<String>(
      context: context,
      builder: (context) => const _PostCommentReplyDialog(),
    );
    if (message == null || !mounted) return;
    widget.controller.addPostCommentReply(
      commentId: comment.id,
      author: VibrLocalizations.text(context, 'Anda'),
      message: message,
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final comments = widget.controller.commentsForPost(widget.post.id);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${VibrLocalizations.text(context, 'Komentar pada postingan')} · ${comments.length}',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey('post-comment-field'),
          controller: _commentController,
          minLines: 1,
          maxLines: 3,
          textInputAction: TextInputAction.send,
          onSubmitted: (_) => _addComment(),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface,
          ),
          decoration: InputDecoration(
            hintText: VibrLocalizations.text(context, 'Tulis komentar...'),
            suffixIcon: IconButton(
              key: const ValueKey('add-post-comment'),
              tooltip: VibrLocalizations.text(context, 'Tambahkan komentar'),
              onPressed: _addComment,
              icon: Icon(
                Icons.send_rounded,
                color: theme.colorScheme.primary,
                size: 19,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (comments.isEmpty)
          Text(
            VibrLocalizations.text(
              context,
              'Belum ada komentar untuk postingan ini.',
            ),
            style: theme.textTheme.bodyMedium,
          )
        else
          for (final comment in comments) ...[
            _PostCommentCard(
              comment: comment,
              platforms: widget.post.targetPlatforms,
              replies: widget.controller.repliesForPostComment(comment.id),
              onReply: () => _replyToComment(comment),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

class _PostCommentReplyDialog extends StatefulWidget {
  const _PostCommentReplyDialog();

  @override
  State<_PostCommentReplyDialog> createState() =>
      _PostCommentReplyDialogState();
}

class _PostCommentReplyDialogState extends State<_PostCommentReplyDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(VibrLocalizations.text(context, 'Reply to comment')),
      content: SizedBox(
        width: 420,
        child: TextField(
          key: const ValueKey('reply-post-comment-field'),
          controller: _controller,
          autofocus: true,
          minLines: 2,
          maxLines: 5,
          onChanged: (_) => setState(() {}),
          style: theme.textTheme.bodyLarge,
          decoration: InputDecoration(
            hintText: VibrLocalizations.text(context, 'Write a reply...'),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(VibrLocalizations.text(context, 'Batal')),
        ),
        FilledButton(
          key: const ValueKey('send-post-comment-reply'),
          onPressed: _controller.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, _controller.text.trim()),
          child: Text(VibrLocalizations.text(context, 'Send reply')),
        ),
      ],
    );
  }
}

class _PostCommentCard extends StatelessWidget {
  const _PostCommentCard({
    required this.comment,
    required this.platforms,
    required this.replies,
    required this.onReply,
  });

  final PostComment comment;
  final List<String> platforms;
  final List<PostCommentReply> replies;
  final VoidCallback onReply;

  String get _initials {
    final names = comment.author.trim().split(RegExp(r'\s+'));
    if (names.isEmpty || names.first.isEmpty) return '?';
    return names.take(2).map((name) => name[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sentimentColor = switch (comment.sentiment) {
      CommentSentiment.positive => theme.colorScheme.tertiary,
      CommentSentiment.question => theme.colorScheme.secondary,
      CommentSentiment.negative ||
      CommentSentiment.spam => theme.colorScheme.error,
    };
    final handle =
        comment.handle ??
        '@${comment.author.toLowerCase().replaceAll(RegExp(r'\s+'), '.')}';

    return Container(
      key: ValueKey('post-comment-${comment.id}'),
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
                  _initials,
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
                      handle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final platform in platforms) ...[
                          SocialPlatformIcon(platform: platform, size: 12),
                          Text(
                            VibrLocalizations.text(context, platform),
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Text(
                DateFormat(
                  'd MMM · HH.mm',
                  Localizations.localeOf(context).toString(),
                ).format(comment.createdAt),
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            comment.message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface,
              fontSize: 14,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 8),
          DecoratedBox(
            decoration: BoxDecoration(
              color: sentimentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                VibrLocalizations.text(context, comment.sentiment.label),
                style: TextStyle(
                  color: sentimentColor,
                  fontSize: 10,
                  height: 1,
                ),
              ),
            ),
          ),
          for (final reply in replies) ...[
            const SizedBox(height: 9),
            Container(
              margin: const EdgeInsets.only(left: 14),
              padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.subdirectory_arrow_right_rounded,
                    size: 15,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          reply.author,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(reply.message, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                  Text(
                    DateFormat(
                      'HH.mm',
                      Localizations.localeOf(context).toString(),
                    ).format(reply.createdAt),
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 7),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: ValueKey('reply-post-comment-${comment.id}'),
              onPressed: onReply,
              style: TextButton.styleFrom(
                minimumSize: Size.zero,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                VibrLocalizations.text(
                  context,
                  replies.isEmpty ? 'Reply' : 'Reply again',
                ),
                style: TextStyle(
                  color: theme.colorScheme.primary,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
