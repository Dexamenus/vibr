import 'package:flutter/material.dart';

abstract final class AppColors {
  static const background = Color(0xFF0B0A0F);
  static const surface = Color(0xFF18171D);
  static const surfaceRaised = Color(0xFF211F28);
  static const border = Color(0xFF302E38);
  static Color _accent = const Color(0xFF8057FF);
  static bool _isLight = false;
  static Color get accent => _accent;
  static Color get accentSoft => Color.lerp(
    _accent,
    _isLight ? Colors.white : Colors.black,
    _isLight ? 0.88 : 0.76,
  )!;
  static const muted = Color(0xFF96939F);
  static const teal = Color(0xFF20D6B0);
  static const amber = Color(0xFFFFC45C);
  static const red = Color(0xFFFF777F);

  static void setAppearance({
    required String accentName,
    required Brightness brightness,
  }) {
    _accent = switch (accentName) {
      'Biru' => const Color(0xFF4263EB),
      'Mint' => const Color(0xFF008C75),
      'Merah Muda' => const Color(0xFFD1497B),
      _ => const Color(0xFF8057FF),
    };
    _isLight = brightness == Brightness.light;
  }
}

abstract final class AppTheme {
  static ThemeData get dark => _build(brightness: Brightness.dark);

  static ThemeData get light => _build(brightness: Brightness.light);

  static ThemeData _build({required Brightness brightness}) {
    final isLight = brightness == Brightness.light;
    final background = isLight ? const Color(0xFFF6F5FA) : AppColors.background;
    final surface = isLight ? Colors.white : AppColors.surface;
    final raisedSurface = isLight
        ? const Color(0xFFEDEBF3)
        : AppColors.surfaceRaised;
    final border = isLight ? const Color(0xFFE2DFE9) : AppColors.border;
    final muted = isLight ? const Color(0xFF6D6878) : AppColors.muted;
    final text = isLight ? const Color(0xFF211E29) : Colors.white;
    final colorScheme = isLight
        ? ColorScheme.light(
            primary: AppColors.accent,
            secondary: AppColors.teal,
            surface: surface,
            error: AppColors.red,
            surfaceContainerHighest: raisedSurface,
          )
        : ColorScheme.dark(
            primary: AppColors.accent,
            secondary: AppColors.teal,
            surface: surface,
            error: AppColors.red,
            surfaceContainerHighest: raisedSurface,
          );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      dividerColor: border,
      splashColor: AppColors.accent.withValues(alpha: 0.08),
      highlightColor: Colors.transparent,
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: border),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        indicatorColor: isLight
            ? const Color(0xFFECE6FF)
            : AppColors.accentSoft,
        labelTextStyle: WidgetStateProperty.all(
          TextStyle(color: text, fontSize: 11, fontWeight: FontWeight.w500),
        ),
      ),
      textTheme: TextTheme(
        headlineLarge: TextStyle(
          color: text,
          fontSize: 32,
          height: 1.15,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8,
        ),
        headlineMedium: TextStyle(
          color: text,
          fontSize: 26,
          height: 1.2,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
        ),
        titleLarge: TextStyle(
          color: text,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        titleMedium: TextStyle(
          color: text,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(color: text, fontSize: 16),
        bodyMedium: TextStyle(color: muted, fontSize: 14),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        hintStyle: TextStyle(color: muted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide(color: AppColors.accent, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: AppColors.red),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: AppColors.red, width: 1.4),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: raisedSurface,
        contentTextStyle: TextStyle(color: text, fontSize: 13),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: raisedSurface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}
