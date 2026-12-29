import 'package:flutter/material.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import 'profile_photo.dart';
import 'profile_repository.dart';

// true = akun sudah terhapus di server.
Future<bool> showDeleteAccountDialog(
  BuildContext context, {
  ProfileRepository? repository,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DeleteAccountDialog(repository: repository),
    ) ??
    false;

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({this.repository});

  final ProfileRepository? repository;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  late final _repository = widget.repository ?? ProfileRepository();
  final _controller = TextEditingController();
  bool _deleting = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    if (widget.repository == null) _repository.close();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await _repository.deleteAccount();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _deleting = false;
        _error = error is ApiException ? error.message : '$error';
      });
      return;
    }
    try {
      await ProfilePhotoStore.clear();
    } catch (error) {
      debugPrint('Foto profil lokal gagal dihapus: $error');
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final word = VibrLocalizations.text(context, 'HAPUS');
    final confirmed = _controller.text.trim().toUpperCase() == word;
    return PopScope(
      canPop: !_deleting,
      child: AlertDialog(
        backgroundColor: colors.surface,
        scrollable: true,
        title: Text(VibrLocalizations.text(context, 'Hapus akun?')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              VibrLocalizations.text(
                context,
                'Profil, brand, jadwal, gambar, koneksi akun sosial, dan riwayat Asisten AI akan dihapus permanen. Postingan yang sudah tayang di media sosial tidak ikut terhapus.',
              ),
              style: TextStyle(color: colors.onSurfaceVariant, height: 1.4),
            ),
            const SizedBox(height: 16),
            Text(
              VibrLocalizations.text(
                context,
                'Ketik HAPUS untuk melanjutkan. Tindakan ini tidak bisa dibatalkan.',
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('delete-account-confirmation'),
              controller: _controller,
              enabled: !_deleting,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(hintText: word),
              onChanged: (_) => setState(() {}),
            ),
            if (_error case final error?) ...[
              const SizedBox(height: 12),
              Text(error, style: const TextStyle(color: AppColors.red)),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: _deleting ? null : () => Navigator.pop(context, false),
            child: Text(VibrLocalizations.text(context, 'Batal')),
          ),
          TextButton(
            key: const ValueKey('confirm-delete-account'),
            onPressed: confirmed && !_deleting ? _delete : null,
            style: TextButton.styleFrom(foregroundColor: AppColors.red),
            child: _deleting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(VibrLocalizations.text(context, 'Hapus permanen')),
          ),
        ],
      ),
    );
  }
}
