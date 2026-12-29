import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/info_dialog.dart';
import '../../shared/widgets/option_group.dart';
import '../../shared/widgets/show_demo_message.dart';
import 'create_options.dart';
import 'creation_form_controller.dart';

// bikin form buat bikin gambar pake AI, termasuk prompt, style, tone, ratio, dan referensi gambar.
/// Prompt, style/tone/ratio choices and an optional reference image.
class CreationForm extends StatelessWidget {
  CreationForm({
    super.key,
    required this.controller,
    this.showReference = true,
  });

  final CreationFormController controller;
  final bool showReference;
  // ImagePicker (paket image_picker): untuk memilih gambar dari galeri.
  final _picker = ImagePicker();

  // async/await: memilih gambar butuh waktu, jadi ditunggu tanpa membekukan layar.
  // Hanya 1 gambar; kalau sudah ada muncul popup batas.
  Future<void> _pickReference(BuildContext context) async {
    if (controller.references.length >= CreationFormController.maxReferences) {
      await _showLimitDialog(context);
      return;
    }
    // try-catch: kalau galeri gagal dibuka, tampil pesan dan app tidak crash.
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 90,
      );
      if (picked == null) return;
      controller.addReferences([await picked.readAsBytes()]);
    } catch (_) {
      if (!context.mounted) return;
      showDemoMessage(
        context,
        'Galerinya nggak bisa dibuka nih, coba lagi ya.',
      );
    }
  }

  // Popup (AlertDialog) pemberitahuan batas referensi.
  Future<void> _showLimitDialog(BuildContext context) {
    return showInfoDialog(
      context,
      icon: Icons.image_not_supported_outlined,
      iconColor: AppColors.amber,
      title: VibrLocalizations.text(context, 'Batas referensi tercapai'),
      message:
          '${VibrLocalizations.text(context, 'Maksimal')} '
          '${CreationFormController.maxReferences} '
          '${VibrLocalizations.text(context, 'gambar referensi. Hapus satu dulu untuk menambahkan lagi.')}',
      buttonLabel: VibrLocalizations.text(context, 'Oke, paham'),
    );
  }

  @override
  Widget build(BuildContext context) {
    // ListenableBuilder: bagian form ini digambar ulang otomatis tiap controller memanggil notifyListeners().
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final references = controller.references;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionLabel(VibrLocalizations.text(context, 'Prompt kamu')),
            const SizedBox(height: 10),
            // TextField: input teks. controller menyimpan isinya, error menampilkan pesan validasi (wajib diisi).
            TextField(
              controller: controller.promptController,
              minLines: 5,
              maxLines: 5,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: VibrLocalizations.text(
                  context,
                  'Ceritain apa yang mau kamu bikin...',
                ),
                error: controller.promptError == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 18,
                              color: AppColors.red,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                VibrLocalizations.text(
                                  context,
                                  controller.promptError!,
                                ),
                                style: const TextStyle(
                                  color: AppColors.red,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
            // OptionGroup (widget buatan sendiri): label + deretan pilihan.
            // Dipakai berulang untuk Gaya visual, Gaya bahasa, Rotasi, dan Rasio.
            OptionGroup(
              label: VibrLocalizations.text(context, 'Gaya visual'),
              options: CreateOptions.styles,
              selected: controller.style,
              onSelected: (v) => controller.style = v,
            ),
            OptionGroup(
              label: VibrLocalizations.text(context, 'Gaya bahasa'),
              options: CreateOptions.tones,
              selected: controller.tone,
              onSelected: (v) => controller.tone = v,
            ),
            OptionGroup(
              label: VibrLocalizations.text(context, 'Rotasi gambar'),
              options: CreateOptions.rotations,
              selected: controller.rotation,
              onSelected: (v) => controller.rotation = v,
            ),
            OptionGroup(
              label: VibrLocalizations.text(context, 'Rasio gambar'),
              // Daftar rasio berubah sesuai rotasi (Potret / Lanskap).
              options: CreateOptions.ratiosFor(controller.rotation),
              selected: controller.ratio,
              onSelected: (v) => controller.ratio = v,
            ),
            if (showReference) ...[
              const SizedBox(height: 22),
              // Tombol tambah referensi dibuat selebar layar (width: double.infinity).
              SizedBox(
                width: double.infinity,
                height: 54,
                child: OutlinedButton.icon(
                  onPressed: () => _pickReference(context),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: Text(
                    VibrLocalizations.text(
                      context,
                      'Tambah gambar / referensi',
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.onSurface,
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    side: BorderSide(color: Theme.of(context).dividerColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
            // Thumbnail hanya tampil kalau sudah ada referensi. '...[' = menyisipkan beberapa widget sekaligus.
            if (references.isNotEmpty) ...[
              const SizedBox(height: 14),
              // Wrap: thumbnail berderet ke samping dan otomatis turun baris kalau tidak muat.
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  // collection-for: membuat satu thumbnail untuk setiap gambar di list references.
                  for (var i = 0; i < references.length; i++)
                    _ReferenceThumbnail(
                      bytes: references[i],
                      onRemove: () => controller.removeReferenceAt(i),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

// tutup tombol tambah referensi, thumbnail referensi, dan tombol hapus thumbnail referensi
class _ReferenceThumbnail extends StatelessWidget {
  const _ReferenceThumbnail({required this.bytes, required this.onRemove});

  final Uint8List bytes;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    // Stack: menumpuk gambar dan tombol X (Positioned menaruh X di pojok kanan atas).
    return SizedBox.square(
      dimension: 76,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            // ClipRRect: potong gambar dengan sudut membulat.
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              // Image.memory: menampilkan gambar dari data byte di memori.
              child: Image.memory(bytes, fit: BoxFit.cover),
            ),
          ),
          Positioned(
            top: -6,
            right: -6,
            child: Material(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              shape: CircleBorder(
                side: BorderSide(color: Theme.of(context).dividerColor),
              ),
              // InkWell: tombol X bisa ditekan, memanggil onRemove untuk menghapus referensi.
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
