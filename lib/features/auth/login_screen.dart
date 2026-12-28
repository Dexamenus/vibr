import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/network/api_exception.dart';
import 'auth_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.onSignIn,
    required this.onGoogleSignIn,
    required this.onRegister,
    required this.onLocaleChanged,
  });

  final Future<void> Function(String email, String password) onSignIn;
  final Future<void> Function() onGoogleSignIn;
  final VoidCallback onRegister;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      await widget.onSignIn(
        _emailController.text.trim(),
        _passwordController.text,
      );
    } on ApiException catch (error) {
      if (mounted) showAuthError(context, error, title: 'Gagal masuk');
    } on StateError catch (error) {
      if (mounted) showAuthError(context, error, title: 'Gagal masuk');
    } catch (error) {
      if (mounted) showAuthError(context, error, title: 'Gagal masuk');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _submitGoogle() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      await widget.onGoogleSignIn();
    } on ApiException catch (error) {
      if (mounted) showGoogleSignInError(context, error);
    } on GoogleSignInException catch (error) {
      if (error.code != GoogleSignInExceptionCode.canceled && mounted) {
        showGoogleSignInError(context, error);
      }
    } on PlatformException catch (error) {
      if (mounted) showGoogleSignInError(context, error);
    } on StateError catch (error) {
      if (mounted) showGoogleSignInError(context, error);
    } on UnsupportedError catch (error) {
      if (mounted) showGoogleSignInError(context, error);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Email wajib diisi.';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Masukkan alamat email yang valid.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AuthPageLayout(
      scrollKey: 'login',
      headerAction: AuthLanguageSelector(
        onLocaleChanged: widget.onLocaleChanged,
      ),
      content: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              VibrLocalizations.text(context, 'Selamat datang kembali'),
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontSize: 23, letterSpacing: -0.4),
            ),
            const SizedBox(height: 7),
            Text(
              VibrLocalizations.text(
                context,
                'Ide hebat berikutnya sedang menantimu.',
              ),
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontSize: 13),
            ),
            const SizedBox(height: 28),
            AuthField(
              key: const ValueKey('login-email-field'),
              label: 'Email',
              hint: 'nama@contoh.com',
              controller: _emailController,
              validator: _validateEmail,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 16),
            AuthField(
              key: const ValueKey('login-password-field'),
              label: 'Kata sandi',
              hint: 'Masukkan kata sandi',
              controller: _passwordController,
              validator: (value) =>
                  (value ?? '').isEmpty ? 'Kata sandi wajib diisi.' : null,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              suffix: IconButton(
                tooltip: VibrLocalizations.text(
                  context,
                  _obscurePassword
                      ? 'Tampilkan kata sandi'
                      : 'Sembunyikan kata sandi',
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18,
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const ValueKey('forgot-password'),
                onPressed: () => showAuthDemoMessage(
                  context,
                  'Fitur reset kata sandi belum tersedia.',
                ),
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  VibrLocalizations.text(context, 'Lupa kata sandi?'),
                ),
              ),
            ),
            const SizedBox(height: 8),
            AuthPrimaryButton(
              key: const ValueKey('login-submit'),
              label: 'Masuk',
              isLoading: _isLoading,
              onPressed: _submit,
            ),
            const SizedBox(height: 22),
            const AuthDivider(),
            const SizedBox(height: 14),
            AuthGoogleSmartButton(
              onPressed: _submitGoogle,
              isLoading: _isLoading,
              buttonKey: const ValueKey('login-google'),
            ),
            const SizedBox(height: 14),
            const AuthDemoNotice(),
          ],
        ),
      ),
      footer: AuthFooterLink(
        description: 'Belum punya akun?',
        label: 'Daftar',
        onPressed: widget.onRegister,
      ),
    );
  }
}

