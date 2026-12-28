import 'package:flutter/material.dart';

import '../../../core/localization/vibr_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/status_pill.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../../shared/widgets/top_toast.dart';
import '../../social/backend_social_connection.dart';
import '../../social/social_account_repository.dart';
import '../../social/social_connect_steps_dialog.dart';

class ConnectionsScreen extends StatefulWidget {
  const ConnectionsScreen({super.key});

  @override
  State<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends State<ConnectionsScreen> {
  final _facebookConnection = BackendSocialConnection(
    platform: SocialPlatform.facebook,
  );
  final _instagramConnection = BackendSocialConnection(
    platform: SocialPlatform.instagram,
  );
  final _threadsConnection = BackendSocialConnection(
    platform: SocialPlatform.threads,
  );
  bool _isFacebookConnected = false;
  bool _isInstagramConnected = false;
  bool _isThreadsConnected = false;
  bool _isLoading = true;
  bool _isConnectingFacebook = false;
  bool _isConnectingInstagram = false;
  bool _isConnectingThreads = false;

  @override
  void initState() {
    super.initState();
    _loadConnection();
  }

  @override
  void dispose() {
    _facebookConnection.close();
    _instagramConnection.close();
    _threadsConnection.close();
    super.dispose();
  }

  Future<void> _loadConnection() async {
    final results = await Future.wait([
      _facebookConnection.load(),
      _instagramConnection.load(),
      _threadsConnection.load(),
    ]);
    if (mounted) {
      setState(() {
        _isFacebookConnected = results[0];
        _isInstagramConnected = results[1];
        _isThreadsConnected = results[2];
        _isLoading = false;
      });
    }
  }

  Future<void> _connect({
    required BackendSocialConnection conn,
    required String label,
    required void Function(bool) setConnecting,
    required void Function(bool) setConnected,
    required bool isConnecting,
  }) async {
    if (isConnecting || _isLoading) return;
    final shouldContinue = await showSocialConnectStepsDialog(
      context,
      platform: conn.platform,
    );
    if (!shouldContinue || !mounted) return;

    setState(() => setConnecting(true));
    try {
      final ok = await conn.authorize();
      if (!mounted) return;
      setState(() => setConnected(ok));
      showTopToast(
        context,
        title: ok ? '$label terhubung' : '$label belum terhubung',
        message: ok
            ? 'Akun ${conn.account} siap digunakan.'
            : (conn.lastError ?? 'Otorisasi dibatalkan atau gagal.'),
        icon: ok
            ? Icons.check_circle_outline_rounded
            : Icons.error_outline_rounded,
        iconColor: ok ? AppColors.teal : AppColors.red,
      );
    } finally {
      if (mounted) setState(() => setConnecting(false));
    }
  }

  Future<void> _disconnect({
    required BackendSocialConnection conn,
    required String label,
    required void Function(bool) setConnected,
  }) async {
    final confirmed = await _confirmDisconnect(label);
    if (confirmed != true) return;
    final ok = await conn.disconnect();
    if (!mounted) return;
    if (ok) {
      setState(() => setConnected(false));
      showTopToast(
        context,
        title: '$label terputus',
        message: 'Akun berhasil diputuskan.',
        icon: Icons.link_off_rounded,
        iconColor: AppColors.amber,
      );
    } else {
      showTopToast(
        context,
        title: 'Koneksi belum diputus',
        message: 'Coba lagi beberapa saat.',
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
    }
  }

  Future<bool?> _confirmDisconnect(String label) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        icon: const Icon(
          Icons.link_off_rounded,
          color: AppColors.red,
          size: 28,
        ),
        title: Text(
          'Putuskan $label?',
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
        content: Text(
          'Akun akan diputus dari ruang kerja. Kamu bisa menghubungkannya kembali kapan saja.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(VibrLocalizations.text(context, 'Batal')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: Colors.white,
            ),
            child: Text(VibrLocalizations.text(context, 'Putuskan')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String t(String value) => VibrLocalizations.text(context, value);
    final instagramAccount = _isInstagramConnected
        ? _instagramConnection.account
        : t('Belum ditautkan');
    final facebookAccount = _isFacebookConnected
        ? _facebookConnection.account
        : t('Belum ditautkan');
    final threadsAccount = _isThreadsConnected
        ? _threadsConnection.account
        : t('Belum ditautkan');

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        titleSpacing: 0,
        leading: IconButton(
          tooltip: t('Kembali'),
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(t('Koneksi')),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: SizedBox(
            width: constraints.maxWidth.clamp(0, 720).toDouble(),
            child: ListView(
              padding: EdgeInsets.symmetric(
                horizontal: constraints.maxWidth < 420 ? 16 : 24,
                vertical: 8,
              ),
              children: [
                Text(
                  t('Kelola akun media sosial yang terhubung ke brand Anda.'),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      t('Akun terhubung'),
                      style: theme.textTheme.bodyMedium,
                    ),
                    Text(t('Server VIBR'), style: theme.textTheme.bodySmall),
                  ],
                ),
                const SizedBox(height: 12),
                _buildConnectionCard(
                  key: const ValueKey('instagram-connection-card'),
                  actionKey: const ValueKey('instagram-connection-action'),
                  icon: Icons.camera_alt_outlined,
                  platform: 'Instagram',
                  accountName: _isLoading
                      ? t('Memeriksa koneksi...')
                      : instagramAccount,
                  isConnected: _isInstagramConnected,
                  isLoading: _isLoading || _isConnectingInstagram,
                  onAction: _isInstagramConnected
                      ? () => _disconnect(
                          conn: _instagramConnection,
                          label: 'Instagram',
                          setConnected: (v) => _isInstagramConnected = v,
                        )
                      : () => _connect(
                          conn: _instagramConnection,
                          label: 'Instagram',
                          setConnecting: (v) => _isConnectingInstagram = v,
                          setConnected: (v) => _isInstagramConnected = v,
                          isConnecting: _isConnectingInstagram,
                        ),
                ),
                const SizedBox(height: 16),
                _buildConnectionCard(
                  key: const ValueKey('facebook-connection-card'),
                  actionKey: const ValueKey('facebook-connection-action'),
                  icon: Icons.facebook_rounded,
                  platform: t('Halaman Facebook'),
                  accountName: _isLoading
                      ? t('Memeriksa koneksi...')
                      : facebookAccount,
                  isConnected: _isFacebookConnected,
                  isLoading: _isLoading || _isConnectingFacebook,
                  onAction: _isFacebookConnected
                      ? () => _disconnect(
                          conn: _facebookConnection,
                          label: 'Facebook',
                          setConnected: (v) => _isFacebookConnected = v,
                        )
                      : () => _connect(
                          conn: _facebookConnection,
                          label: 'Facebook',
                          setConnecting: (v) => _isConnectingFacebook = v,
                          setConnected: (v) => _isFacebookConnected = v,
                          isConnecting: _isConnectingFacebook,
                        ),
                ),
                const SizedBox(height: 16),
                _buildConnectionCard(
                  key: const ValueKey('threads-connection-card'),
                  actionKey: const ValueKey('threads-connection-action'),
                  icon: Icons.alternate_email_rounded,
                  platform: 'Threads',
                  accountName: _isLoading
                      ? t('Memeriksa koneksi...')
                      : threadsAccount,
                  isConnected: _isThreadsConnected,
                  isLoading: _isLoading || _isConnectingThreads,
                  onAction: _isThreadsConnected
                      ? () => _disconnect(
                          conn: _threadsConnection,
                          label: 'Threads',
                          setConnected: (v) => _isThreadsConnected = v,
                        )
                      : () => _connect(
                          conn: _threadsConnection,
                          label: 'Threads',
                          setConnecting: (v) => _isConnectingThreads = v,
                          setConnected: (v) => _isThreadsConnected = v,
                          isConnecting: _isConnectingThreads,
                        ),
                ),
                const SizedBox(height: 24),
                Text(
                  t(
                    'Sambungkan akun sosial untuk menerbitkan konten ke saluran brand Anda.',
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.5,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.dividerColor),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: theme.colorScheme.onSurfaceVariant,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          t(
                            'Semua koneksi diotorisasi melalui server VIBR dan menggunakan API resmi masing-masing platform. Kata sandi tidak pernah diminta.',
                          ),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConnectionCard({
    required Key key,
    required Key actionKey,
    required IconData icon,
    required String platform,
    required String accountName,
    required bool isConnected,
    required VoidCallback onAction,
    bool isLoading = false,
  }) {
    return SurfaceCard(
      key: key,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: Theme.of(context).colorScheme.onSurface,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        platform,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        accountName,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            color: Theme.of(context).dividerColor.withValues(alpha: 0.5),
            indent: 16,
            endIndent: 16,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                StatusPill(
                  label: VibrLocalizations.text(
                    context,
                    isConnected ? 'Terhubung' : 'Belum terhubung',
                  ),
                  color: isConnected ? AppColors.teal : AppColors.amber,
                ),
                TextButton(
                  key: actionKey,
                  onPressed: isLoading ? null : onAction,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: isLoading
                      ? Text(
                          VibrLocalizations.text(context, 'Memproses...'),
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                            fontSize: 11,
                          ),
                        )
                      : Text(
                          VibrLocalizations.text(
                            context,
                            isConnected ? 'Putuskan koneksi' : 'Hubungkan',
                          ),
                          style: TextStyle(
                            color: isConnected
                                ? AppColors.red
                                : Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
