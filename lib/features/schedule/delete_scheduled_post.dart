import 'package:flutter/material.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/models/app_models.dart';
import '../../core/network/api_exception.dart';
import '../../core/state/app_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/top_toast.dart';

Future<void> confirmDeleteScheduledPost(
  BuildContext context,
  AppController controller,
  SocialPost post,
) async {
  final shouldDelete = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: Theme.of(context).colorScheme.surface,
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
            style: const TextStyle(color: AppColors.red),
          ),
        ),
      ],
    ),
  );
  if (shouldDelete != true) return;

  try {
    await controller.deleteScheduledPost(post);
    if (!context.mounted) return;
    showTopToast(context, message: 'Postingan dihapus dari jadwal.');
  } catch (error) {
    if (!context.mounted) return;
    showTopToast(
      context,
      title: 'Postingan gagal dihapus',
      message: error is ApiException ? error.message : '$error',
      icon: Icons.error_outline_rounded,
      iconColor: AppColors.red,
    );
  }
}
