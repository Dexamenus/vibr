import 'package:flutter/material.dart';

import '../../core/localization/vibr_localizations.dart';
import 'top_toast.dart';

void showDemoMessage(BuildContext context, String message) {
  showTopToast(
    context,
    title: VibrLocalizations.text(context, 'Informasi'),
    message: VibrLocalizations.text(context, message),
    icon: Icons.info_outline_rounded,
    iconColor: const Color(0xFF8A78FF),
  );
}
