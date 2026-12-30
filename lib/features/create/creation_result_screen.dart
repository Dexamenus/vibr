import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/user_error_message.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/creation_header.dart';
import '../../shared/widgets/generated_artwork.dart';
import '../../shared/widgets/top_toast.dart';
import '../ai_images/ai_image_repository.dart';
import '../auth/auth_flow.dart';
import '../generator/design_job.dart';
import '../generator/generator_repository.dart';
import '../generator/option_mapper.dart';
import 'create_options.dart';
import 'creation_form.dart';
import 'creation_form_controller.dart';
import 'creation_mode.dart';
import 'web_platform.dart';

enum _GenerationStatus { loading, ready, failed }

// Layar hasil untuk dua mode:
// - ai: gambar dibuat server (Gemini) dan otomatis masuk Pustaka.
// - canva: desain dibuat di akun Canva dan otomatis disimpan ke Pustaka saat selesai.
class CreationResultScreen extends StatefulWidget {
  const CreationResultScreen({
    super.key,
    required this.controller,
    this.mode = CreationMode.ai,
    this.aiRepository,
    this.generatorRepository,
  });

  final CreationFormController controller;
  final CreationMode mode;
  final AiImageRepository? aiRepository;
  final GeneratorRepository? generatorRepository;

  @override
  State<CreationResultScreen> createState() => _CreationResultScreenState();
}

class _CreationResultScreenState extends State<CreationResultScreen> {
  _GenerationStatus _status = _GenerationStatus.loading;
  late final _repo = widget.generatorRepository ?? GeneratorRepository();
  late final _aiRepo = widget.aiRepository ?? AiImageRepository();
  final Set<String> _autoSavedJobIds = {};
  DesignJob? _job;
  AiImage? _aiImage;
  String? _errorMessage;
  bool _downloading = false;
  int _artworkSeed = 0;

  bool get _isAi => widget.mode == CreationMode.ai;

  CreationFormController get _form => widget.controller;
  late String _appliedRatio = _form.ratio;

  @override
  void initState() {
    super.initState();
    _startGeneration();
  }

  @override
  void dispose() {
    if (widget.generatorRepository == null) _repo.close();
    if (_isAi && widget.aiRepository == null) _aiRepo.close();
    super.dispose();
  }

  Future<void> _startGeneration() async {
    _appliedRatio = _form.ratio;
    setState(() {
      _status = _GenerationStatus.loading;
      _errorMessage = null;
      _job = null;
      _aiImage = null;
      _artworkSeed++;
    });

    try {
      final mappedStyle = mapStyleToBackend(_form.style);
      final mappedTone = mapToneToBackend(_form.tone);

      if (_isAi) {
        final image = await _aiRepo.generate(
          prompt: _form.promptController.text.trim(),
          style: mappedStyle?.toLowerCase(),
          tone: mappedTone,
          aspectRatio: _form.ratio,
          reference: _form.references.firstOrNull,
        );
        if (!mounted) return;
        setState(() {
          _aiImage = image;
          _status = _GenerationStatus.ready;
        });
        showTopToast(
          context,
          title: 'Gambarmu sudah jadi lho!',
          message: 'Gambar juga sudah tersimpan di Pustaka.',
        );
        return;
      }

      // Upload gambar referensi ke Canva dulu jika pengguna melampirkan referensi.
      List<String>? referenceIds;
      if (_form.references.isNotEmpty) {
        final uploadedIds = <String>[];
        for (final refBytes in _form.references) {
          final mediaId = await _repo.uploadReferenceImage(refBytes);
          uploadedIds.add(mediaId);
        }
        referenceIds = uploadedIds;
      }

      // Step 1: submit job.
      final created = await _repo.generate(
        prompt: _form.promptController.text.trim(),
        preferredStyle: mappedStyle,
        tone: mappedTone,
        orientation: _form.orientation,
        aspectRatio: _form.ratio,
        references: referenceIds,
      );

      if (!mounted) return;
      setState(() => _job = created);

      if (created.status.isTerminal) {
        await _applyTerminal(created);
        return;
      }

      // Step 2: poll until done.
      final finished = await _repo.pollUntilDone(
        created.jobId,
        onTick: (tick) {
          if (!mounted) return;
          setState(() => _job = tick);
        },
      );

      if (!mounted) return;
      await _applyTerminal(finished);
    } on ApiException catch (error) {
      _handleError(formatUserError(error));
    } catch (error) {
      _handleError(formatUserError(error));
    }
  }

