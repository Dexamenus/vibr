import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class SocialPlatformIcon extends StatelessWidget {
  const SocialPlatformIcon({super.key, required this.platform, this.size = 19});

  final String platform;
  final double size;

  @override
  Widget build(BuildContext context) {
    final icon = switch (platform.trim().toLowerCase()) {
      'facebook' => Icons.facebook_rounded,
      'instagram' => Icons.camera_alt_outlined,
      'threads' => Icons.alternate_email_rounded,
      _ => Icons.public,
    };
    return Icon(icon, size: size, color: AppColors.muted);
  }
}
