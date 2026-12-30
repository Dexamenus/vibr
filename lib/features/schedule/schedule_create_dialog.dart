import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/network/api_exception.dart';
import '../../core/network/user_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/top_toast.dart';
import '../auth/auth_flow.dart';
import '../media/media_repository.dart';
import '../social/social_account_repository.dart';
import 'schedule_repository.dart';

// Dialog create schedule (text-only MVP). Pakai: platform (pilih akun social
// yang sudah connect) + caption + date/time. Image upload belum di-wire.
//
// Return true kalau sukses create, false kalau user cancel atau gagal.
class ScheduleCreateDialog extends StatefulWidget {
  const ScheduleCreateDialog({super.key});

  @override
  State<ScheduleCreateDialog> createState() => _ScheduleCreateDialogState();

  static Future<bool> show(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => const ScheduleCreateDialog(),
    );
    return result ?? false;
  }
}

class _ScheduleCreateDialogState extends State<ScheduleCreateDialog> {
  final _accountsRepo = SocialAccountRepository();
  final _scheduleRepo = ScheduleRepository();
  final _mediaRepo = MediaRepository();
  final _titleCtrl = TextEditingController();
  final _captionCtrl = TextEditingController();
  List<SocialAccount> _accounts = const [];
  SocialAccount? _selectedAccount;
  DateTime _scheduledAt =
      DateTime.now().add(const Duration(hours: 1));
  bool _loadingAccounts = true;
  String? _loadError;
  bool _submitting = false;
  String? _brandId;

  // State foto yang dipilih (belum upload) — sekali submit baru di-upload ke MinIO.
  Uint8List? _pickedBytes;
  String? _pickedFilename;
  String? _pickedMimeType;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _accountsRepo.close();
    _scheduleRepo.close();
    _mediaRepo.close();
    _titleCtrl.dispose();
    _captionCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    debugPrint('[ScheduleDialog] _pickImage: calling FilePicker.pickFile');
    try {
      final picked = await FilePicker.pickFile(type: FileType.image);
      debugPrint('[ScheduleDialog] FilePicker returned: ${picked?.name}');
      if (picked == null) {
        if (mounted) {
          showTopToast(context, message: 'Tidak ada file dipilih.');
        }
        return;
      }
      final bytes = await picked.readAsBytes();
      debugPrint('[ScheduleDialog] Read ${bytes.length} bytes from ${picked.name}');
      if (bytes.length > 10 * 1024 * 1024) {
        if (!mounted) return;
        showTopToast(context, message: 'Foto maks 10 MB.');
        return;
      }
      if (!mounted) return;
      setState(() {
        _pickedBytes = bytes;
        _pickedFilename = picked.name;
        _pickedMimeType = _guessMime(picked.name);
      });
      showTopToast(context, message: 'Foto dipilih: ${picked.name}');
    } catch (e, st) {
      debugPrint('[ScheduleDialog] _pickImage ERROR: $e\n$st');
      if (!mounted) return;
      showTopToast(
        context,
        title: 'Gagal pilih foto',
        message: formatUserError(e),
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
    }
  }

  String _guessMime(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }

