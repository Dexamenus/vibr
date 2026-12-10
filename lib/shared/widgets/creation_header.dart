import 'package:flutter/material.dart';

import '../../core/localization/vibr_localizations.dart';

/// Back arrow, title and close button shared by the create flow screens.
class CreationHeader extends StatelessWidget {
  const CreationHeader({
    super.key,
    required this.title,
    required this.onBack,
    required this.onClose,
  });

  final String title;
  final VoidCallback onBack;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        IconButton(
          tooltip: VibrLocalizations.text(context, 'Kembali'),
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            VibrLocalizations.text(context, title),
            style: theme.textTheme.titleLarge?.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        IconButton(
          tooltip: VibrLocalizations.text(context, 'Tutup'),
          onPressed: onClose,
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    );
  }
}
