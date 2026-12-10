import 'package:flutter/material.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/primary_button.dart';

class ScheduleEmptyState extends StatelessWidget {
  const ScheduleEmptyState({super.key, required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: const ValueKey('schedule-empty-state'),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.dividerColor.withValues(alpha: 0.65)),
      ),
      child: Column(
        children: [
          Icon(Icons.calendar_today_rounded, color: AppColors.accent, size: 25),
          const SizedBox(height: 10),
          Text(
            VibrLocalizations.text(context, 'Ada ruang untuk ide berikutnya'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            VibrLocalizations.text(
              context,
              'Belum ada yang dijadwalkan untuk hari ini.',
            ),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(fontSize: 11),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: VibrLocalizations.text(
              context,
              'Jadwalkan postingan pertama',
            ),
            icon: Icons.add_rounded,
            onPressed: onCreate,
          ),
        ],
      ),
    );
  }
}
