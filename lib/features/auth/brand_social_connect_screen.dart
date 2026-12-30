import 'package:flutter/material.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/top_toast.dart';
import '../social/backend_social_connection.dart';
import '../social/social_account_repository.dart';
import '../social/social_connect_steps_dialog.dart';
import 'auth_widgets.dart';

class BrandSocialConnectScreen extends StatefulWidget {
  const BrandSocialConnectScreen({
    super.key,
    required this.onComplete,
    this.brandName,
    this.instagramConnection,
    this.facebookConnection,
    this.threadsConnection,
  });

  final Future<void> Function() onComplete;
  final String? brandName;
  final BackendSocialConnection? instagramConnection;
  final BackendSocialConnection? facebookConnection;
  final BackendSocialConnection? threadsConnection;

  @override
  State<BrandSocialConnectScreen> createState() =>
      _BrandSocialConnectScreenState();
}

class _BrandSocialConnectScreenState extends State<BrandSocialConnectScreen> {
  late final BackendSocialConnection _instagramConnection;
  late final BackendSocialConnection _facebookConnection;
  late final BackendSocialConnection _threadsConnection;
  late final bool _ownsInstagramConnection;
  late final bool _ownsFacebookConnection;
  late final bool _ownsThreadsConnection;

  bool _isLoading = true;
  bool _isFinishing = false;
  bool _isInstagramConnected = false;
  bool _isFacebookConnected = false;
  bool _isThreadsConnected = false;
  bool _isConnectingInstagram = false;
  bool _isConnectingFacebook = false;
  bool _isConnectingThreads = false;

  @override
  void initState() {
    super.initState();
    _ownsInstagramConnection = widget.instagramConnection == null;
    _ownsFacebookConnection = widget.facebookConnection == null;
    _ownsThreadsConnection = widget.threadsConnection == null;
    _instagramConnection =
        widget.instagramConnection ??
        BackendSocialConnection(platform: SocialPlatform.instagram);
    _facebookConnection =
        widget.facebookConnection ??
        BackendSocialConnection(platform: SocialPlatform.facebook);
    _threadsConnection =
        widget.threadsConnection ??
        BackendSocialConnection(platform: SocialPlatform.threads);
    _loadConnections();
  }

  @override
  void dispose() {
    if (_ownsInstagramConnection) _instagramConnection.close();
    if (_ownsFacebookConnection) _facebookConnection.close();
    if (_ownsThreadsConnection) _threadsConnection.close();
    super.dispose();
  }

  Future<void> _loadConnections() async {
    final results = await Future.wait([
      _instagramConnection.load(),
      _facebookConnection.load(),
      _threadsConnection.load(),
    ]);
    if (!mounted) return;
    setState(() {
      _isInstagramConnected = results[0];
      _isFacebookConnected = results[1];
      _isThreadsConnected = results[2];
      _isLoading = false;
    });
  }

  Future<void> _connect({
    required BackendSocialConnection connection,
    required String label,
    required bool isConnecting,
    required void Function(bool) setConnecting,
    required void Function(bool) setConnected,
  }) async {
    if (isConnecting || _isLoading || _isFinishing) return;
    final shouldContinue = await showSocialConnectStepsDialog(
      context,
      platform: connection.platform,
    );
    if (!shouldContinue || !mounted) return;

    setState(() => setConnecting(true));
    try {
      final ok = await connection.authorize();
      if (ok) {
        await _loadConnections();
      }
      if (!mounted) return;
      if (!ok) {
        setState(() => setConnected(false));
      }
      final connectedName = connection.account.trim();
      showTopToast(
        context,
        title: ok ? '$label terhubung' : '$label belum terhubung',
        message: ok
            ? (connectedName.isNotEmpty
                  ? 'Akun $connectedName siap digunakan.'
                  : 'Akun siap digunakan.')
            : (connection.lastError ?? 'Otorisasi dibatalkan atau gagal.'),
        icon: ok
            ? Icons.check_circle_outline_rounded
            : Icons.error_outline_rounded,
        iconColor: ok ? AppColors.teal : AppColors.red,
      );
    } finally {
      if (mounted) setState(() => setConnecting(false));
    }
  }

  Future<void> _complete() async {
    if (_isFinishing) return;
    setState(() => _isFinishing = true);
    try {
      await widget.onComplete();
    } finally {
      if (mounted) setState(() => _isFinishing = false);
    }
  }

