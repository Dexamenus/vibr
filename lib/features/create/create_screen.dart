import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/models/app_models.dart';
import '../../core/network/api_exception.dart';
import '../../core/state/app_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/timezone_helper.dart';
import '../../shared/widgets/app_bottom_navigation.dart';
import '../../shared/widgets/primary_button.dart';
import '../../shared/widgets/show_demo_message.dart';
import '../../shared/widgets/surface_card.dart';
import '../../shared/widgets/top_toast.dart';
import '../ai/ai_repository.dart';
import '../auth/auth_flow.dart';
import '../media/media_repository.dart';
import '../schedule/schedule_post_tile.dart';
import '../schedule/schedule_repository.dart';
import '../social/social_account_repository.dart';
part 'create_dialogs.dart';
part 'create_date_time_picker.dart';
part 'create_form_widgets.dart';

class CreateScreen extends StatefulWidget {
  const CreateScreen({
    super.key,
    required this.controller,
    required this.onNavigationSelected,
    required this.onPostScheduled,
    required this.onPostPublished,
    required this.onPostUpdated,
    this.initialPost,
    this.showBottomNavigation = true,
  });

  final AppController controller;
  final ValueChanged<int> onNavigationSelected;
  final ValueChanged<DateTime> onPostScheduled;
  final ValueChanged<SocialPost> onPostPublished;
  final ValueChanged<DateTime> onPostUpdated;
  final SocialPost? initialPost;
  final bool showBottomNavigation;

