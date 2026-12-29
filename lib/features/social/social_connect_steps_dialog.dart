import 'package:flutter/material.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/theme/app_theme.dart';
import 'social_account_repository.dart';

/// Shows step-by-step connection instructions for any social media platform
/// before starting OAuth. Returns `true` only when the user taps Continue.
Future<bool> showSocialConnectStepsDialog(
  BuildContext context, {
  required String platform,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => _SocialConnectStepsDialog(platform: platform),
  );
  return confirmed == true;
}

class _SocialConnectStepsDialog extends StatelessWidget {
  const _SocialConnectStepsDialog({required this.platform});

  final String platform;

  _PlatformGuide get _guide => switch (platform) {
    SocialPlatform.instagram => const _PlatformGuide(
      label: 'Instagram',
      title: 'Hubungkan Instagram',
      description:
          'Ikuti langkah berikut sebelum memilih dan menautkan akun Instagram '
          'ke ruang kerjamu.',
      icon: Icons.camera_alt_outlined,
      gradient: [Color(0xFFFFB347), Color(0xFFE1306C), Color(0xFF8057FF)],
      continueLabel: 'Lanjutkan',
      steps: [
        _GuideStep(
          title: 'Masuk ke akun Instagram',
          subtitle: 'Kamu akan diarahkan ke jendela login resmi Meta/Instagram.',
        ),
        _GuideStep(
          title: 'Pilih akun profesional',
          subtitle:
              'Pastikan akun bertipe Bisnis atau Kreator dan terhubung ke '
              'Halaman Facebook.',
        ),
        _GuideStep(
          title: 'Tinjau dan berikan izin',
          subtitle:
              'Setujui akses yang diperlukan untuk menerbitkan dan mengelola '
              'konten.',
        ),
        _GuideStep(
          title: 'Kembali ke ruang kerja',
          subtitle:
              'Tutup jendela jika tidak tertutup otomatis; status koneksi '
              'akan diperbarui.',
        ),
      ],
    ),
    SocialPlatform.facebook => const _PlatformGuide(
      label: 'Facebook',
      title: 'Hubungkan Halaman Facebook',
      description:
          'Ikuti langkah berikut sebelum memilih dan menautkan Halaman '
          'Facebook ke ruang kerjamu.',
      icon: Icons.facebook_rounded,
      gradient: [Color(0xFF1877F2), Color(0xFF5B5BF0), Color(0xFF8057FF)],
      continueLabel: 'Lanjutkan',
      steps: [
        _GuideStep(
          title: 'Masuk ke akun Facebook',
          subtitle: 'Kamu akan diarahkan ke jendela login resmi Facebook.',
        ),
        _GuideStep(
          title: 'Pilih Halaman Facebook',
          subtitle: 'Pilih Halaman yang mewakili merek atau bisnismu.',
        ),
        _GuideStep(
          title: 'Tinjau dan berikan izin',
          subtitle:
              'Setujui akses yang diperlukan untuk mengelola dan memublikasikan '
              'konten.',
        ),
        _GuideStep(
          title: 'Kembali ke ruang kerja',
          subtitle:
              'Tutup jendela jika tidak tertutup otomatis; status koneksi '
              'akan diperbarui.',
        ),
      ],
    ),
    _ => const _PlatformGuide(
      label: 'Threads',
      title: 'Hubungkan Threads',
      description:
          'Ikuti langkah berikut sebelum memilih dan menautkan akun Threads '
          'ke ruang kerjamu.',
      icon: Icons.alternate_email_rounded,
      gradient: [Color(0xFF575563), Color(0xFF8057FF)],
      continueLabel: 'Lanjutkan',
      steps: [
        _GuideStep(
          title: 'Masuk ke akun Threads',
          subtitle: 'Kamu akan diarahkan ke jendela login resmi Threads/Meta.',
        ),
        _GuideStep(
          title: 'Pilih akun Threads',
          subtitle: 'Pilih profil Threads yang ingin digunakan untuk merekmu.',
        ),
        _GuideStep(
          title: 'Tinjau dan berikan izin',
          subtitle:
              'Setujui akses yang diperlukan untuk memublikasikan konten.',
        ),
        _GuideStep(
          title: 'Kembali ke ruang kerja',
          subtitle:
              'Tutup jendela jika tidak tertutup otomatis; status koneksi '
              'akan diperbarui.',
        ),
      ],
    ),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final guide = _guide;
    final t = (String value) => VibrLocalizations.text(context, value);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 700),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: DecoratedBox(
            key: ValueKey('social-steps-dialog-$platform'),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 3,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: guide.gradient),
                    ),
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _PlatformIconBadge(
                              platform: platform,
                              icon: guide.icon,
                              gradient: guide.gradient,
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    guide.label,
                                    style: TextStyle(
                                      color: colors.onSurface,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    t('Koneksi akun sosial'),
                                    style: TextStyle(
                                      color: colors.onSurfaceVariant,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              key: const ValueKey('social-steps-close'),
                              onPressed: () => Navigator.of(context).pop(false),
                              tooltip: t('Tutup'),
                              icon: Icon(
                                Icons.close_rounded,
                                color: colors.onSurfaceVariant,
                                size: 19,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 17),
                        Text(
                          t(guide.title),
                          style: TextStyle(
                            color: colors.onSurface,
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          t(guide.description),
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontSize: 12,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 18),
                        for (var i = 0; i < guide.steps.length; i++)
                          _StepRow(
                            number: i + 1,
                            title: t(guide.steps[i].title),
                            subtitle: t(guide.steps[i].subtitle),
                            isLast: i == guide.steps.length - 1,
                          ),
                      ],
                    ),
                  ),
                ),
                Divider(height: 1, color: theme.dividerColor),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: OutlinedButton(
                            key: const ValueKey('social-steps-cancel'),
                            onPressed: () => Navigator.of(context).pop(false),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.onSurface,
                              backgroundColor: colors.surfaceContainerHighest,
                              side: BorderSide(color: theme.dividerColor),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(t('Batal')),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 46,
                          child: FilledButton(
                            key: const ValueKey('social-steps-continue'),
                            onPressed: () => Navigator.of(context).pop(true),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.accent,
                              foregroundColor: colors.onPrimary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(t(guide.continueLabel)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlatformIconBadge extends StatelessWidget {
  const _PlatformIconBadge({
    required this.platform,
    required this.icon,
    required this.gradient,
  });

  final String platform;
  final IconData icon;
  final List<Color> gradient;

  @override
  Widget build(BuildContext context) {
    final isInstagram = platform == SocialPlatform.instagram;
    final isFacebook = platform == SocialPlatform.facebook;
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        gradient: isInstagram
            ? LinearGradient(
                begin: Alignment.bottomLeft,
                end: Alignment.topRight,
                colors: gradient,
              )
            : null,
        color: isInstagram
            ? null
            : isFacebook
            ? const Color(0xFF1877F2).withValues(alpha: 0.16)
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(
        icon,
        size: isFacebook ? 23 : 20,
        color: isInstagram
            ? Colors.white
            : isFacebook
            ? const Color(0xFF1877F2)
            : Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.number,
    required this.title,
    required this.subtitle,
    this.isLast = false,
  });

  final int number;
  final String title;
  final String subtitle;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 6 : 15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(
                color: colors.primary.withValues(alpha: 0.4),
              ),
            ),
            child: Text(
              '$number',
              style: TextStyle(
                color: colors.primary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlatformGuide {
  const _PlatformGuide({
    required this.label,
    required this.title,
    required this.description,
    required this.icon,
    required this.gradient,
    required this.continueLabel,
    required this.steps,
  });

  final String label;
  final String title;
  final String description;
  final IconData icon;
  final List<Color> gradient;
  final String continueLabel;
  final List<_GuideStep> steps;
}

class _GuideStep {
  const _GuideStep({required this.title, required this.subtitle});

  final String title;
  final String subtitle;
}
