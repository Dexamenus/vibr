import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/top_toast.dart';

class AuthPageLayout extends StatelessWidget {
  const AuthPageLayout({
    super.key,
    required this.content,
    required this.footer,
    required this.scrollKey,
    this.headerAction,
  });

  final Widget content;
  final Widget footer;
  final String scrollKey;
  final Widget? headerAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                key: PageStorageKey(scrollKey),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 18,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 36,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: IntrinsicHeight(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const AuthBrand(),
                            const SizedBox(height: 34),
                            content,
                            const Spacer(),
                            const SizedBox(height: 28),
                            footer,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (headerAction != null)
              Positioned(top: 18, right: 24, child: headerAction!),
          ],
        ),
      ),
    );
  }
}

class AuthBrand extends StatelessWidget {
  const AuthBrand({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Image.asset(
        'assets/img/tekslogo.png',
        width: 82,
        height: 28,
        fit: BoxFit.contain,
        alignment: Alignment.centerLeft,
        semanticLabel: 'Vibr',
      ),
    );
  }
}

class AuthLanguageSelector extends StatelessWidget {
  const AuthLanguageSelector({super.key, required this.onLocaleChanged});

  final ValueChanged<Locale> onLocaleChanged;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context);
    final isIndonesian = locale.languageCode == 'id';
    return PopupMenuButton<Locale>(
      tooltip: VibrLocalizations.text(context, 'Pilih bahasa'),
      onSelected: onLocaleChanged,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 0, minHeight: 0),
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: Locale('id', 'ID'),
          child: Text('Bahasa Indonesia'),
        ),
        const PopupMenuItem(value: Locale('en', 'US'), child: Text('English')),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.language_rounded,
              size: 17,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 4),
            Text(
              isIndonesian ? 'ID' : 'EN',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const Icon(Icons.arrow_drop_down_rounded, size: 18),
          ],
        ),
      ),
    );
  }
}

class AuthField extends StatelessWidget {
  const AuthField({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    this.validator,
    this.keyboardType,
    this.obscureText = false,
    this.textInputAction,
    this.suffix,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final bool obscureText;
  final TextInputAction? textInputAction;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final borderColor = theme.dividerColor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          VibrLocalizations.text(context, label),
          style: TextStyle(
            color: colors.onSurface,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          validator: (value) {
            final error = validator?.call(value);
            return error == null
                ? null
                : VibrLocalizations.text(context, error);
          },
          keyboardType: keyboardType,
          obscureText: obscureText,
          textInputAction: textInputAction,
          style: theme.textTheme.bodyLarge?.copyWith(fontSize: 14),
          decoration: InputDecoration(
            hintText: VibrLocalizations.text(context, hint),
            suffixIcon: suffix,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
            filled: true,
            fillColor: colors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: borderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: colors.primary),
            ),
          ),
        ),
      ],
    );
  }
}

class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SizedBox(
      height: 50,
      width: double.infinity,
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: isLoading
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(
                VibrLocalizations.text(context, label),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
      ),
    );
  }
}

class AuthDivider extends StatelessWidget {
  const AuthDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(child: Divider(color: theme.dividerColor)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            VibrLocalizations.text(context, 'atau lanjutkan dengan'),
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
          ),
        ),
        Expanded(child: Divider(color: theme.dividerColor)),
      ],
    );
  }
}

class AuthGoogleButton extends StatelessWidget {
  const AuthGoogleButton({
    super.key,
    required this.onPressed,
    this.isLoading = false,
  });

  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 46,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: isLoading ? null : onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.onSurface,
          backgroundColor: colors.surfaceContainerHighest,
          side: BorderSide(color: colors.surfaceContainerHighest),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading) ...[
              const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
            ] else ...[
              const Text(
                'G',
                style: TextStyle(
                  color: Color(0xFF4285F4),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 10),
            ],
            Text(VibrLocalizations.text(context, 'Lanjutkan dengan Google')),
          ],
        ),
      ),
    );
  }
}

void showGoogleSignInError(BuildContext context, Object error) {
  final message = switch (error) {
    ApiException() => error.message,
    GoogleSignInException() =>
      error.description ?? 'Login Google gagal. Silakan coba lagi.',
    PlatformException() =>
      error.message ?? 'Login Google gagal. Periksa konfigurasi aplikasi.',
    StateError() => error.message.toString(),
    UnsupportedError() => error.message ?? 'Login Google tidak didukung.',
    _ => 'Login Google gagal. Periksa koneksi dan konfigurasi, lalu coba lagi.',
  };
  showTopToast(
    context,
    title: 'Login Google gagal',
    message: message,
    icon: Icons.error_outline_rounded,
    iconColor: AppColors.red,
  );
}

void showAuthError(BuildContext context, Object error, {String? title}) {
  final message = switch (error) {
    ApiException() => error.message,
    StateError() => error.message.toString(),
    _ => 'Terjadi kesalahan. Periksa koneksi dan coba lagi.',
  };
  showTopToast(
    context,
    title: title ?? 'Terjadi kesalahan',
    message: message,
    icon: Icons.error_outline_rounded,
    iconColor: AppColors.red,
  );
}

// Alias ringan buat AuthGoogleButton. Dulu dipake wrap iframe Google di web
// (overlay trick) tapi bikin assertion negative-height di IntrinsicHeight
// parent — revert ke tombol plain. Web Google login butuh approach lain
// (backend-mediated OAuth popup) yang nggak nyentuh UI.
class AuthGoogleSmartButton extends StatelessWidget {
  const AuthGoogleSmartButton({
    super.key,
    required this.onPressed,
    required this.isLoading,
    this.buttonKey,
  });

  final Future<void> Function() onPressed;
  final bool isLoading;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    return AuthGoogleButton(
      key: buttonKey,
      onPressed: onPressed,
      isLoading: isLoading,
    );
  }
}

class AuthDemoNotice extends StatelessWidget {
  const AuthDemoNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    return Text(
      VibrLocalizations.text(
        context,
        'Semua login terhubung ke server VIBR.',
      ),
      textAlign: TextAlign.center,
      style: style?.copyWith(fontSize: 10),
    );
  }
}

class AuthFooterLink extends StatelessWidget {
  const AuthFooterLink({
    super.key,
    required this.description,
    required this.label,
    required this.onPressed,
  });

  final String description;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          VibrLocalizations.text(context, description),
          style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
        ),
        TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            minimumSize: Size.zero,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            VibrLocalizations.text(context, label),
            style: TextStyle(
              color: theme.colorScheme.primary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

void showAuthDemoMessage(BuildContext context, String message) {
  showTopToast(
    context,
    title: 'Informasi',
    message: message,
    icon: Icons.info_outline_rounded,
    iconColor: AppColors.accent,
  );
}
