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

/// Prompt, style/tone/aspect-ratio dropdowns, and an optional reference image.
class CreationForm extends StatelessWidget {
  CreationForm({
    super.key,
    required this.controller,
    this.showReference = true,
  });

  final CreationFormController controller;
  final bool showReference;
  final _picker = ImagePicker();

  Future<void> _pickReference(BuildContext context) async {
    if (controller.references.length >= CreationFormController.maxReferences) {
      await _showLimitDialog(context);
      return;
    }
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final references = controller.references;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionLabel(VibrLocalizations.text(context, 'Prompt kamu')),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('creation-prompt-field'),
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
            const SizedBox(height: 20),
            _DropdownOptionField(
              dropdownKey: const ValueKey('creation-style-dropdown'),
              label:
                  '${VibrLocalizations.text(context, 'Gaya visual')} (${VibrLocalizations.text(context, 'Opsional')})',
              value: controller.style,
              items: [
                for (final style in CreateOptions.styles)
                  DropdownMenuItem(
                    value: style,
                    child: Text(
                      style,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) controller.style = value;
              },
            ),
            const SizedBox(height: 16),
            _DropdownOptionField(
              dropdownKey: const ValueKey('creation-tone-dropdown'),
              label:
                  '${VibrLocalizations.text(context, 'Gaya bahasa')} (${VibrLocalizations.text(context, 'Opsional')})',
              value: controller.tone,
              items: [
                for (final tone in CreateOptions.tones)
                  DropdownMenuItem(
                    value: tone,
                    child: Text(
                      tone,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) controller.tone = value;
              },
            ),
            const SizedBox(height: 16),
            _DropdownOptionField(
              dropdownKey: const ValueKey('creation-ratio-dropdown'),
              label: VibrLocalizations.text(context, 'Rasio gambar'),
              value: controller.ratio,
              items: [
                for (final option in CreateOptions.aspectRatios)
                  DropdownMenuItem(
                    value: option.value,
                    child: Text(
                      option.label,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) controller.ratio = value;
              },
            ),
            if (showReference) ...[
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: OutlinedButton.icon(
                  key: const ValueKey('add-reference-image-button'),
                  onPressed: () => _pickReference(context),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: Text(
                    VibrLocalizations.text(
                      context,
                      'Tambah gambar / referensi',
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.onSurface,
                    backgroundColor: colors.surfaceContainerHighest,
                    side: BorderSide(color: theme.dividerColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
            if (references.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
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

class _DropdownOptionField extends StatelessWidget {
  const _DropdownOptionField({
    required this.dropdownKey,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final Key dropdownKey;
  final String label;
  final String value;
  final List<DropdownMenuItem<String>> items;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(label),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          key: dropdownKey,
          initialValue: value,
          isExpanded: true,
          menuMaxHeight: 320,
          dropdownColor: colors.surfaceContainerHighest,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: colors.onSurfaceVariant,
          ),
          style: TextStyle(
            color: colors.onSurface,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: colors.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: theme.dividerColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: theme.dividerColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: AppColors.accent),
            ),
          ),
          items: items,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _ReferenceThumbnail extends StatelessWidget {
  const _ReferenceThumbnail({required this.bytes, required this.onRemove});

  final Uint8List bytes;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 76,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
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