  @override
  State<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends State<CreateScreen> {
  static const _sampleCaption =
      'Orbit ungu. Kilau mint. ✦\n'
      'Sambut ide segar dan sudut pandang baru.\n'
      '#IdeSegar #Desain';

  late final TextEditingController _captionController;
  late final FocusNode _captionFocusNode;
  bool _captionExpanded = false;
  String _defaultCaption = _sampleCaption;
  late DateTime _scheduledAt;
  late String _format;
  late final Set<String> _platforms;
  Uint8List? _imageBytes;
  String? _imageName;
  // Cache mediaId + publicUrl setelah upload sukses, biar generate caption AI
  // nggak perlu re-upload gambar yang sama.
  UploadedMedia? _cachedUpload;
  bool _generatingCaption = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final post = widget.initialPost;
    _captionController = TextEditingController(
      text: post?.caption ?? _sampleCaption,
    )..addListener(_onCaptionChanged);
    _captionFocusNode = FocusNode()..addListener(_onCaptionFocusChanged);
    _format = switch (post?.format ?? 'Postingan') {
      'Post' => 'Postingan',
      'Story' => 'Cerita',
      'Carousel' => 'Karosel',
      '1:1 image' => 'Gambar 1:1',
      'Image' => 'Gambar',
      'Reel' => 'Video pendek',
      final format => format,
    };
    _imageBytes = post?.imageBytes;
    _imageName = post?.imageName;
    _platforms = post == null
        ? {'Instagram', 'Facebook'}
        : post.targetPlatforms.toSet();
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    _scheduledAt =
        post?.scheduledAt ??
        DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 9);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final localizedCaption = VibrLocalizations.text(context, _sampleCaption);
    if (widget.initialPost == null &&
        _captionController.text == _defaultCaption &&
        localizedCaption != _defaultCaption) {
      _captionController.text = localizedCaption;
      _defaultCaption = localizedCaption;
    }
  }

  @override
  void dispose() {
    _captionController.removeListener(_onCaptionChanged);
    _captionController.dispose();
    _captionFocusNode.removeListener(_onCaptionFocusChanged);
    _captionFocusNode.dispose();
    super.dispose();
  }

  void _onCaptionChanged() {
    if (mounted) setState(() {});
  }

  void _onCaptionFocusChanged() {
    if (!mounted) return;
    if (_captionFocusNode.hasFocus && !_captionExpanded) {
      setState(() => _captionExpanded = true);
    }
  }

  Future<void> _openExpandedCaptionEditor() async {
    _captionFocusNode.unfocus();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CaptionEditorSheet(controller: _captionController),
    );
  }

  void _togglePlatform(String platform) {
    setState(() {
      if (!_platforms.add(platform)) _platforms.remove(platform);
    });
  }

  Future<void> _handleCreatePostNow() async {
    if (_platforms.isEmpty) {
      showDemoMessage(context, 'Pilih setidaknya satu platform.');
      return;
    }
    await _publishToBackend(publishNow: true);
  }

  Future<void> _handleCreateSchedule() async {
    if (_platforms.isEmpty) {
      showDemoMessage(context, 'Pilih setidaknya satu platform.');
      return;
    }
    final selectedDateTime = await showDialog<DateTime>(
      context: context,
      builder: (context) => _DateTimePickerDialog(
        initialDateTime: _scheduledAt,
        title: 'Pilih jadwal publikasi',
        confirmLabel: 'Jadwalkan',
      ),
    );
    if (!mounted || selectedDateTime == null) return;

    setState(() => _scheduledAt = selectedDateTime);
    await _publishToBackend(publishNow: false);
  }

  Future<void> _handleEditSave() async {
    final post = widget.initialPost;
    if (post == null) return;
    if (_platforms.isEmpty) {
      showDemoMessage(context, 'Pilih setidaknya satu platform.');
      return;
    }
    if (post.isFromBackend) {
      await _updateOnBackend(post);
      return;
    }
    widget.controller.updatePost(
      post.copyWith(
        caption: _captionController.text.trim(),
        platform: _platforms.first,
        platforms: _platforms.toList(),
        scheduledAt: _scheduledAt,
        format: _format,
        imageBytes: _imageBytes,
        imageName: _imageName,
      ),
    );
    widget.onPostUpdated(_scheduledAt);
  }

  Future<void> _handleEditPostNow() async {
    final post = widget.initialPost;
    if (post == null) return;
    if (_platforms.isEmpty) {
      showDemoMessage(context, 'Pilih setidaknya satu platform.');
      return;
    }
    if (post.isFromBackend) {
      await _updateOnBackend(post, publishNow: true);
      return;
    }
    final now = DateTime.now();
    final updated = post.copyWith(
      caption: _captionController.text.trim(),
      platform: _platforms.first,
      platforms: _platforms.toList(),
      scheduledAt: now,
      status: PostStatus.published,
      format: _format,
      imageBytes: _imageBytes,
      imageName: _imageName,
    );
    widget.controller.updatePost(updated);
    widget.onPostPublished(updated);
  }

  // Simpan perubahan jadwal yang sudah ada di server (opsional langsung terbitkan).
  Future<void> _updateOnBackend(
    SocialPost post, {
    bool publishNow = false,
  }) async {
    if (_saving) return;
    if (_platforms.length > 1) {
      showDemoMessage(
        context,
        'Satu jadwal hanya untuk satu platform. Buat jadwal baru untuk platform lain.',
      );
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final brandId = prefs.getString(AuthFlow.currentBrandIdPreferenceKey);
    if (!mounted || brandId == null || brandId.isEmpty || _saving) return;

    _saving = true;
    showTopToast(
      context,
      message: publishNow ? 'Memposting...' : 'Menyimpan...',
    );
    final accountRepo = SocialAccountRepository();
    final scheduleRepo = ScheduleRepository();
    final mediaRepo = MediaRepository();
    try {
      final platform = _platforms.first;
      String? accountId;
      if (platform != post.platform) {
        final accounts = await accountRepo.listForBrand(brandId);
        final match = accounts
            .where((a) => a.platform == platform.toLowerCase())
            .toList();
        if (match.isEmpty) {
          throw ApiException(
            message:
                'Akun $platform belum terhubung. Hubungkan dulu di Profil → Koneksi.',
          );
        }
        accountId = match.first.id;
      }

      // Gambar lama dibiarkan kalau user tidak memilih gambar baru.
      if (_cachedUpload == null && _imageBytes != null && _imageName != null) {
        _cachedUpload = await mediaRepo.uploadImageWithMeta(
          brandId: brandId,
          bytes: _imageBytes!,
          filename: _imageName!,
          mimeType: _guessImageMime(_imageName!),
        );
      }
      final caption = _captionController.text.trim();
      final effectiveScheduledAt = publishNow
          ? DateTime.now().add(const Duration(minutes: 5))
          : _scheduledAt;
      await scheduleRepo.update(
        post.id,
        title: _titleFrom(caption),
        caption: caption,
        scheduledAt: effectiveScheduledAt,
        postType: _formatToPostType(_format),
        socialAccountId: accountId,
        mediaAssetIds: _cachedUpload == null ? null : [_cachedUpload!.id],
      );
      if (publishNow) {
        await scheduleRepo.publishNow(post.id);
      }
      await widget.controller.syncFromBackend();
      if (!mounted) return;
      if (publishNow) {
        showTopToast(
          context,
          title: 'Terkirim',
          message: 'Post berhasil diterbitkan.',
        );
        widget.onPostPublished(
          post.copyWith(
            caption: caption,
            platform: platform,
            platforms: _platforms.toList(),
            scheduledAt: DateTime.now(),
            status: PostStatus.published,
            format: _format,
            imageBytes: _imageBytes,
            imageName: _imageName,
          ),
        );
      } else {
        showTopToast(context, message: 'Perubahan jadwal disimpan.');
        widget.onPostUpdated(_scheduledAt);
      }
    } catch (error) {
      if (!mounted) return;
      showTopToast(
        context,
        title: publishNow ? 'Gagal publish' : 'Perubahan gagal disimpan',
        message: error is ApiException ? error.message : '$error',
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
    } finally {
      _saving = false;
      accountRepo.close();
      scheduleRepo.close();
      mediaRepo.close();
    }
  }

  String _titleFrom(String caption) {
    if (caption.isEmpty) return 'Postingan dari Flutter';
    final firstLine = caption.split('\n').first;
    return firstLine.substring(0, firstLine.length.clamp(0, 120));
  }

  // Backend-powered publish: upload media → create schedules → (optional)
  // publish-now. Satu schedule per platform selected.
  Future<void> _publishToBackend({required bool publishNow}) async {
    final prefs = await SharedPreferences.getInstance();
    final brandId = prefs.getString(AuthFlow.currentBrandIdPreferenceKey);
    if (!mounted) return;
    if (brandId == null || brandId.isEmpty) {
      showTopToast(
        context,
        title: 'Brand belum di-setup',
        message: 'Lengkapi brand setup dulu.',
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
      return;
    }

    final accountRepo = SocialAccountRepository();
    final scheduleRepo = ScheduleRepository();
    final mediaRepo = MediaRepository();

    showTopToast(
      context,
      message: publishNow ? 'Memposting...' : 'Menjadwalkan...',
    );

    try {
      final accounts = await accountRepo.listForBrand(brandId);

      // Map platform UI label → backend platform string
      final targets = <SocialAccount>[];
      for (final uiLabel in _platforms) {
        final backendKey = switch (uiLabel) {
          'Instagram' => 'instagram',
          'Facebook' => 'facebook',
          'Threads' => 'threads',
          _ => uiLabel.toLowerCase(),
        };
        final match = accounts.where((a) => a.platform == backendKey).toList();
        if (match.isEmpty) {
          throw ApiException(
            message:
                'Akun $uiLabel belum terhubung. Hubungkan dulu di Profile → Koneksi.',
          );
        }
        targets.add(match.first);
      }

      // Upload foto (sekali, dipakai ulang buat semua platform) ke COS.
      // Kalau sebelumnya sudah di-upload untuk AI caption, reuse cache.
      List<String>? mediaIds;
      if (_cachedUpload != null) {
        mediaIds = [_cachedUpload!.id];
      } else if (_imageBytes != null && _imageName != null) {
        final uploaded = await mediaRepo.uploadImageWithMeta(
          brandId: brandId,
          bytes: _imageBytes!,
          filename: _imageName!,
          mimeType: _guessImageMime(_imageName!),
        );
        if (mounted) _cachedUpload = uploaded;
        mediaIds = [uploaded.id];
      }

      // Buat 1 schedule per platform
      final whenToSchedule = publishNow
          ? DateTime.now().add(const Duration(seconds: 10))
          : _scheduledAt;

      final caption = _captionController.text.trim();
      final title = _titleFrom(caption);

      for (final acc in targets) {
        final created = await scheduleRepo.create(
          brandId: brandId,
          socialAccountId: acc.id,
          title: title,
          caption: caption,
          scheduledAt: whenToSchedule,
          postType: _formatToPostType(_format),
          mediaAssetIds: mediaIds,
        );
        if (publishNow) {
          await scheduleRepo.publishNow(created.id);
        }
      }

      if (!mounted) return;
      // Sync UI dari backend
      await widget.controller.syncFromBackend();
      if (!mounted) return;
      showTopToast(
        context,
        title: publishNow ? 'Terkirim' : 'Dijadwalkan',
        message: publishNow
            ? 'Post berhasil publish ke ${targets.length} platform.'
            : 'Post dijadwalkan pada ${DateFormat('EEE, d MMM yyyy · HH.mm', Localizations.localeOf(context).toString()).format(_scheduledAt)} (${formatTimeZoneLabel(_scheduledAt)}).',
      );
      if (publishNow) {
        widget.onPostPublished(SocialPost(
          id: 'tmp-${DateTime.now().millisecondsSinceEpoch}',
          caption: caption,
          platform: _platforms.first,
          platforms: _platforms.toList(),
          scheduledAt: DateTime.now(),
          status: PostStatus.published,
          format: _format,
          imageBytes: _imageBytes,
        ));
      } else {
        widget.onPostScheduled(_scheduledAt);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      showTopToast(
        context,
        title: publishNow ? 'Gagal publish' : 'Gagal jadwal',
        message: e.message,
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
    } catch (e) {
      if (!mounted) return;
      showTopToast(
        context,
        title: publishNow ? 'Gagal publish' : 'Gagal jadwal',
        message: '$e',
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
    } finally {
      accountRepo.close();
      scheduleRepo.close();
      mediaRepo.close();
    }
  }

  String _guessImageMime(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }

  String _formatToPostType(String format) {
    return switch (format) {
      'Cerita' || 'Story' => 'story',
      'Video pendek' || 'Reel' => 'reel',
      _ => 'post',
    };
  }

  // Buka bottom sheet berisi grid Pustaka (media_assets) user, biar bisa
  // pilih foto yang sudah ada tanpa upload ulang. Pilihan di-set jadi
  // _imageBytes + _cachedUpload supaya publish nggak re-upload (hemat waktu
  // + bandwidth) dan Gemini caption langsung pakai URL yang sudah ada.
  Future<void> _pickFromLibrary() async {
    final prefs = await SharedPreferences.getInstance();
    final brandId =
        prefs.getString(AuthFlow.currentBrandIdPreferenceKey);
    if (!mounted) return;
    if (brandId == null || brandId.isEmpty) {
      showTopToast(
        context,
        title: 'Brand belum di-setup',
        message: 'Selesaikan onboarding brand untuk pakai Pustaka.',
        icon: Icons.warning_amber_rounded,
      );
      return;
    }

    final picked = await showModalBottomSheet<LibraryItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _LibraryPickerSheet(brandId: brandId),
    );

    if (picked == null || !mounted) return;

    setState(() => _generatingCaption = true); // reuse flag jadi loading indicator
    final mediaRepo = MediaRepository();
    try {
      final bytes = await mediaRepo.fetchImageBytes(picked.url);
      if (!mounted) return;
      setState(() {
        _imageBytes = bytes;
        _imageName = picked.filename;
        // Cache id + URL — publish/generate caption nggak perlu re-upload.
        _cachedUpload = UploadedMedia(id: picked.id, publicUrl: picked.url);
      });
      showTopToast(
        context,
        title: 'Dipilih dari Pustaka',
        message: picked.filename,
        icon: Icons.photo_library_outlined,
        iconColor: AppColors.teal,
      );
    } on ApiException catch (e) {
      if (mounted) {
        showTopToast(
          context,
          title: 'Gagal muat gambar',
          message: e.message,
          icon: Icons.error_outline_rounded,
          iconColor: AppColors.red,
        );
      }
    } catch (e) {
      if (mounted) {
        showTopToast(
          context,
          title: 'Gagal muat gambar',
          message: e.toString(),
          icon: Icons.error_outline_rounded,
          iconColor: AppColors.red,
        );
      }
    } finally {
      mediaRepo.close();
      if (mounted) setState(() => _generatingCaption = false);
    }
  }

  Future<void> _pickImage() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (!mounted || files.isEmpty) return;

      final file = files.first;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        showDemoMessage(context, 'Gambar yang dipilih tidak dapat dibaca.');
        return;
      }

      setState(() {
        _imageBytes = bytes;
        _imageName = file.name;
        _cachedUpload = null; // gambar baru → batalkan cache lama
      });
    } on PlatformException catch (error) {
      if (mounted) {
        showDemoMessage(
          context,
          error.message ?? 'Tidak dapat membuka pemilih gambar.',
        );
      }
    }
  }

  Future<void> _generateCaption() async {
    if (_generatingCaption) return;
    if (_imageBytes == null) {
      showTopToast(
        context,
        title: 'Upload foto dulu',
        message: 'Caption otomatis menggunakan AI vision — perlu gambar.',
        icon: Icons.image_outlined,
      );
      return;
    }

    setState(() => _generatingCaption = true);
    final aiRepo = AiRepository();
    final mediaRepo = MediaRepository();
    try {
      // Upload gambar ke storage (COS) kalau belum, biar Gemini bisa fetch.
      UploadedMedia uploaded;
      if (_cachedUpload != null) {
        uploaded = _cachedUpload!;
      } else {
        final prefs = await SharedPreferences.getInstance();
        final brandId =
            prefs.getString(AuthFlow.currentBrandIdPreferenceKey);
        if (brandId == null || brandId.isEmpty) {
          if (mounted) {
            showTopToast(
              context,
              title: 'Brand belum di-setup',
              message: 'Selesaikan setup brand untuk pakai AI caption.',
              icon: Icons.warning_amber_rounded,
            );
          }
          return;
        }
        uploaded = await mediaRepo.uploadImageWithMeta(
          brandId: brandId,
          bytes: _imageBytes!,
          filename: _imageName ?? 'image.jpg',
          mimeType: _guessImageMime(_imageName ?? 'image.jpg'),
        );
        if (mounted) _cachedUpload = uploaded;
      }

      final platform = _platforms.contains('Instagram')
          ? 'instagram'
          : _platforms.contains('Facebook')
              ? 'facebook'
              : _platforms.contains('Threads')
                  ? 'threads'
                  : 'instagram';

      final result = await aiRepo.captionFromImage(
        imageUrl: uploaded.publicUrl,
        platform: platform,
        tone: 'Casual',
        language: 'id',
        hashtagCount: 5,
      );
      if (!mounted) return;
      _captionController.text = result.formatted();
      showTopToast(
        context,
        title: 'Caption dibuat',
        message: 'AI vision membaca gambarmu dan menulis caption.',
        icon: Icons.auto_awesome_rounded,
        iconColor: AppColors.teal,
      );
    } on ApiException catch (e) {
      if (mounted) {
        showTopToast(
          context,
          title: 'Gagal buat caption',
          message: e.message,
          icon: Icons.error_outline_rounded,
          iconColor: AppColors.red,
        );
      }
    } catch (e) {
      if (mounted) {
        showTopToast(
          context,
          title: 'Gagal buat caption',
          message: e.toString(),
          icon: Icons.error_outline_rounded,
          iconColor: AppColors.red,
        );
      }
    } finally {
      aiRepo.close();
      mediaRepo.close();
      if (mounted) setState(() => _generatingCaption = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => Center(
            child: SizedBox(
              width: constraints.maxWidth.clamp(0, 760).toDouble(),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  constraints.maxWidth < 420 ? 16 : 24,
                  12,
                  constraints.maxWidth < 420 ? 16 : 24,
                  20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 18),
                    SurfaceCard(
                      padding: const EdgeInsets.all(14),
                      child: _buildArtworkPicker(),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 46,
                      child: OutlinedButton.icon(
                        onPressed: _generatingCaption ? null : _generateCaption,
                        icon: _generatingCaption
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.auto_awesome_rounded,
                                size: 18,
                              ),
                        label: Text(
                          _generatingCaption
                              ? VibrLocalizations.text(
                                  context,
                                  'Membaca gambar...',
                                )
                              : VibrLocalizations.text(context, 'Buat caption'),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Theme.of(context)
                              .colorScheme
                              .primary,
                          side: BorderSide(
                            color: Theme.of(context).dividerColor,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SurfaceCard(
                      padding: const EdgeInsets.all(16),
                      child: _buildCaptionField(),
                    ),
                    const SizedBox(height: 16),
                    SurfaceCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildFormatPicker(),
                          const SizedBox(height: 16),
                          Divider(
                            height: 1,
                            color: Theme.of(context).dividerColor,
                          ),
                          const SizedBox(height: 16),
                          _buildPlatformPicker(),
                          if (widget.initialPost != null) ...[
                            const SizedBox(height: 16),
                            Divider(
                              height: 1,
                              color: Theme.of(context).dividerColor,
                            ),
                            const SizedBox(height: 16),
                            _buildDateTimeSelector(),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (widget.initialPost == null)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          PrimaryButton(
                            key: const ValueKey('create-post-now'),
                            label: VibrLocalizations.text(
                              context,
                              'Terbitkan sekarang',
                            ),
                            icon: Icons.send_rounded,
                            onPressed: _handleCreatePostNow,
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 52,
                            child: OutlinedButton.icon(
                              key: const ValueKey('create-schedule'),
                              onPressed: _handleCreateSchedule,
                              icon: const Icon(
                                Icons.calendar_month_rounded,
                                size: 18,
                              ),
                              label: Text(
                                VibrLocalizations.text(context, 'Jadwalkan'),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Theme.of(context)
                                    .colorScheme
                                    .onSurface,
                                side: BorderSide(
                                  color: Theme.of(context).dividerColor,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (widget.initialPost!.status !=
                              PostStatus.published) ...[
                            SizedBox(
                              height: 52,
                              child: FilledButton.icon(
                                key: const ValueKey('edit-post-now'),
                                onPressed: _handleEditPostNow,
                                icon: const Icon(
                                  Icons.send_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  VibrLocalizations.text(
                                    context,
                                    'Terbitkan sekarang',
                                  ),
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.teal,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 54,
                                  child: OutlinedButton(
                                    key: const ValueKey('cancel-edit-post'),
                                    onPressed: () =>
                                        widget.onNavigationSelected(1),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                      side: BorderSide(
                                        color: Theme.of(context).dividerColor,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    child: Text(
                                      VibrLocalizations.text(context, 'Batal'),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: PrimaryButton(
                                  key: const ValueKey('save-edit-post'),
                                  label: VibrLocalizations.text(
                                    context,
                                    'Simpan perubahan',
                                  ),
                                  icon: Icons.save_outlined,
                                  onPressed: _handleEditSave,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: widget.showBottomNavigation
          ? SafeArea(
              top: false,
              child: AppBottomNavigation(
                selectedIndex: 2,
                onSelected: widget.onNavigationSelected,
              ),
            )
          : null,
    );
  }

  Widget _buildHeader() {
    final theme = Theme.of(context);
    final isEditing = widget.initialPost != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          VibrLocalizations.text(
            context,
            isEditing ? 'Edit Postingan' : 'Jadwal Baru',
          ),
          style: theme.textTheme.titleLarge?.copyWith(fontSize: 22),
        ),
        const SizedBox(height: 4),
        Text(
          isEditing
              ? VibrLocalizations.text(
                  context,
                  'Perbarui media, caption, jadwal, atau terbitkan sekarang.',
                )
              : VibrLocalizations.text(
                  context,
                  'Siapkan media, caption, lalu pilih terbitkan sekarang atau jadwalkan.',
                ),
          style: theme.textTheme.bodyMedium,
        ),
      ],
    );
  }

  Widget _buildArtworkPicker() {
    final theme = Theme.of(context);
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: _imageBytes == null
              ? SizedBox.square(
                  dimension: 76,
                  child: switch (widget.initialPost) {
                    final post? => postThumbnail(post),
                    null => Image.asset(
                      'assets/img/Violet orbits artwork.png',
                      fit: BoxFit.cover,
                    ),
                  },
                )
              : Image.memory(
                  _imageBytes!,
                  width: 76,
                  height: 76,
                  fit: BoxFit.cover,
                ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _imageName ??
                    VibrLocalizations.text(context, 'Dari kreasimu · 1 gambar'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _SmallActionButton(
                    label: VibrLocalizations.text(context, 'Koleksi'),
                    onPressed: _pickFromLibrary,
                  ),
                  _SmallActionButton(
                    label: VibrLocalizations.text(context, 'Unggah'),
                    onPressed: _pickImage,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCaptionField() {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                VibrLocalizations.text(context, 'Caption · Ketuk untuk mengedit'),
                style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
              ),
            ),
            Text(
              '${_captionController.text.length}',
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11,
                color: colors.onSurfaceVariant,
              ),
            ),
            if (_captionExpanded) ...[
              const SizedBox(width: 4),
              IconButton(
                key: const ValueKey('collapse-caption-button'),
                tooltip: VibrLocalizations.text(context, 'Kecilkan'),
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.unfold_less_rounded,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
                onPressed: () {
                  _captionFocusNode.unfocus();
                  setState(() => _captionExpanded = false);
                },
              ),
            ],
            const SizedBox(width: 2),
            IconButton(
              key: const ValueKey('expand-caption-button'),
              tooltip: VibrLocalizations.text(context, 'Perbesar caption'),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              padding: EdgeInsets.zero,
              icon: Icon(
                Icons.open_in_full_rounded,
                size: 17,
                color: colors.primary,
              ),
              onPressed: _openExpandedCaptionEditor,
            ),
          ],
        ),
        const SizedBox(height: 8),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: TextField(
            key: const ValueKey('caption-field'),
            controller: _captionController,
            focusNode: _captionFocusNode,
            minLines: _captionExpanded ? 10 : 4,
            maxLines: _captionExpanded ? 16 : 5,
            onTap: () {
              if (!_captionExpanded) {
                setState(() => _captionExpanded = true);
              }
            },
            style: theme.textTheme.bodyLarge?.copyWith(
              fontSize: _captionExpanded ? 13.5 : 12.5,
              height: 1.5,
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: colors.surface,
              contentPadding: const EdgeInsets.all(14),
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
          ),
        ),
      ],
    );
  }

  Widget _buildFormatPicker() {
    final theme = Theme.of(context);
    final formats = {'Postingan', 'Video pendek', 'Cerita', _format}.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          VibrLocalizations.text(context, 'Jenis konten'),
          style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final format in formats)
              _ChoicePill(
                label: VibrLocalizations.text(
                  context,
                  format == 'Postingan' ? 'Post' : format,
                ),
                selected: _format == format,
                onTap: () => setState(() => _format = format),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildPlatformPicker() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                VibrLocalizations.text(context, 'Platform'),
                style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
              ),
            ),
            Text(
              '${_platforms.length} ${VibrLocalizations.text(context, 'dipilih')}',
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final platform in const ['Instagram', 'Facebook', 'Threads'])
              _ChoicePill(
                label: platform,
                icon: switch (platform) {
                  'Instagram' => Icons.camera_alt_outlined,
                  'Facebook' => Icons.facebook_rounded,
                  'Threads' => Icons.alternate_email,
                  _ => Icons.public,
                },
                selected: _platforms.contains(platform),
                onTap: () => _togglePlatform(platform),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildDateTimeSelector() {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                VibrLocalizations.text(context, 'Tanggal & waktu'),
                style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
              ),
            ),
            Text(
              formatTimeZoneLabel(_scheduledAt),
              key: const ValueKey('schedule-timezone-label'),
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Material(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: const ValueKey('open-date-time-picker'),
            borderRadius: BorderRadius.circular(12),
            onTap: _openDateTimePicker,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_month_rounded,
                    color: AppColors.accent,
                    size: 17,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      DateFormat(
                        'EEE, d MMM yyyy · HH.mm',
                        Localizations.localeOf(context).toString(),
                      ).format(_scheduledAt),
                      style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
                    ),
                  ),
                  Icon(
                    Icons.edit_calendar_rounded,
                    color: theme.colorScheme.onSurfaceVariant,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openDateTimePicker() async {
    final selectedDateTime = await showDialog<DateTime>(
      context: context,
      builder: (context) =>
          _DateTimePickerDialog(initialDateTime: _scheduledAt),
    );
    if (selectedDateTime != null && mounted) {
      setState(() => _scheduledAt = selectedDateTime);
    }
  }
}