  Future<void> _bootstrap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final brandId = prefs.getString(AuthFlow.currentBrandIdPreferenceKey);
      if (brandId == null || brandId.isEmpty) {
        setState(() {
          _loadingAccounts = false;
          _loadError = 'Brand belum di-setup.';
        });
        return;
      }
      _brandId = brandId;
      final accounts = await _accountsRepo.listForBrand(brandId);
      if (!mounted) return;
      setState(() {
        _accounts = accounts;
        _selectedAccount = accounts.isEmpty ? null : accounts.first;
        _loadingAccounts = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingAccounts = false;
        _loadError = formatUserError(error);
      });
    }
  }

  Future<void> _pickDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _scheduledAt,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt),
    );
    if (pickedTime == null) return;
    setState(() {
      _scheduledAt = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
    });
  }

  Future<bool> _validateAndPrepare() async {
    if (_selectedAccount == null) {
      showTopToast(context, message: 'Pilih akun sosial dulu.');
      return false;
    }
    if (_titleCtrl.text.trim().isEmpty) {
      showTopToast(context, message: 'Judul wajib diisi.');
      return false;
    }
    if (_captionCtrl.text.trim().isEmpty) {
      showTopToast(context, message: 'Caption wajib diisi.');
      return false;
    }
    return true;
  }

  Future<void> _submit({required bool publishNow}) async {
    if (!await _validateAndPrepare()) return;
    if (!publishNow && _scheduledAt.isBefore(DateTime.now())) {
      showTopToast(context, message: 'Jadwal harus di masa depan.');
      return;
    }

    setState(() => _submitting = true);
    try {
      // Upload foto dulu (kalau ada) → dapat mediaId.
      List<String>? mediaIds;
      if (_pickedBytes != null &&
          _pickedFilename != null &&
          _pickedMimeType != null) {
        debugPrint('[ScheduleDialog] Uploading ${_pickedBytes!.length} bytes...');
        final mediaId = await _mediaRepo.uploadImage(
          brandId: _brandId!,
          bytes: _pickedBytes!,
          filename: _pickedFilename!,
          mimeType: _pickedMimeType!,
        );
        debugPrint('[ScheduleDialog] Upload success, mediaId=$mediaId');
        mediaIds = [mediaId];
      }

      // Buat schedule dulu. Kalau publish sekarang, scheduledAt = now biar
      // backend validate OK (status=scheduled).
      final whenToSchedule = publishNow
          ? DateTime.now().add(const Duration(seconds: 10))
          : _scheduledAt;
      final created = await _scheduleRepo.create(
        brandId: _brandId!,
        socialAccountId: _selectedAccount!.id,
        title: _titleCtrl.text.trim(),
        caption: _captionCtrl.text.trim(),
        scheduledAt: whenToSchedule,
        mediaAssetIds: mediaIds,
      );

      if (publishNow) {
        // Force immediate publish lewat endpoint publish-now (bypass scheduler).
        await _scheduleRepo.publishNow(created.id);
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      showTopToast(
        context,
        title: publishNow ? 'Gagal publish' : 'Gagal buat jadwal',
        message: formatUserError(error),
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
    } catch (error) {
      if (!mounted) return;
      showTopToast(
        context,
        title: publishNow ? 'Gagal publish' : 'Gagal buat jadwal',
        message: formatUserError(error),
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      backgroundColor: theme.colorScheme.surface,
      title: const Text('Jadwalkan Postingan'),
      content: _buildContent(theme),
      actions: [
        TextButton(
          onPressed:
              _submitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        OutlinedButton(
          onPressed: _submitting ? null : () => _submit(publishNow: true),
          child: const Text('Publish Sekarang'),
        ),
        FilledButton(
          onPressed: _submitting ? null : () => _submit(publishNow: false),
          child: _submitting
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Jadwalkan'),
        ),
      ],
    );
  }

  Widget _buildContent(ThemeData theme) {
    if (_loadingAccounts) {
      return const SizedBox(
        height: 80,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_loadError != null) {
      return Text(_loadError!, style: TextStyle(color: AppColors.red));
    }
    if (_accounts.isEmpty) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Belum ada akun sosial yang terhubung.'),
          const SizedBox(height: 8),
          Text(
            'Hubungkan FB/IG/Threads dulu dari Profile → Koneksi.',
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      );
    }

    return SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Akun sosial'),
            const SizedBox(height: 4),
            DropdownButtonFormField<SocialAccount>(
              initialValue: _selectedAccount,
              isExpanded: true,
              items: [
                for (final a in _accounts)
                  DropdownMenuItem(
                    value: a,
                    child: Text(
                      '${_labelPlatform(a.platform)} · ${a.displayName ?? a.handle}',
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _selectedAccount = v),
            ),
            const SizedBox(height: 16),
            const Text('Judul'),
            const SizedBox(height: 4),
            TextField(
              controller: _titleCtrl,
              maxLength: 150,
              decoration: const InputDecoration(
                hintText: 'Nama singkat postingan (internal)',
              ),
            ),
            const SizedBox(height: 8),
            const Text('Caption'),
            const SizedBox(height: 4),
            TextField(
              controller: _captionCtrl,
              maxLines: 4,
              maxLength: 2200,
              decoration: const InputDecoration(
                hintText: 'Caption yang akan di-post ke social media',
              ),
            ),
            const SizedBox(height: 8),
            const Text('Foto (opsional)'),
            const SizedBox(height: 4),
            if (_pickedBytes != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      _pickedBytes!,
                      height: 140,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _pickedFilename ?? '',
                          style: TextStyle(
                              color: AppColors.muted, fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() {
                          _pickedBytes = null;
                          _pickedFilename = null;
                          _pickedMimeType = null;
                        }),
                        child: const Text('Hapus'),
                      ),
                    ],
                  ),
                ],
              )
            else
              OutlinedButton.icon(
                onPressed: _submitting ? null : _pickImage,
                icon: const Icon(Icons.image_outlined),
                label: const Text('Pilih foto'),
              ),
            const SizedBox(height: 8),
            const Text('Jadwal'),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    DateFormat('EEE, d MMM yyyy · HH:mm')
                        .format(_scheduledAt),
                  ),
                ),
                TextButton(
                  onPressed: _pickDateTime,
                  child: const Text('Ubah'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _labelPlatform(String raw) {
    switch (raw) {
      case 'facebook':
        return 'Facebook';
      case 'instagram':
        return 'Instagram';
      case 'threads':
        return 'Threads';
      default:
        return raw;
    }
  }
}
