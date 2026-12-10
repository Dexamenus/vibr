import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/localization/vibr_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/show_demo_message.dart';
import '../../../shared/widgets/surface_card.dart';
import '../../../shared/widgets/top_toast.dart';
import '../profile_photo.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final TextEditingController _nameController = TextEditingController(
    text: 'Faizal Isman',
  );
  final TextEditingController _emailController = TextEditingController(
    text: 'isman.faizal2006@gmail.com',
  );
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    // Menambahkan listener agar UI di kartu profil atas ter-update real-time saat mengetik
    _nameController.addListener(() => setState(() {}));
    _emailController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _handleChangePhoto() async {
    try {
      final image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (image == null || !mounted) return;

      await ProfilePhotoStore.save(image);
      if (!mounted) return;
      showTopToast(context, message: 'Foto profil berhasil diperbarui.');
    } on ProfilePhotoTooLargeException {
      if (mounted) {
        showDemoMessage(context, 'Ukuran foto profil maksimal 10 MB.');
      }
    } on PlatformException catch (error) {
      if (mounted) {
        showDemoMessage(
          context,
          error.message ?? 'Tidak dapat membuka galeri.',
        );
      }
    } on FileSystemException {
      if (mounted) showDemoMessage(context, 'Foto profil gagal disimpan.');
    } on StateError {
      if (mounted) showDemoMessage(context, 'Foto profil gagal disimpan.');
    }
  }

  void _handleSaveChanges() {
    FocusScope.of(context).unfocus();
    showTopToast(context, message: 'Perubahan profil berhasil disimpan');
    Navigator.pop(context, ProfilePhotoStore.photoPath.value);
  }

  // Helper untuk mendapatkan inisial dari nama (Maksimal 2 huruf)
  String _getInitials(String name) {
    if (name.trim().isEmpty) return 'FI';
    List<String> nameParts = name.trim().split(' ');
    if (nameParts.length > 1) {
      return '${nameParts[0][0]}${nameParts[1][0]}'.toUpperCase();
    }
    return nameParts[0]
        .substring(0, nameParts[0].length >= 2 ? 2 : 1)
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = (String value) => VibrLocalizations.text(context, value);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        titleSpacing: 0, // Agar teks judul lebih rapat dengan tombol kembali seperti di desain
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(t('Profil')),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: SizedBox(
            width: constraints.maxWidth.clamp(0, 720).toDouble(),
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.symmetric(
                      horizontal: constraints.maxWidth < 420 ? 16 : 24,
                      vertical: 12,
                    ),
                    children: [
                      Text(
                        t('Kelola nama, email, dan foto profil Anda.'),
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 24),
                      SurfaceCard(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            InkWell(
                              key: const ValueKey('edit-profile-photo-action'),
                              onTap: _handleChangePhoto,
                              customBorder: const CircleBorder(),
                              child: ProfileAvatar(
                                initials: _getInitials(_nameController.text),
                                radius: 32,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _nameController.text.isEmpty
                                        ? t('Nama Kosong')
                                        : _nameController.text,
                                    style: theme.textTheme.titleMedium,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _emailController.text.isEmpty
                                        ? t('Email kosong')
                                        : _emailController.text,
                                    style: theme.textTheme.bodyMedium,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 8),
                                  InkWell(
                                    key: const ValueKey(
                                      'edit-profile-change-photo',
                                    ),
                                    onTap: _handleChangePhoto,
                                    child: Text(
                                      t('Ubah foto'),
                                      style: TextStyle(
                                        color: theme.colorScheme.primary,
                                        fontWeight: FontWeight.w500,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        t('Informasi pribadi'),
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 16),
                      AppTextField(
                        label: t('Nama'),
                        hint: t('Masukkan nama Anda'),
                        controller: _nameController,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 20),
                      AppTextField(
                        label: t('Alamat email'),
                        hint: t('Masukkan email Anda'),
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _handleSaveChanges(),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t('Gunakan alamat email yang dapat Anda akses.'),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        t(
                          'Opsi langganan dan akun Anda dikelola secara terpisah di Akun.',
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    border: Border(top: BorderSide(color: theme.dividerColor)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        constraints.maxWidth < 420 ? 16 : 24,
                        12,
                        constraints.maxWidth < 420 ? 16 : 24,
                        12,
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton(
                          onPressed: _handleSaveChanges,
                          child: Text(t('Simpan perubahan')),
                        ),
                      ),
                    ),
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
