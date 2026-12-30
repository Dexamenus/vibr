import 'package:flutter/material.dart';

import '../../../core/localization/vibr_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../insights_controller.dart';
import '../insights_models.dart';

/// Pesan di tengah layar (kosong / gagal), dengan tombol opsional.
class InsightsMessage extends StatelessWidget {
  const InsightsMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.onRetry,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        children: [
          Icon(icon, color: theme.colorScheme.primary, size: 30),
          const SizedBox(height: 12),
          Text(
            VibrLocalizations.text(context, title),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 5),
          Text(
            VibrLocalizations.text(context, message),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 13),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            TextButton(
              onPressed: onRetry,
              child: Text(VibrLocalizations.text(context, 'Coba lagi')),
            ),
          ],
        ],
      ),
    );
  }
}

/// Selama data belum ada: indikator muat, atau pesan gagal.
class InsightsPlaceholder extends StatelessWidget {
  const InsightsPlaceholder({super.key, required this.controller});

  final InsightsController controller;

  @override
  Widget build(BuildContext context) {
    final error = controller.error;
    if (error != null) {
      return InsightsMessage(
        icon: Icons.cloud_off_rounded,
        title: 'Wawasan belum bisa dimuat',
        message: error,
        onRetry: controller.refresh,
      );
    }
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 60),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}

/// Penjelasan kenapa data sebuah akun tidak lengkap.
class InsightsIssueNotice extends StatelessWidget {
  const InsightsIssueNotice({super.key, required this.issue});

  final InsightsIssue issue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 17,
            color: AppColors.amber,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              '${issue.accountName} (${issue.platform}): '
              '${VibrLocalizations.text(context, issue.explanation)}',
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