  bool get _hasAnyConnected =>
      _isInstagramConnected || _isFacebookConnected || _isThreadsConnected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String t(String value) => VibrLocalizations.text(context, value);
    final trimmedBrandName = widget.brandName?.trim() ?? '';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Expanded(child: AuthBrand()),
                            TextButton(
                              key: const ValueKey('brand-social-connect-skip'),
                              onPressed: _isFinishing ? null : _complete,
                              child: Text(t('Lewati')),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Text(
                          t('Hubungkan akun\nsosial mediamu'),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontSize: 24,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          trimmedBrandName.isNotEmpty
                              ? '${t('Setup brand')} $trimmedBrandName ${t('selesai. Sambungkan akun sosial media sekarang, atau lewati dan atur nanti di menu Profil.')}'
                              : t(
                                  'Sambungkan akun media sosial untuk merekmu sekarang, atau lewati dan atur nanti di menu Profil.',
                                ),
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _OnboardingSocialCard(
                          cardKey: const ValueKey('onboarding-instagram-card'),
                          actionKey: const ValueKey('instagram-brand-connect'),
                          icon: Icons.camera_alt_outlined,
                          name: 'Instagram',
                          accountName: _instagramConnection.account,
                          isConnected: _isInstagramConnected,
                          isLoading: _isLoading || _isConnectingInstagram,
                          onConnect: () => _connect(
                            connection: _instagramConnection,
                            label: 'Instagram',
                            isConnecting: _isConnectingInstagram,
                            setConnecting: (v) => _isConnectingInstagram = v,
                            setConnected: (v) => _isInstagramConnected = v,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _OnboardingSocialCard(
                          cardKey: const ValueKey('onboarding-facebook-card'),
                          actionKey: const ValueKey('facebook-brand-connect'),
                          icon: Icons.facebook_rounded,
                          name: t('Halaman Facebook'),
                          accountName: _facebookConnection.account,
                          isConnected: _isFacebookConnected,
                          isLoading: _isLoading || _isConnectingFacebook,
                          onConnect: () => _connect(
                            connection: _facebookConnection,
                            label: 'Facebook',
                            isConnecting: _isConnectingFacebook,
                            setConnecting: (v) => _isConnectingFacebook = v,
                            setConnected: (v) => _isFacebookConnected = v,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _OnboardingSocialCard(
                          cardKey: const ValueKey('onboarding-threads-card'),
                          actionKey: const ValueKey('threads-brand-connect'),
                          icon: Icons.alternate_email_rounded,
                          name: 'Threads',
                          accountName: _threadsConnection.account,
                          isConnected: _isThreadsConnected,
                          isLoading: _isLoading || _isConnectingThreads,
                          onConnect: () => _connect(
                            connection: _threadsConnection,
                            label: 'Threads',
                            isConnecting: _isConnectingThreads,
                            setConnecting: (v) => _isConnectingThreads = v,
                            setConnected: (v) => _isThreadsConnected = v,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 10, 22, 12),
                  child: AuthPrimaryButton(
                    key: const ValueKey('brand-social-connect-continue'),
                    label: _hasAnyConnected ? 'Selesai' : 'Lanjutkan',
                    isLoading: _isFinishing,
                    onPressed: _complete,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingSocialCard extends StatelessWidget {
  const _OnboardingSocialCard({
    required this.cardKey,
    required this.actionKey,
    required this.icon,
    required this.name,
    required this.accountName,
    required this.isConnected,
    required this.isLoading,
    required this.onConnect,
  });

  final Key cardKey;
  final Key actionKey;
  final IconData icon;
  final String name;
  final String accountName;
  final bool isConnected;
  final bool isLoading;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    String t(String value) => VibrLocalizations.text(context, value);
    final trimmedAccount = accountName.trim();
    final statusText = isLoading
        ? t('Memeriksa koneksi...')
        : isConnected
        ? (trimmedAccount.isNotEmpty
              ? '$trimmedAccount · ${t('Terhubung')}'
              : t('Terhubung'))
        : t('Belum terhubung');

    return Container(
      key: cardKey,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isConnected
              ? AppColors.teal.withValues(alpha: 0.45)
              : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.surfaceRaised,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  statusText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isLoading
                        ? AppColors.muted
                        : isConnected
                        ? AppColors.teal
                        : AppColors.muted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            key: actionKey,
            onPressed: isLoading || isConnected ? null : onConnect,
            style: TextButton.styleFrom(
              minimumSize: Size.zero,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: isLoading
                ? Text(
                    t('Memproses...'),
                    style: const TextStyle(fontSize: 11, color: AppColors.muted),
                  )
                : Text(
                    t(isConnected ? 'Terhubung' : 'Hubungkan'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isConnected ? AppColors.teal : AppColors.accent,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