  Future<void> _applyTerminal(DesignJob job) async {
    if (!mounted) return;
    setState(() {
      _job = job;
      _status = job.isDone ? _GenerationStatus.ready : _GenerationStatus.failed;
      _errorMessage = job.isFailed
          ? (job.failureReason ?? 'Generate gagal.')
          : null;
    });
    if (job.isDone) {
      final savedToLibrary = await _autoSaveCanvaToLibrary(job.jobId);
      if (!mounted) return;
      showTopToast(
        context,
        title: 'Gambarmu sudah jadi lho!',
        message: savedToLibrary
            ? 'Gambar juga sudah tersimpan di Pustaka.'
            : 'Desain selesai dibuat.',
      );
    } else if (job.isFailed) {
      showTopToast(
        context,
        title: 'Generate gagal',
        message: job.failureReason ?? 'Backend kembalikan status failed.',
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
    }
  }

  Future<bool> _autoSaveCanvaToLibrary(String jobId) async {
    if (_autoSavedJobIds.contains(jobId)) return true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final brandId = prefs.getString(AuthFlow.currentBrandIdPreferenceKey);
      if (brandId == null || brandId.isEmpty) return false;
      await _repo.saveToLibrary(jobId: jobId, brandId: brandId);
      _autoSavedJobIds.add(jobId);
      return true;
    } catch (_) {
      return false;
    }
  }

  void _handleError(String message) {
    if (!mounted) return;
    setState(() {
      _status = _GenerationStatus.failed;
      _errorMessage = message;
    });
    showTopToast(
      context,
      title: 'Generate gagal',
      message: message,
      icon: Icons.error_outline_rounded,
      iconColor: AppColors.red,
    );
  }

  void _regenerate() {
    if (!_form.validatePrompt()) {
      showTopToast(
        context,
        message: 'Isi prompt dulu ya, baru bisa bikin ulang.',
        icon: Icons.edit_note_rounded,
        iconColor: AppColors.amber,
      );
      return;
    }
    _startGeneration();
  }

