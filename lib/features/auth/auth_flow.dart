import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/network/user_error_message.dart';
import '../../core/state/app_controller.dart';
import '../../core/theme/app_theme.dart';
import '../brands/brand_repository.dart';
import '../profile/profile_repository.dart';
import 'auth_repository.dart';
import 'brand_setup_screen.dart';
import 'brand_social_connect_screen.dart';
import 'google_sign_in_service.dart';
import 'login_screen.dart';
import 'onboarding_screen.dart';
import 'register_screen.dart';

class AuthFlow extends StatefulWidget {
  const AuthFlow({
    super.key,
    required this.controller,
    required this.appBuilder,
    required this.onLocaleChanged,
  });

  static const setupCompletePreferenceKey = 'vibr.brand_setup_complete';
  static const signedInPreferenceKey = 'vibr.signed_in';
  static const onboardingCompletePreferenceKey = 'vibr.onboarding_complete';
  static const brandNamePreferenceKey = 'vibr.brand_name';
  static const brandIndustryPreferenceKey = 'vibr.brand_industry';
  static const backendSessionPreferenceKey = 'vibr.backend_session_active';
  static const currentBrandIdPreferenceKey = 'vibr.current_brand_id';

  final AppController controller;
  final Widget Function(Future<void> Function() onSignOut) appBuilder;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<AuthFlow> createState() => _AuthFlowState();
}

class _AuthFlowState extends State<AuthFlow> {
  final AuthRepository _authRepository = AuthRepository();
  final GoogleSignInService _googleSignInService = GoogleSignInService();
  late final BrandRepository _brandRepository = BrandRepository(
    tokenReader: _authRepository.readAccessToken,
  );
  StreamSubscription<GoogleSignInAuthenticationEvent>? _googleAuthSub;
  late Future<void> _loadPreferences;
  bool _isReady = false;
  bool _showOnboarding = false;
  bool _showRegister = false;
  bool _showBrandSetup = false;
  bool _showSocialConnect = false;
  bool _showApp = false;
  bool _hasBackendSession = false;
  String? _storageError;

  @override
  void initState() {
    super.initState();
    _loadPreferences = _initialize();
    // Di web, Google button resmi (iframe) nge-trigger OAuth lalu emit event
    // ke stream. Kita subscribe sekali di root supaya tombol di mana saja
    // (login/register screen) otomatis tertangkap.
    if (kIsWeb) {
      _setupGoogleAuthListener();
    }
  }

  Future<void> _setupGoogleAuthListener() async {
    try {
      await _googleSignInService.ensureInitialized();
    } catch (_) {
      // Init error akan muncul lagi saat user coba sign-in; cukup log di sini.
      return;
    }
    _googleAuthSub = _googleSignInService.authenticationEvents.listen(
      (event) async {
        final idToken = GoogleSignInService.idTokenFromEvent(event);
        if (idToken == null || idToken.isEmpty) return;
        try {
          await _applyGoogleIdToken(idToken);
        } catch (error) {
          if (!mounted) return;
          setState(
            () => _storageError = formatUserError(
              error,
              fallback: 'Login Google gagal. Silakan coba lagi.',
            ),
          );
        }
      },
      onError: (_) {},
    );
  }

  @override
  void dispose() {
    _googleAuthSub?.cancel();
    _authRepository.close();
    _brandRepository.close();
    super.dispose();
  }

  Future<void> _initialize() async {
    final preferences = await SharedPreferences.getInstance();
    final setupComplete =
        preferences.getBool(AuthFlow.setupCompletePreferenceKey) ?? false;
    final signedIn =
        preferences.getBool(AuthFlow.signedInPreferenceKey) ?? setupComplete;
    final onboardingComplete =
        preferences.getBool(AuthFlow.onboardingCompletePreferenceKey) ?? false;
    final hasBackendSession =
        preferences.getBool(AuthFlow.backendSessionPreferenceKey) ?? false;
    final brandName = preferences.getString(AuthFlow.brandNamePreferenceKey);
    final brandIndustry = preferences.getString(
      AuthFlow.brandIndustryPreferenceKey,
    );

    if (brandName != null && brandIndustry != null) {
      widget.controller.updateBrandProfile(
        name: brandName,
        industry: brandIndustry,
      );
    }

    if (!mounted) return;
    setState(() {
      _isReady = true;
      _showApp = setupComplete && signedIn;
      _showOnboarding = !setupComplete && !onboardingComplete;
      _hasBackendSession = hasBackendSession;
    });
  }

