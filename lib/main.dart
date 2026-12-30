import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/theme/app_theme.dart';
import 'features/notifications/fcm_push_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await registerVibrFirebaseBackgroundHandler();
  await initializeDateFormatting('id_ID');
  await initializeDateFormatting('en_US');
  final isLight =
      WidgetsBinding.instance.platformDispatcher.platformBrightness ==
      Brightness.light;
  final systemBackground = isLight
      ? AppTheme.light.scaffoldBackgroundColor
      : AppTheme.dark.scaffoldBackgroundColor;
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: systemBackground,
      statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: systemBackground,
      systemNavigationBarIconBrightness: isLight
          ? Brightness.dark
          : Brightness.light,
    ),
  );
  runApp(const VibrApp());
}
