import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/models/app_models.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/social_platform_icon.dart';

enum SchedulePostAction { details, edit, delete }

Widget postThumbnail(SocialPost post) {
  if (post.imageBytes != null) {
    return Image.memory(post.imageBytes!, fit: BoxFit.cover);
  }
  if (post.imageUrl != null && post.imageUrl!.isNotEmpty) {
    return Image.network(
      post.imageUrl!,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => const ColoredBox(
        color: Color(0x11FFFFFF),
        child: Icon(Icons.broken_image_outlined),
      ),
    );
  }
  if (post.isFromBackend) {
    return const ColoredBox(
      color: Color(0x11FFFFFF),
      child: Icon(Icons.text_fields_rounded, size: 20, color: Color(0x66FFFFFF)),
    );
  }
  return Image.asset('assets/img/Violet orbits artwork.png', fit: BoxFit.cover);
}

class SchedulePostTile extends StatelessWidget {
  const SchedulePostTile({
    super.key,
    required this.post,
    required this.onTap,
    required this.onMenuAction,
    this.showMenu = true,
  });

  final SocialPost post;
  final VoidCallback onTap;
  final ValueChanged<SchedulePostAction> onMenuAction;
  final bool showMenu;

  @override
  Widget build(BuildContext context) {
    final statusColor = post.status == PostStatus.failed
        ? post.status.color
        : AppColors.teal;
    return Material(
      key: ValueKey('schedule-post-${post.id}'),
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.65),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 54,
                height: 54,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: postThumbnail(post),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        for (final platform in post.targetPlatforms) ...[
                          SocialPlatformIcon(platform: platform, size: 13),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: Text(
                            post.targetPlatforms.join(' · '),
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontSize: 10,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            VibrLocalizations.text(context, post.status.label),
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 8,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      post.caption,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      DateFormat(
                        'HH.mm',
                        Localizations.localeOf(context).toString(),
                      ).format(post.scheduledAt),
                      style: TextStyle(
                        color: AppColors.accent,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (showMenu)
                PopupMenuButton<SchedulePostAction>(
                  key: ValueKey('post-options-${post.id}'),
                  tooltip: VibrLocalizations.text(context, 'Opsi postingan'),
                  onSelected: onMenuAction,
                  icon: Icon(
                    Icons.more_horiz_rounded,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    size: 19,
                  ),
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: SchedulePostAction.details,
                      child: Text(
                        VibrLocalizations.text(
                          context,
                          'Lihat detail postingan',
                        ),
                      ),
                    ),
                    // Yang sudah tayang di platform tidak bisa diubah dari sini.
                    if (!post.isFromBackend ||
                        post.status != PostStatus.published) ...[
                      PopupMenuItem(
                        value: SchedulePostAction.edit,
                        child: Text(
                          VibrLocalizations.text(context, 'Edit postingan'),
                        ),
                      ),
                      PopupMenuItem(
                        value: SchedulePostAction.delete,
                        child: Text(
                          VibrLocalizations.text(context, 'Hapus postingan'),
                        ),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