  Future<void> _completeOnboarding() async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setBool(
      AuthFlow.onboardingCompletePreferenceKey,
      true,
    );
    if (!saved) {
      if (!mounted) return;
      setState(
        () => _storageError = 'Pengenalan aplikasi tidak dapat disimpan.',
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      _showOnboarding = false;
      _storageError = null;
    });
  }

  Future<void> _signIn(String email, String password) async {
    final result = await _authRepository.signIn(email, password);
    widget.controller.updateUser(UserProfile.fromJson(result.user));
    final preferences = await SharedPreferences.getInstance();
    final savedSession = await preferences.setBool(
      AuthFlow.backendSessionPreferenceKey,
      true,
    );
    if (!savedSession) {
      await _authRepository.signOut();
      throw StateError('Sesi masuk tidak dapat disimpan di perangkat ini.');
    }

    _hasBackendSession = true;
    final completed = await _completeSignIn();
    if (!completed) {
      await _authRepository.signOut();
      await preferences.setBool(AuthFlow.backendSessionPreferenceKey, false);
      _hasBackendSession = false;
    }
  }

  Future<void> _signInWithGoogle() async {
    final idToken = await _googleSignInService.requestIdToken();
    if (idToken == null) return;
    await _applyGoogleIdToken(idToken);
  }

  // Dipanggil dari dua path: (a) tombol custom mobile → requestIdToken() →
  // sini; (b) di web, tombol resmi Google emit event → stream listener → sini.
  Future<void> _applyGoogleIdToken(String idToken) async {
    final result = await _authRepository.signInWithGoogle(idToken);
    widget.controller.updateUser(UserProfile.fromJson(result.user));
    final preferences = await SharedPreferences.getInstance();
    final savedSession = await preferences.setBool(
      AuthFlow.backendSessionPreferenceKey,
      true,
    );
    if (!savedSession) {
      await _authRepository.signOut();
      throw StateError('Sesi Google tidak dapat disimpan di perangkat ini.');
    }

    _hasBackendSession = true;
    final completed = await _completeSignIn();
    if (!completed) {
      await _authRepository.signOut();
      await preferences.setBool(AuthFlow.backendSessionPreferenceKey, false);
      _hasBackendSession = false;
    }
  }

  Future<bool> _completeSignIn() async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setBool(
      AuthFlow.signedInPreferenceKey,
      true,
    );
    if (!saved) {
      if (!mounted) return false;
      setState(() => _storageError = 'Sesi masuk tidak dapat disimpan.');
      return false;
    }

    // Cek backend: kalau user sudah punya brand, skip Brand Setup +
    // cache brand_id lokal. Lokal prefs setupComplete nggak lagi jadi sumber
    // truth — backend yg authoritative.
    bool setupComplete =
        preferences.getBool(AuthFlow.setupCompletePreferenceKey) ?? false;
    try {
      final brands = await _brandRepository.listBrands();
      if (brands.isNotEmpty) {
        final brand = brands.first;
        await preferences.setString(
          AuthFlow.currentBrandIdPreferenceKey,
          brand.id,
        );
        await preferences.setString(
          AuthFlow.brandNamePreferenceKey,
          brand.name,
        );
        final industry = brand.industry?.trim();
        if (industry != null && industry.isNotEmpty) {
          await preferences.setString(
            AuthFlow.brandIndustryPreferenceKey,
            industry,
          );
        }
        await preferences.setBool(
          AuthFlow.setupCompletePreferenceKey,
          true,
        );
        widget.controller.updateBrandProfile(
          name: brand.name,
          industry: (industry != null && industry.isNotEmpty)
              ? industry
              : 'Belum dipilih',
        );
        setupComplete = true;
      } else {
        // Backend kosong — user harus bikin brand baru.
        await preferences.remove(AuthFlow.currentBrandIdPreferenceKey);
        await preferences.setBool(
          AuthFlow.setupCompletePreferenceKey,
          false,
        );
        setupComplete = false;
      }
    } catch (_) {
      // Backend unreachable — fallback ke pref lokal.
    }

    if (!mounted) return false;
    setState(() {
      _showApp = setupComplete;
      _showBrandSetup = !setupComplete;
      _showSocialConnect = false;
      _showRegister = false;
      _storageError = null;
    });
    return true;
  }

  Future<void> _signOut() async {
    if (_hasBackendSession) {
      await _authRepository.signOut();
      final preferences = await SharedPreferences.getInstance();
      final cleared = await preferences.setBool(
        AuthFlow.backendSessionPreferenceKey,
        false,
      );
      if (!cleared) {
        if (!mounted) return;
        setState(() => _storageError = 'Sesi masuk tidak dapat dihapus.');
        return;
      }
      // Full reset: user next login harus ulang brand setup + connect social.
      await preferences.remove(AuthFlow.currentBrandIdPreferenceKey);
      await preferences.setBool(AuthFlow.setupCompletePreferenceKey, false);
      await preferences.remove(AuthFlow.brandNamePreferenceKey);
      await preferences.remove(AuthFlow.brandIndustryPreferenceKey);
      _hasBackendSession = false;
    }

    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setBool(
      AuthFlow.signedInPreferenceKey,
      false,
    );
    if (!saved) {
      if (!mounted) return;
      setState(() => _storageError = 'Anda belum keluar. Silakan coba lagi.');
      return;
    }
    widget.controller.updateUser(null);
    if (!mounted) return;
    setState(() {
      _showApp = false;
      _showBrandSetup = false;
      _showSocialConnect = false;
      _showRegister = false;
      _storageError = null;
    });
  }

  Future<void> _register(String name, String email, String password) async {
    await _authRepository.register(name, email, password);
    // Backend sudah balikin accessToken, tapi flow-nya: user tetap ke halaman
    // Masuk supaya mereka ingat credential-nya. Token di-clear biar kalau user
    // coba login lewat form, API dipanggil lagi untuk verifikasi.
    await _authRepository.signOut();

    if (!mounted) return;
    setState(() {
      _showRegister = false;
      _showBrandSetup = false;
      _storageError = null;
    });
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          key: const ValueKey('account-created-dialog'),
          backgroundColor: theme.colorScheme.surface,
          icon: Icon(Icons.check_circle_outline, color: AppColors.accent),
          title: Text(
            VibrLocalizations.text(dialogContext, 'Akun berhasil dibuat'),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          content: Text(
            VibrLocalizations.text(
              dialogContext,
              'Silakan masuk dengan akun barumu untuk melanjutkan.',
            ),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            FilledButton(
              key: const ValueKey('account-created-confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                VibrLocalizations.text(dialogContext, 'Ke halaman Masuk'),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _saveBrandSetup({
    String? name,
    String? industry,
    Uint8List? imageBytes,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    if (name != null && industry != null) {
      final savedName = await preferences.setString(
        AuthFlow.brandNamePreferenceKey,
        name,
      );
      final savedIndustry = await preferences.setString(
        AuthFlow.brandIndustryPreferenceKey,
        industry,
      );
      if (!savedName || !savedIndustry) {
        if (!mounted) return;
        setState(() => _storageError = 'Profil merek tidak dapat disimpan.');
        return;
      }

      // Bikin brand di backend. Error di sini akan menghentikan setup supaya
      // user tidak lanjut ke home tanpa brand id yang valid.
      try {
        final brand = await _brandRepository.createBrand(
          name: name,
          industry: industry == 'Pilih industri' ? null : industry,
        );
        await preferences.setString(
          AuthFlow.currentBrandIdPreferenceKey,
          brand.id,
        );
      } catch (error) {
        if (!mounted) return;
        setState(
          () => _storageError = formatUserError(
            error,
            fallback: 'Brand gagal disimpan. Silakan coba lagi.',
          ),
        );
        return;
      }
    }

    final saved = await preferences.setBool(
      AuthFlow.setupCompletePreferenceKey,
      true,
    );
    if (!saved) {
      if (!mounted) return;
      setState(() => _storageError = 'Pengaturan awal tidak dapat disimpan.');
      return;
    }
    final savedSession = await preferences.setBool(
      AuthFlow.signedInPreferenceKey,
      true,
    );
    if (!savedSession) {
      if (!mounted) return;
      setState(() => _storageError = 'Sesi masuk tidak dapat disimpan.');
      return;
    }
    if (!mounted) return;
    final hasBrandData = name != null && industry != null;
    if (hasBrandData) {
      widget.controller.updateBrandProfile(
        name: name,
        industry: industry,
        imageBytes: imageBytes,
      );
    }
    setState(() {
      _showBrandSetup = false;
      // Jika pengguna melewati setup brand (Skip), langsung arahkan ke Beranda.
      // Jika setup brand selesai diisi, tampilkan langkah hubungkan akun sosmed (bisa skip).
      _showSocialConnect = hasBrandData;
      _showApp = !hasBrandData;
      _storageError = null;
    });
  }

  Future<void> _finishSocialConnect() async {
    if (!mounted) return;
    setState(() {
      _showSocialConnect = false;
      _showApp = true;
      _storageError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _loadPreferences,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _AuthLoadingError(
            message: formatUserError(
              snapshot.error,
              fallback: 'Data aplikasi tidak dapat dibaca. Silakan coba lagi.',
            ),
            onRetry: () {
              setState(() {
                _isReady = false;
                _loadPreferences = _initialize();
              });
            },
          );
        }
        if (!_isReady) {
          return const _AuthLoadingScreen();
        }
        if (_showApp) return widget.appBuilder(_signOut);

        final Widget screen;
        if (_showOnboarding) {
          screen = OnboardingScreen(
            key: const ValueKey('onboarding-screen'),
            onComplete: _completeOnboarding,
          );
        } else if (_showBrandSetup) {
          screen = BrandSetupScreen(
            key: const ValueKey('brand-setup-screen'),
            onSkip: () => _saveBrandSetup(),
            onContinue: (brandName, industry, imageBytes) async {
              await _saveBrandSetup(
                name: brandName,
                industry: industry,
                imageBytes: imageBytes,
              );
            },
          );
        } else if (_showSocialConnect) {
          screen = BrandSocialConnectScreen(
            key: const ValueKey('brand-social-connect-screen'),
            brandName: widget.controller.brandName,
            onComplete: _finishSocialConnect,
          );
        } else if (_showRegister) {
          screen = RegisterScreen(
            key: const ValueKey('register-screen'),
            onRegister: _register,
            onGoogleSignIn: _signInWithGoogle,
            onSignIn: () => setState(() => _showRegister = false),
            onLocaleChanged: widget.onLocaleChanged,
          );
        } else {
          screen = LoginScreen(
            key: const ValueKey('login-screen'),
            onSignIn: _signIn,
            onGoogleSignIn: _signInWithGoogle,
            onRegister: () => setState(() => _showRegister = true),
            onLocaleChanged: widget.onLocaleChanged,
          );
        }

        return Stack(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: screen,
            ),
            if (_storageError != null)
              Positioned(
                left: 16,
                right: 16,
                bottom: 12,
                child: SafeArea(
                  child: Material(
                    color: AppColors.surfaceRaised,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        VibrLocalizations.text(context, _storageError!),
                        style: const TextStyle(
                          color: AppColors.red,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AuthLoadingScreen extends StatelessWidget {
  const _AuthLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(child: CircularProgressIndicator(color: AppColors.accent)),
    );
  }
}

class _AuthLoadingError extends StatelessWidget {
  const _AuthLoadingError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                VibrLocalizations.text(context, message),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onRetry,
                child: Text(VibrLocalizations.text(context, 'Coba lagi')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
