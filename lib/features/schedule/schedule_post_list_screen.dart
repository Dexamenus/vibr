import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/primary_button.dart';
import 'schedule_post_tile.dart';

class SchedulePostListScreen extends StatefulWidget {
  const SchedulePostListScreen({
    super.key,
    required this.controller,
    required this.onPostTap,
    required this.onPostEdit,
    required this.onCreate,
    this.initialDate,
  });

  final AppController controller;
  final ValueChanged<SocialPost> onPostTap;
  final ValueChanged<SocialPost> onPostEdit;
  final VoidCallback onCreate;
  final DateTime? initialDate;

  @override
  State<SchedulePostListScreen> createState() => _SchedulePostListScreenState();
}

class _SchedulePostListScreenState extends State<SchedulePostListScreen> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    // Sync real schedules dari backend; controller notifyListeners trigger rebuild.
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

  List<SocialPost> get _scheduledPosts => widget.controller.posts.where((post) {
    if (post.status != PostStatus.scheduled) return false;
    final date = widget.initialDate;
    return date == null || DateUtils.isSameDay(post.scheduledAt, date);
  }).toList();

  Future<void> _handlePostAction(
    SocialPost post,
    SchedulePostAction action,
  ) async {
    switch (action) {
      case SchedulePostAction.details:
        widget.onPostTap(post);
      case SchedulePostAction.edit:
        widget.onPostEdit(post);
        Navigator.of(context).pop();
      case SchedulePostAction.delete:
        final shouldDelete = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(VibrLocalizations.text(context, 'Hapus postingan?')),
            content: Text(
              VibrLocalizations.text(
                context,
                'Postingan ini akan dihapus dari jadwal.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(VibrLocalizations.text(context, 'Batal')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(
                  VibrLocalizations.text(context, 'Hapus'),
                  style: TextStyle(color: AppColors.red),
                ),
              ),
            ],
          ),
        );
        if (shouldDelete == true) {
          widget.controller.deletePost(post.id);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final posts = _scheduledPosts;
    final date = widget.initialDate;
    final title = date == null
        ? VibrLocalizations.text(context, 'Postingan Terjadwal')
        : '${VibrLocalizations.text(context, 'Jadwal')} ${DateFormat('d MMMM yyyy', Localizations.localeOf(context).toString()).format(date)}';

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding = constraints.maxWidth < 420 ? 16.0 : 24.0;
            return Center(
              child: SizedBox(
                width: constraints.maxWidth.clamp(0, 900).toDouble(),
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
                                tooltip: VibrLocalizations.text(
                                  context,
                                  'Kembali',
                                ),
                                onPressed: () => Navigator.maybePop(context),
                                icon: const Icon(Icons.arrow_back_rounded),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              ),
                              Text(
                                '${posts.length}',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            date == null
                                ? VibrLocalizations.text(
                                    context,
                                    'Semua postingan yang menunggu untuk dipublikasikan.',
                                  )
                                : VibrLocalizations.text(
                                    context,
                                    'Postingan yang dijadwalkan pada tanggal ini.',
                                  ),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 20),
                          if (posts.isEmpty)
                            _EmptyScheduleList(onCreate: widget.onCreate)
                          else
                            for (final post in posts) ...[
                              SchedulePostTile(
                                post: post,
                                onTap: () => widget.onPostTap(post),
                                onMenuAction: (action) =>
                                    _handlePostAction(post, action),
                              ),
                              const SizedBox(height: 12),
                            ],
                        ]),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _EmptyScheduleList extends StatelessWidget {
  const _EmptyScheduleList({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        children: [
          Icon(
            Icons.event_available_outlined,
            size: 36,
            color: AppColors.accent,
          ),
          const SizedBox(height: 12),
          Text(
            VibrLocalizations.text(context, 'Belum ada postingan terjadwal'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            VibrLocalizations.text(
              context,
              'Buat postingan dan tentukan waktu publikasinya.',
            ),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: VibrLocalizations.text(context, 'Buat postingan'),
            onPressed: () {
              Navigator.of(context).pop();
              onCreate();
            },
          ),
        ],
      ),
    );
  }
}
