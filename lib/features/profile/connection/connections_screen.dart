import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/localization/vibr_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/status_pill.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../../shared/widgets/top_toast.dart';
import '../../social/facebook_connection_dialogs.dart';
import '../../social/facebook_demo_connection.dart';
import '../../social/instagram_connection_dialogs.dart';
import '../../social/instagram_demo_connection.dart';

class ConnectionsScreen extends StatefulWidget {
  const ConnectionsScreen({super.key});

  @override
  State<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends State<ConnectionsScreen> {
  final _facebookConnection = FacebookDemoConnection();
  final _instagramConnection = InstagramDemoConnection();
  bool _isFacebookConnected = false;
  bool _isInstagramConnected = false;
  bool _isThreadsConnected = false;
  bool _isTikTokConnected = false;
  bool _isLoading = true;
  bool _isConnectingFacebook = false;
  bool _isConnectingInstagram = false;

  @override
  void initState() {
    super.initState();
    _loadConnection();
  }

  Future<void> _loadConnection() async {
    final facebookConnected = await _facebookConnection.load();
    final instagramConnected = await _instagramConnection.load();
    final preferences = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _isFacebookConnected = facebookConnected;
        _isInstagramConnected = instagramConnected;
        _isThreadsConnected =
            preferences.getBool('vibr.threads_demo_connected') ?? false;
        _isTikTokConnected =
            preferences.getBool('vibr.tiktok_demo_connected') ?? false;
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleAdditionalConnection({
    required String platform,
    required String preferenceKey,
    required bool isConnected,
    required ValueChanged<bool> onChanged,
  }) async {
    final nextState = !isConnected;
    final shouldUpdate = await showDialog<bool>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        String t(String value) => VibrLocalizations.text(context, value);
        return AlertDialog(
          key: ValueKey('$preferenceKey-dialog'),
          backgroundColor: theme.colorScheme.surface,
          title: Text(
            '${t(nextState ? 'Hubungkan' : 'Putuskan koneksi')} $platform?',
            style: TextStyle(color: theme.colorScheme.onSurface),
          ),
          content: Text(
            t(
              'Koneksi demo disimpan di perangkat ini. Akun asli tidak diakses.',
            ),
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(t('Batal')),
            ),
            FilledButton(
              key: ValueKey('$preferenceKey-confirm'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(t(nextState ? 'Hubungkan' : 'Putuskan')),
            ),
          ],
        );
      },
    );
    if (shouldUpdate != true) return;

    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setBool(preferenceKey, nextState);
    if (!mounted) return;
    if (!saved) {
      showTopToast(
        context,
        title: VibrLocalizations.text(context, 'Koneksi belum tersimpan'),
        message: VibrLocalizations.text(context, 'Coba lagi beberapa saat.'),
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
      return;
    }

    onChanged(nextState);
    showTopToast(
      context,
      message:
          '$platform ${VibrLocalizations.text(context, nextState ? 'berhasil terhubung dalam mode demo.' : 'berhasil diputuskan.')}',
      icon: nextState ? Icons.check_circle_outline_rounded : Icons.link_off,
      iconColor: nextState ? AppColors.teal : AppColors.amber,
    );
  }

  Future<void> _connectInstagram() async {
    if (_isConnectingInstagram || _isLoading) return;
    setState(() => _isConnectingInstagram = true);
    try {
      final alreadyConnected = _instagramConnection.connected;
      final connected = await ensureInstagramConnected(
        context,
        _instagramConnection,
      );
      if (!mounted) return;
      setState(() => _isInstagramConnected = connected);
      if (alreadyConnected && connected) {
        showTopToast(
          context,
          title: VibrLocalizations.text(context, 'Instagram sudah terhubung'),
          message: VibrLocalizations.text(
            context,
            'Akun demo ${_instagramConnection.account} sudah siap.',
          ),
          icon: Icons.check_circle_outline_rounded,
          iconColor: AppColors.teal,
        );
      }
    } finally {
      if (mounted) setState(() => _isConnectingInstagram = false);
    }
  }

  Future<void> _connectFacebook() async {
    if (_isConnectingFacebook || _isLoading) return;
    setState(() => _isConnectingFacebook = true);
    try {
      final alreadyConnected = _facebookConnection.connected;
      final connected = await ensureFacebookConnected(
        context,
        _facebookConnection,
      );
      if (!mounted) return;
      setState(() => _isFacebookConnected = connected);
      if (alreadyConnected && connected) {
        showTopToast(
          context,
          title: VibrLocalizations.text(context, 'Facebook sudah terhubung'),
          message: VibrLocalizations.text(
            context,
            'Halaman demo ${_facebookConnection.account} sudah siap.',
          ),
          icon: Icons.check_circle_outline_rounded,
          iconColor: AppColors.teal,
        );
      }
    } finally {
      if (mounted) setState(() => _isConnectingFacebook = false);
    }
  }

  Future<void> _disconnectInstagram() async {
    final shouldDisconnect = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('disconnect-instagram-dialog'),
        backgroundColor: Theme.of(context).colorScheme.surface,
        icon: const Icon(
          Icons.link_off_rounded,
          color: AppColors.red,
          size: 28,
        ),
        title: Text(
          VibrLocalizations.text(context, 'Putuskan Instagram?'),
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
        content: Text(
          VibrLocalizations.text(
            context,
            'Akun demo tidak lagi ditampilkan sebagai terhubung. Kamu bisa menghubungkannya kembali kapan saja.',
          ),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            key: const ValueKey('cancel-instagram-disconnect'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(VibrLocalizations.text(context, 'Batal')),
          ),
          FilledButton(
            key: const ValueKey('confirm-instagram-disconnect'),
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
    if (shouldDisconnect != true) return;

    final disconnected = await _instagramConnection.disconnect();
    if (!mounted) return;
    if (!disconnected) {
      showTopToast(
        context,
        title: VibrLocalizations.text(context, 'Koneksi belum diputus'),
        message: VibrLocalizations.text(context, 'Coba lagi beberapa saat.'),
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
      return;
    }
    setState(() => _isInstagramConnected = false);
    showTopToast(
      context,
      title: VibrLocalizations.text(context, 'Instagram terputus'),
      message: VibrLocalizations.text(
        context,
        'Akun demo berhasil diputuskan dari ruang kerjamu.',
      ),
      icon: Icons.link_off_rounded,
      iconColor: AppColors.amber,
    );
  }

  Future<void> _disconnectFacebook() async {
    final shouldDisconnect = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('disconnect-facebook-dialog'),
        backgroundColor: Theme.of(context).colorScheme.surface,
        icon: const Icon(
          Icons.link_off_rounded,
          color: AppColors.red,
          size: 28,
        ),
        title: Text(
          VibrLocalizations.text(context, 'Putuskan Facebook?'),
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
        content: Text(
          VibrLocalizations.text(
            context,
            'Halaman demo tidak lagi ditampilkan sebagai terhubung. Kamu bisa menghubungkannya kembali kapan saja.',
          ),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            key: const ValueKey('cancel-facebook-disconnect'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(VibrLocalizations.text(context, 'Batal')),
          ),
          FilledButton(
            key: const ValueKey('confirm-facebook-disconnect'),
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
    if (shouldDisconnect != true) return;

    final disconnected = await _facebookConnection.disconnect();
    if (!mounted) return;
    if (!disconnected) {
      showTopToast(
        context,
        title: 'Koneksi belum diputus',
        message: 'Coba lagi beberapa saat.',
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
      return;
    }
    setState(() => _isFacebookConnected = false);
    showTopToast(
      context,
      title: 'Facebook terputus',
      message: 'Halaman demo berhasil diputuskan dari ruang kerjamu.',
      icon: Icons.link_off_rounded,
      iconColor: AppColors.amber,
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
        ? '@zahirastudio'
        : t('Belum ditautkan');
    final tikTokAccount = _isTikTokConnected
        ? '@zahirastudio'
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
                  t('Kelola aplikasi yang terhubung ke ruang kerja Anda.'),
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
                    Text(t('Mode demo'), style: theme.textTheme.bodySmall),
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
                      ? _disconnectInstagram
                      : _connectInstagram,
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
                      ? _disconnectFacebook
                      : _connectFacebook,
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
                  isLoading: _isLoading,
                  onAction: () => _toggleAdditionalConnection(
                    platform: 'Threads',
                    preferenceKey: 'vibr.threads_demo_connected',
                    isConnected: _isThreadsConnected,
                    onChanged: (value) =>
                        setState(() => _isThreadsConnected = value),
                  ),
                ),
                const SizedBox(height: 16),
                _buildConnectionCard(
                  key: const ValueKey('tiktok-connection-card'),
                  actionKey: const ValueKey('tiktok-connection-action'),
                  icon: Icons.music_note_rounded,
                  platform: 'TikTok',
                  accountName: _isLoading
                      ? t('Memeriksa koneksi...')
                      : tikTokAccount,
                  isConnected: _isTikTokConnected,
                  isLoading: _isLoading,
                  onAction: () => _toggleAdditionalConnection(
                    platform: 'TikTok',
                    preferenceKey: 'vibr.tiktok_demo_connected',
                    isConnected: _isTikTokConnected,
                    onChanged: (value) =>
                        setState(() => _isTikTokConnected = value),
                  ),
                ),
                const SizedBox(height: 24),
                const SizedBox(height: 16),
                Text(
                  t(
                    'Sambungkan akun sosial untuk menyiapkan saluran konten merek Anda.',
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
                            'Koneksi yang ditampilkan di sini disimulasikan secara lokal. Aplikasi tidak meminta kata sandi atau mengakses akun asli.',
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
                    isConnected ? 'Terhubung · Demo' : 'Belum terhubung',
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
