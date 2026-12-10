import 'package:flutter/material.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/surface_card.dart';
import 'profile_photo.dart';

// Import seluruh halaman fitur profil
import 'edit_profile/edit_profile_screen.dart';
import 'connection/connections_screen.dart';
import 'appearance/appearance_screen.dart';
import 'notifications/notifications_screen.dart';
import 'library/library_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    this.onBack,
    required this.onSignOut,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.accentName,
    required this.onAccentChanged,
    required this.locale,
    required this.onLocaleChanged,
  });

  final VoidCallback? onBack;
  final Future<void> Function() onSignOut;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final String accentName;
  final ValueChanged<String> onAccentChanged;
  final Locale locale;
  final ValueChanged<Locale> onLocaleChanged;

  String get _themeLabel => switch (themeMode) {
    ThemeMode.dark => 'Gelap',
    ThemeMode.light => 'Terang',
    ThemeMode.system => 'Sistem',
  };

  Future<void> _confirmSignOut(BuildContext context) async {
    final shouldSignOut = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: Text(
          VibrLocalizations.text(context, 'Keluar dari akun?'),
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
        content: Text(
          VibrLocalizations.text(
            context,
            'Kamu perlu masuk kembali untuk menggunakan Vibr.',
          ),
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        actions: [
          TextButton(
            key: const ValueKey('cancel-sign-out'),
            onPressed: () => Navigator.pop(context, false),
            child: Text(VibrLocalizations.text(context, 'Batal')),
          ),
          TextButton(
            key: const ValueKey('confirm-sign-out'),
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.red),
            child: Text(VibrLocalizations.text(context, 'Keluar')),
          ),
        ],
      ),
    );

    if (shouldSignOut == true) {
      await onSignOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = (String value) => VibrLocalizations.text(context, value);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => Center(
            child: SizedBox(
              width: constraints.maxWidth.clamp(0, 720).toDouble(),
              child: ListView(
                padding: EdgeInsets.symmetric(
                  horizontal: constraints.maxWidth < 420 ? 16 : 24,
                  vertical: 16,
                ),
                children: [
                  // Header
                  Row(
                    children: [
                      InkWell(
                        onTap: onBack ?? () => Navigator.maybePop(context),
                        child: Icon(
                          Icons.arrow_back,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Text(
                        t('Profil'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Kartu Info Profil
                  SurfaceCard(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: ProfileAvatar(initials: 'FI', radius: 28),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Faizal Isman',
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'isman.faizal2006@gmail.com',
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const EditProfileScreen(),
                              ),
                            );
                          },
                          child: Text(
                            'Edit',
                            style: TextStyle(
                              color: AppColors.accent,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Menu Items
                  _buildMenuItem(
                    context: context,
                    icon: Icons.camera_alt_outlined,
                    title: t('Koneksi'),
                    value: t('Akun sosial'),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const ConnectionsScreen(),
                        ),
                      );
                    },
                  ),
                  _buildMenuItem(
                    context: context,
                    icon: Icons.dark_mode_outlined,
                    title: t('Tampilan'),
                    value: t(_themeLabel),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => AppearanceScreen(
                            themeMode: themeMode,
                            onThemeModeChanged: onThemeModeChanged,
                            accentName: accentName,
                            onAccentChanged: onAccentChanged,
                            locale: locale,
                            onLocaleChanged: onLocaleChanged,
                          ),
                        ),
                      );
                    },
                  ),
                  _buildMenuItem(
                    context: context,
                    icon: Icons.notifications_none_outlined,
                    title: t('Notifikasi'),
                    value: t('Posting Aktif / Komentar Nonaktif'),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const NotificationsScreen(),
                        ),
                      );
                    },
                  ),
                  _buildMenuItem(
                    context: context,
                    icon: Icons.calendar_today_outlined,
                    title: t('Pustaka'),
                    value: t('Buat Gambar, Hapus BG, Buat Canva'),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const LibraryScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 24),

                  // Tombol Keluar (Logout)
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      key: const ValueKey('sign-out-button'),
                      onPressed: () => _confirmSignOut(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.red,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        t('KELUAR'),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String value,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SurfaceCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        onTap: onTap,
        child: Row(
          children: [
            Icon(
              icon,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: 20,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Icon(
              Icons.chevron_right,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
