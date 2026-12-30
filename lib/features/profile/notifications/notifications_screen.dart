import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/vibr_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../../shared/widgets/top_toast.dart';
import '../../notifications/notification_center_controller.dart';
import '../../notifications/notification_repository.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, this.controller});

  final NotificationCenterController? controller;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final NotificationCenterController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
      _controller.refresh(emitAlertsForNew: false, showLoading: true);
    } else {
      _controller = NotificationCenterController();
      _ownsController = true;
      _controller.init();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  Future<void> _onTogglePublishingAlerts(bool value) async {
    await _controller.setPublishingAlertsEnabled(value);
    if (!mounted) return;
    showTopToast(
      context,
      message: value
          ? 'Peringatan publikasi diaktifkan.'
          : 'Peringatan publikasi dimatikan.',
    );
  }

  Future<void> _onRequestPermission() async {
    final granted = await _controller.requestDevicePermission();
    if (!mounted) return;
    showTopToast(
      context,
      message: granted == true
          ? 'Izin notifikasi perangkat aktif.'
          : 'Aktifkan izin notifikasi di pengaturan perangkat Anda.',
      icon: granted == true
          ? Icons.check_circle_outline_rounded
          : Icons.notifications_off_outlined,
      iconColor: granted == true ? AppColors.teal : AppColors.amber,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = (String value) => VibrLocalizations.text(context, value);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        titleSpacing: 0,
        leading: IconButton(
          tooltip: t('Kembali'),
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(t('Notifikasi')),
        actions: [
          IconButton(
            key: const ValueKey('refresh-notifications'),
            tooltip: t('Muat ulang'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () =>
                _controller.refresh(emitAlertsForNew: false, showLoading: true),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final publishingItems = _controller.publishingItems;
          final hasUnread = publishingItems.any((item) => !item.isRead);

          return LayoutBuilder(
            builder: (context, constraints) => Center(
              child: SizedBox(
                width: constraints.maxWidth.clamp(0, 720).toDouble(),
                child: RefreshIndicator(
                  color: AppColors.accent,
                  onRefresh: () => _controller.refresh(
                    emitAlertsForNew: false,
                    showLoading: false,
                  ),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.symmetric(
                      horizontal: constraints.maxWidth < 420 ? 16 : 24,
                      vertical: 8,
                    ),
                    children: [
                      Text(
                        t('Pilih pembaruan apa yang ingin Anda terima.'),
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        t('Peringatan aktivitas'),
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      SurfaceCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            _NotificationToggle(
                              switchKey: const ValueKey(
                                'toggle-publishing-alerts',
                              ),
                              icon: Icons.notifications_none_outlined,
                              title: t('Peringatan publikasi'),
                              subtitle: t(
                                'Dapatkan pembaruan tentang aktivitas publikasi agar Anda dapat memantau postingan Anda.',
                              ),
                              value: _controller.publishingAlertsEnabled,
                              onChanged: _onTogglePublishingAlerts,
                            ),
                            Divider(
                              height: 1,
                              color: theme.dividerColor.withValues(alpha: 0.5),
                              indent: 16,
                              endIndent: 16,
                            ),
                            _NotificationToggle(
                              switchKey: const ValueKey(
                                'toggle-comment-alerts',
                              ),
                              icon: Icons.chat_bubble_outline_rounded,
                              title: t('Peringatan komentar'),
                              subtitle: t(
                                'Dapatkan notifikasi tentang komentar baru di akun yang terhubung.',
                              ),
                              value: _controller.commentAlertsEnabled,
                              onChanged: _controller.setCommentAlertsEnabled,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      _DevicePermissionCard(
                        supportsNative: _controller.supportsNativeNotifications,
                        granted: _controller.devicePermissionGranted,
                        onRequestPermission: _onRequestPermission,
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              t('Riwayat peringatan publikasi'),
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          if (hasUnread)
                            TextButton(
                              key: const ValueKey('mark-all-notifications-read'),
                              onPressed: _controller.markAllRead,
                              child: Text(t('Tandai semua dibaca')),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_controller.loading && publishingItems.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 28),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (publishingItems.isEmpty)
                        SurfaceCard(
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            children: [
                              Icon(
                                Icons.notifications_paused_outlined,
                                color: theme.colorScheme.onSurfaceVariant,
                                size: 22,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(
                                  t(
                                    'Belum ada peringatan publikasi. Notifikasi akan muncul otomatis saat postingan terjadwal selesai diproses.',
                                  ),
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        SurfaceCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (var i = 0; i < publishingItems.length; i++) ...[
                                _NotificationItemTile(
                                  item: publishingItems[i],
                                  onTap: () => _controller.markRead(
                                    publishingItems[i].id,
                                  ),
                                  onDelete: () => _controller
                                      .deleteNotification(publishingItems[i].id),
                                ),
                                if (i < publishingItems.length - 1)
                                  Divider(
                                    height: 1,
                                    color: theme.dividerColor.withValues(
                                      alpha: 0.5,
                                    ),
                                    indent: 16,
                                    endIndent: 16,
                                  ),
                              ],
                            ],
                          ),
                        ),
                      const SizedBox(height: 20),
                      Text(
                        t(
                          'Mematikan peringatan hanya akan mengubah notifikasi. Itu tidak menghentikan publikasi atau komentar.',
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DevicePermissionCard extends StatelessWidget {
  const _DevicePermissionCard({
    required this.supportsNative,
    required this.granted,
    required this.onRequestPermission,
  });

  final bool supportsNative;
  final bool? granted;
  final VoidCallback onRequestPermission;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = (String value) => VibrLocalizations.text(context, value);
    final isAllowed = granted == true;

    return SurfaceCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.smartphone_outlined,
            color: isAllowed
                ? AppColors.teal
                : theme.colorScheme.onSurfaceVariant,
            size: 22,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t('Izin perangkat'),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    if (supportsNative && granted != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: (isAllowed ? AppColors.teal : AppColors.amber)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          t(isAllowed ? 'Diizinkan' : 'Belum diizinkan'),
                          style: TextStyle(
                            color: isAllowed ? AppColors.teal : AppColors.amber,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  t(
                    'Pengaturan notifikasi perangkat Anda juga mengontrol pengiriman. Jika peringatan tidak muncul, pastikan notifikasi diizinkan untuk aplikasi ini.',
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                ),
                if (supportsNative && !isAllowed) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const ValueKey('request-notification-permission'),
                    onPressed: onRequestPermission,
                    icon: const Icon(
                      Icons.notifications_active_outlined,
                      size: 16,
                    ),
                    label: Text(t('Izinkan notifikasi')),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationItemTile extends StatelessWidget {
  const _NotificationItemTile({
    required this.item,
    required this.onTap,
    required this.onDelete,
  });

  final AppNotification item;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tint = item.isFailure ? AppColors.red : AppColors.teal;
    final timeLabel = DateFormat(
      'd MMM, HH.mm',
      Localizations.localeOf(context).toString(),
    ).format(item.createdAt);

    return InkWell(
      key: ValueKey('notification-item-${item.id}'),
      onTap: onTap,
      child: Container(
        color: item.isRead
            ? Colors.transparent
            : colors.primary.withValues(alpha: 0.05),
        padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                item.isFailure
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded,
                color: tint,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (!item.isRead)
                        Container(
                          width: 7,
                          height: 7,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            color: colors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      Expanded(
                        child: Text(
                          item.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: item.isRead
                                ? FontWeight.w500
                                : FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.message,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    timeLabel,
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
            IconButton(
              key: ValueKey('delete-notification-${item.id}'),
              tooltip: VibrLocalizations.text(context, 'Hapus'),
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.close_rounded,
                size: 17,
                color: colors.onSurfaceVariant,
              ),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationToggle extends StatelessWidget {
  const _NotificationToggle({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.switchKey,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Key? switchKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = (String text) => VibrLocalizations.text(context, text);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: theme.colorScheme.onSurfaceVariant, size: 22),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            children: [
              SizedBox(
                height: 36,
                child: Switch(
                  key: switchKey,
                  value: value,
                  onChanged: onChanged,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                t(value ? 'Aktif' : 'Nonaktif'),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
