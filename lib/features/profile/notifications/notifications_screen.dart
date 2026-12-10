import 'package:flutter/material.dart';

import '../../../core/localization/vibr_localizations.dart';
import '../../../shared/widgets/surface_card.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _isPublishingAlertsOn = true;
  bool _isCommentAlertsOn = false;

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
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: SizedBox(
            width: constraints.maxWidth.clamp(0, 720).toDouble(),
            child: ListView(
              padding: EdgeInsets.symmetric(
                horizontal: constraints.maxWidth < 420 ? 16 : 24,
                vertical: 8,
              ),
              children: [
                Text(
                  t('Pilih pembaruan apa yang ingin Anda terima.'),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 32),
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
                        icon: Icons.notifications_none_outlined,
                        title: t('Peringatan publikasi'),
                        subtitle: t(
                          'Dapatkan pembaruan tentang aktivitas publikasi agar Anda dapat memantau postingan Anda.',
                        ),
                        value: _isPublishingAlertsOn,
                        onChanged: (value) =>
                            setState(() => _isPublishingAlertsOn = value),
                      ),
                      Divider(
                        height: 1,
                        color: theme.dividerColor.withValues(alpha: 0.5),
                        indent: 16,
                        endIndent: 16,
                      ),
                      _NotificationToggle(
                        icon: Icons.chat_bubble_outline_rounded,
                        title: t('Peringatan komentar'),
                        subtitle: t(
                          'Dapatkan notifikasi tentang komentar baru di akun yang terhubung.',
                        ),
                        value: _isCommentAlertsOn,
                        onChanged: (value) =>
                            setState(() => _isCommentAlertsOn = value),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                SurfaceCard(
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.smartphone_outlined,
                        color: theme.colorScheme.onSurfaceVariant,
                        size: 22,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t('Izin perangkat'),
                              style: theme.textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              t(
                                'Pengaturan notifikasi perangkat Anda juga mengontrol pengiriman. Jika peringatan tidak muncul, pastikan notifikasi diizinkan untuk aplikasi ini.',
                              ),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  t(
                    'Mematikan peringatan hanya akan mengubah notifikasi. Itu tidak menghentikan publikasi atau komentar.',
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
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
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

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
                child: Switch(value: value, onChanged: onChanged),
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
