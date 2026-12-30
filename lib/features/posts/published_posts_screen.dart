import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_controller.dart';
import '../../shared/widgets/social_platform_icon.dart';
import '../schedule/schedule_post_tile.dart';

class PublishedPostsScreen extends StatefulWidget {
  const PublishedPostsScreen({
    super.key,
    required this.controller,
    required this.onPostTap,
    required this.onPostEdit,
  });

  final AppController controller;
  final ValueChanged<SocialPost> onPostTap;
  final ValueChanged<SocialPost> onPostEdit;

  @override
  State<PublishedPostsScreen> createState() => _PublishedPostsScreenState();
}

class _PublishedPostsScreenState extends State<PublishedPostsScreen> {
  String? _selectedPlatform;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    widget.controller.syncFromBackend();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    // Beri toleransi 1 menit untuk selisih kecil jam server vs perangkat
    // saat posting baru saja diterbitkan.
    final posts = widget.controller.publishedPostsBetween(
      now.subtract(const Duration(days: 7)),
      now.add(const Duration(minutes: 1)),
      platform: _selectedPlatform,
    );
    final horizontalPadding = MediaQuery.sizeOf(context).width < 420
        ? 16.0
        : 24.0;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: SizedBox(
            width: MediaQuery.sizeOf(context).width.clamp(0, 900).toDouble(),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    12,
                    horizontalPadding,
                    24,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      Row(
                        children: [
                          IconButton(
                            tooltip: VibrLocalizations.text(context, 'Kembali'),
                            onPressed: () => Navigator.maybePop(context),
                            icon: const Icon(Icons.arrow_back_rounded),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              VibrLocalizations.text(
                                context,
                                'Postingan dipublikasikan',
                              ),
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          Text(
                            key: const ValueKey('published-post-count'),
                            '${posts.length}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        VibrLocalizations.text(
                          context,
                          'Postingan dipublikasikan dalam 7 hari terakhir',
                        ),
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 18),
                      Text(
                        VibrLocalizations.text(context, 'Filter platform'),
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _platformFilterChip(
                            context,
                            label: 'Semua platform',
                            value: null,
                          ),
                          _platformFilterChip(
                            context,
                            label: 'Instagram',
                            value: 'Instagram',
                          ),
                          _platformFilterChip(
                            context,
                            label: 'Facebook',
                            value: 'Facebook',
                          ),
                          _platformFilterChip(
                            context,
                            label: 'Threads',
                            value: 'Threads',
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (posts.isEmpty)
                        const _EmptyPublishedPosts()
                      else
                        for (final post in posts) ...[
                          _PublishedPostTile(
                            post: post,
                            commentCount: post.isFromBackend
                                ? post.commentCount
                                : widget.controller
                                      .commentsForPost(post.id)
                                      .length,
                            onTap: () => widget.onPostTap(post),
                            onEdit: () {
                              Navigator.of(context).pop();
                              widget.onPostEdit(post);
                            },
                          ),
                          const SizedBox(height: 10),
                        ],
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _platformFilterChip(
    BuildContext context, {
    required String label,
    required String? value,
  }) {
    final theme = Theme.of(context);
    final selected = _selectedPlatform == value;
    return ChoiceChip(
      key: ValueKey('published-filter-${value ?? 'all'}'),
      label: Text(VibrLocalizations.text(context, label)),
      selected: selected,
      onSelected: (_) => setState(() => _selectedPlatform = value),
      showCheckmark: false,
      backgroundColor: theme.colorScheme.surface,
      selectedColor: theme.colorScheme.primary,
      side: BorderSide(
        color: selected ? theme.colorScheme.primary : theme.dividerColor,
      ),
      labelStyle: TextStyle(
        color: selected
            ? theme.colorScheme.onPrimary
            : theme.colorScheme.onSurface,
        fontSize: 12,
      ),
    );
  }
}

class _PublishedPostTile extends StatelessWidget {
  const _PublishedPostTile({
    required this.post,
    required this.commentCount,
    required this.onTap,
    required this.onEdit,
  });

  final SocialPost post;
  final int? commentCount; // null = statistik belum ada
  final VoidCallback onTap;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: ValueKey('published-post-${post.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: SizedBox.square(
                  dimension: 58,
                  child: postThumbnail(post),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post.caption,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final platform in post.targetPlatforms) ...[
                          SocialPlatformIcon(platform: platform, size: 14),
                          Text(
                            VibrLocalizations.text(context, platform),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                        Text(
                          DateFormat(
                            'd MMM · HH.mm',
                            Localizations.localeOf(context).toString(),
                          ).format(post.scheduledAt),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                children: [
                  Icon(
                    Icons.mode_comment_outlined,
                    size: 16,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 3),
                  Text('${commentCount ?? '–'}', style: theme.textTheme.labelSmall),
                ],
              ),
              const SizedBox(width: 4),
              if (!post.isFromBackend)
              PopupMenuButton<String>(
                key: ValueKey('published-post-options-${post.id}'),
                tooltip: VibrLocalizations.text(context, 'Opsi postingan'),
                onSelected: (_) => onEdit(),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'edit',
                    child: Text(
                      VibrLocalizations.text(context, 'Edit postingan'),
                    ),
                  ),
                ],
                icon: Icon(
                  Icons.more_vert_rounded,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyPublishedPosts extends StatelessWidget {
  const _EmptyPublishedPosts();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Text(
        VibrLocalizations.text(
          context,
          'Tidak ada postingan dalam periode ini.',
        ),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium,
      ),
    );
  }
}