  Future<void> _download() async {
    final job = _job;
    final image = _aiImage;
    if (image == null && (job == null || !job.isDone)) return;
    setState(() => _downloading = true);
    try {
      final bytes = image != null
          ? await _aiRepo.download(image.url)
          : await _repo.exportPng(job!.jobId);
      if (!mounted) return;
      final saved = await savePng(bytes, 'vibr-${image?.id ?? job!.jobId}.png');
      if (!saved || !mounted) return;
      showTopToast(
        context,
        message: kIsWeb
            ? 'File diunduh. Cek folder Download browser.'
            : 'Gambar berhasil disimpan di folder Download/vibr.',
        icon: Icons.check_circle_outline_rounded,
        iconColor: AppColors.teal,
      );
    } on ApiException catch (error) {
      if (mounted) {
        showTopToast(
          context,
          title: 'Download gagal',
          message: formatUserError(error),
          icon: Icons.error_outline_rounded,
          iconColor: AppColors.red,
        );
      }
    } catch (error) {
      if (mounted) {
        showTopToast(
          context,
          title: 'Download gagal',
          message: formatUserError(error),
          icon: Icons.error_outline_rounded,
          iconColor: AppColors.red,
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  double get _aspect => CreateOptions.aspectOf(_appliedRatio);

  @override
  Widget build(BuildContext context) {
    final ready = _status == _GenerationStatus.ready;
    final failed = _status == _GenerationStatus.failed;
    final thumbUrl = _aiImage?.url ?? _job?.firstThumbnailUrl;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CreationHeader(
                          title: VibrLocalizations.text(
                            context,
                            'Hasil Karyamu',
                          ),
                          onBack: () => Navigator.of(context).maybePop(),
                          onClose: () =>
                              Navigator.of(context)
                                  .popUntil((route) => route.isFirst),
                        ),
                        const SizedBox(height: 30),
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 420),
                            child: AspectRatio(
                              aspectRatio: _aspect,
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 350),
                                child: _buildPreview(
                                  ready: ready,
                                  failed: failed,
                                  thumbUrl: thumbUrl,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (failed && _errorMessage != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.red.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _errorMessage!,
                              style: TextStyle(
                                color: AppColors.red,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                        if (ready && _job?.editUrl != null)
                          _CanvaEditButton(url: _job!.editUrl!),
                        if (ready) ...[
                          const SizedBox(height: 40),
                          CreationForm(
                            controller: _form,
                            showReference: widget.mode.showsReference,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: _BottomButton(
                          key: const ValueKey('regenerate-button'),
                          label: 'Bikin Ulang',
                          primary: true,
                          onPressed: (ready || failed) ? _regenerate : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _BottomButton(
                          key: const ValueKey('download-result-button'),
                          label: _downloading ? 'Mengunduh...' : 'Download',
                          primary: false,
                          onPressed: (ready && !_downloading)
                              ? _download
                              : null,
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

  Widget _buildPreview({
    required bool ready,
    required bool failed,
    required String? thumbUrl,
  }) {
    if (failed) {
      return Container(
        key: const ValueKey('failed'),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.red.withValues(alpha: 0.4)),
        ),
        child: Center(
          child: Icon(
            Icons.error_outline_rounded,
            color: AppColors.red,
            size: 36,
          ),
        ),
      );
    }
    if (ready && thumbUrl != null && thumbUrl.isNotEmpty) {
      return ClipRRect(
        key: ValueKey('ready-$thumbUrl'),
        borderRadius: BorderRadius.circular(18),
        child: Image.network(
          thumbUrl,
          fit: _isAi ? BoxFit.contain : BoxFit.cover,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return _LoadingPreview(isAi: _isAi);
          },
          errorBuilder: (context, error, stack) => LayoutBuilder(
            builder: (context, constraints) => GeneratedArtwork(
              height: constraints.maxHeight,
              seed: _artworkSeed,
            ),
          ),
        ),
      );
    }
    if (ready) {
      return ClipRRect(
        key: const ValueKey('ready-fallback'),
        borderRadius: BorderRadius.circular(18),
        child: LayoutBuilder(
          builder: (context, constraints) => GeneratedArtwork(
            height: constraints.maxHeight,
            seed: _artworkSeed,
          ),
        ),
      );
    }
    return _LoadingPreview(isAi: _isAi);
  }
}

class _CanvaEditButton extends StatelessWidget {
  const _CanvaEditButton({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: OutlinedButton.icon(
          icon: const Icon(Icons.open_in_new_rounded, size: 18),
          label: Text(
            VibrLocalizations.text(context, 'Buka di Canva untuk edit'),
          ),
          onPressed: () => _openUrl(url, context),
          style: OutlinedButton.styleFrom(
            foregroundColor: theme.colorScheme.onSurface,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            side: BorderSide(color: theme.dividerColor),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openUrl(String url, BuildContext context) async {
    var opened = false;
    try {
      opened = await openExternalUrl(url);
    } catch (_) {}
    if (!opened && context.mounted) {
      showTopToast(
        context,
        message: 'Canva tidak dapat dibuka.',
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
    }
  }
}

class _LoadingPreview extends StatelessWidget {
  const _LoadingPreview({required this.isAi});

  final bool isAi;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.accent),
            const SizedBox(height: 14),
            Text(
              VibrLocalizations.text(
                context,
                isAi ? 'Lagi bikin gambarmu...' : 'Lagi bikin desainmu...',
              ),
              style: TextStyle(fontSize: 12, color: colors.onSurface),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomButton extends StatelessWidget {
  const _BottomButton({
    super.key,
    required this.label,
    required this.primary,
    required this.onPressed,
  });

  final String label;
  final bool primary;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 54,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: primary
              ? colors.primary
              : colors.surfaceContainerHighest,
          foregroundColor: primary ? colors.onPrimary : colors.onSurface,
          disabledBackgroundColor: colors.surfaceContainerHighest,
          disabledForegroundColor: colors.onSurfaceVariant,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Text(VibrLocalizations.text(context, label)),
      ),
    );
  }
}
