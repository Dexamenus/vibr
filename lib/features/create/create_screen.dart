import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/models/app_models.dart';
import '../../core/network/api_exception.dart';
import '../../core/network/user_error_message.dart';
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
import '../schedule/schedule_repository.dart';
import '../social/social_account_repository.dart';
import 'schedule_post_rules.dart';
part 'create_dialogs.dart';
part 'create_date_time_picker.dart';
part 'create_form_widgets.dart';

class _AttachedMedia {
  _AttachedMedia({
    this.bytes,
    this.url,
    this.thumbnailUrl,
    required this.name,
    this.mimeType,
    this.uploaded,
  });

  final Uint8List? bytes;
  final String? url;
  final String? thumbnailUrl;
  final String name;
  final String? mimeType;
  UploadedMedia? uploaded;

  bool get isVideo {
    final lowerMime = (mimeType ?? '').toLowerCase();
    if (lowerMime.startsWith('video/')) return true;
    final lowerName = name.toLowerCase();
    return lowerName.endsWith('.mp4') ||
        lowerName.endsWith('.mov') ||
        lowerName.endsWith('.webm') ||
        lowerName.endsWith('.mkv') ||
        lowerName.endsWith('.avi');
  }
}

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
    this.active = true,
    this.socialAccountRepository,
    this.initialConnectedPlatforms,
    this.nowProvider,
  });

  final AppController controller;
  final ValueChanged<int> onNavigationSelected;
  final ValueChanged<DateTime> onPostScheduled;
  final ValueChanged<SocialPost> onPostPublished;
  final ValueChanged<DateTime> onPostUpdated;
  final SocialPost? initialPost;
  final bool showBottomNavigation;
  final bool active;
  final SocialAccountRepository? socialAccountRepository;
  final List<String>? initialConnectedPlatforms;
  final DateTime Function()? nowProvider;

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
  final List<_AttachedMedia> _mediaItems = [];
  bool _mediaEdited = false;

  List<String> _connectedPlatforms = const [];
  List<SocialAccount> _connectedAccounts = const [];
  bool _loadingPlatforms = true;
  bool _generatingCaption = false;
  bool _saving = false;

  DateTime get _now => (widget.nowProvider ?? DateTime.now)();

  DateTime get _defaultScheduleDateTime {
    final tomorrow = _now.add(const Duration(days: 1));
    return DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 9);
  }

  @override
  void initState() {
    super.initState();
    final post = widget.initialPost;
    _captionController = TextEditingController(
      text: post?.caption ?? _sampleCaption,
    )..addListener(_onCaptionChanged);
    _captionFocusNode = FocusNode()..addListener(_onCaptionFocusChanged);
    _format = SchedulePostRules.normalizeFormat(post?.format);
    _platforms = post == null ? <String>{} : post.targetPlatforms.toSet();
    _initExistingMedia(post);
    final initialSchedule = post?.scheduledAt ?? _defaultScheduleDateTime;
    final minSchedule = DateTime(
      _now.year,
      _now.month,
      _now.day,
      _now.hour,
      _now.minute,
    ).add(const Duration(minutes: 1));
    _scheduledAt = initialSchedule.isBefore(minSchedule)
        ? minSchedule
        : initialSchedule;

    if (widget.initialConnectedPlatforms != null) {
      _applyConnectedPlatforms(widget.initialConnectedPlatforms!);
      _loadingPlatforms = false;
    } else {
      _loadConnectedPlatforms();
    }
  }

  void _initExistingMedia(SocialPost? post) {
    if (post == null) return;
    if (post.mediaAttachments.isNotEmpty) {
      for (final item in post.mediaAttachments.take(
        SchedulePostRules.maxMediaCount,
      )) {
        _mediaItems.add(
          _AttachedMedia(
            bytes: item.bytes,
            url: item.url,
            thumbnailUrl: item.thumbnailUrl,
            name: item.filename ?? 'media',
            mimeType: item.mimeType,
            uploaded: item.id.isNotEmpty
                ? UploadedMedia(id: item.id, publicUrl: item.url)
                : null,
          ),
        );
      }
      return;
    }
    if (post.imageBytes != null) {
      _mediaItems.add(
        _AttachedMedia(
          bytes: post.imageBytes,
          name: post.imageName ?? 'image.jpg',
          mimeType: _guessMediaMime(post.imageName ?? 'image.jpg'),
        ),
      );
    } else if (post.imageUrl != null && post.imageUrl!.isNotEmpty) {
      _mediaItems.add(
        _AttachedMedia(
          url: post.imageUrl,
          thumbnailUrl: post.imageUrl,
          name: post.imageName ?? 'media.jpg',
          mimeType: _guessMediaMime(post.imageName ?? post.imageUrl!),
        ),
      );
    }
  }

  @override
  void didUpdateWidget(covariant CreateScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active &&
        !oldWidget.active &&
        widget.initialConnectedPlatforms == null) {
      _loadConnectedPlatforms();
    }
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

  Future<void> _loadConnectedPlatforms() async {
    if (mounted) {
      setState(() => _loadingPlatforms = true);
    }
    final ownRepo = widget.socialAccountRepository == null;
    final repo = widget.socialAccountRepository ?? SocialAccountRepository();
    try {
      final prefs = await SharedPreferences.getInstance();
      final brandId = prefs.getString(AuthFlow.currentBrandIdPreferenceKey);
      if (brandId == null || brandId.isEmpty) {
        if (!mounted) return;
        setState(() {
          _connectedAccounts = const [];
          _applyConnectedPlatforms(const []);
          _loadingPlatforms = false;
        });
        return;
      }

      final accounts = await repo.listForBrand(brandId);
      final activeAccounts = accounts
          .where((a) => !a.isDisconnected)
          .toList(growable: false);
      final availableSet = <String>{
        for (final acc in activeAccounts)
          SchedulePostRules.platformLabelFromBackend(acc.platform),
      };
      final ordered = <String>[
        for (final p in SchedulePostRules.canonicalPlatforms)
          if (availableSet.contains(p)) p,
      ];

      if (!mounted) return;
      setState(() {
        _connectedAccounts = activeAccounts;
        _applyConnectedPlatforms(ordered);
        _loadingPlatforms = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingPlatforms = false;
      });
    } finally {
      if (ownRepo) repo.close();
    }
  }

  void _applyConnectedPlatforms(List<String> available) {
    _connectedPlatforms = available;
    _platforms.removeWhere((p) => !available.contains(p));
    if (_platforms.isEmpty && available.isNotEmpty) {
      final post = widget.initialPost;
      if (post != null) {
        for (final p in post.targetPlatforms) {
          if (available.contains(p)) {
            _platforms.add(p);
            break;
          }
        }
      }
      if (_platforms.isEmpty) {
        _platforms.add(available.first);
      }
    }
    if (!SchedulePostRules.isFormatAllowedForPlatforms(_platforms, _format)) {
      _format = SchedulePostRules.formatPost;
    }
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

  Future<void> _showRuleAlert(
    List<String> messages, {
    String title = 'Aturan Posting',
  }) async {
    if (!mounted || messages.isEmpty) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        String t(String value) => VibrLocalizations.text(dialogContext, value);
        return AlertDialog(
          key: const ValueKey('schedule-rule-alert'),
          backgroundColor: theme.colorScheme.surface,
          icon: const Icon(
            Icons.warning_amber_rounded,
            color: AppColors.amber,
            size: 30,
          ),
          title: Text(
            t(title),
            textAlign: TextAlign.center,
            style: TextStyle(color: theme.colorScheme.onSurface),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < messages.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (messages.length > 1)
                      Padding(
                        padding: const EdgeInsets.only(right: 6, top: 2),
                        child: Text(
                          '•',
                          style: TextStyle(
                            color: AppColors.amber,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    Expanded(
                      child: Text(
                        t(messages[i]),
                        style: TextStyle(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontSize: 13,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            FilledButton(
              key: const ValueKey('schedule-rule-alert-ok'),
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(t('Mengerti')),
            ),
          ],
        );
      },
    );
  }

  void _selectFormat(String format) {
    final normalized = SchedulePostRules.normalizeFormat(format);
    final violation = SchedulePostRules.checkPlatformFormatSelection(
      platforms: _platforms,
      format: normalized,
    );
    if (violation != null) {
      _showRuleAlert([violation]);
      return;
    }
    setState(() => _format = normalized);
  }

  void _togglePlatform(String platform) {
    final isEditingBackend = widget.initialPost?.isFromBackend == true;
    final isCurrentlySelected = _platforms.contains(platform);

    if (isEditingBackend) {
      if (isCurrentlySelected) return;
      final violation = SchedulePostRules.checkPlatformFormatSelection(
        platforms: [platform],
        format: _format,
      );
      if (violation != null) {
        _showRuleAlert([violation]);
        return;
      }
      setState(() {
        _platforms
          ..clear()
          ..add(platform);
      });
      return;
    }

    if (isCurrentlySelected) {
      setState(() => _platforms.remove(platform));
      return;
    }

    final candidatePlatforms = {..._platforms, platform};
    final violation = SchedulePostRules.checkPlatformFormatSelection(
      platforms: candidatePlatforms,
      format: _format,
    );
    if (violation != null) {
      _showRuleAlert([violation]);
      return;
    }
    setState(() => _platforms.add(platform));
  }

  bool _validateBeforeSubmit({DateTime? scheduledAt}) {
    final violations = SchedulePostRules.validateSubmission(
      platforms: _platforms,
      format: _format,
      mediaCount: _mediaItems.length,
      caption: _captionController.text,
      scheduledAt: scheduledAt,
      now: _now,
    );
    if (violations.isNotEmpty) {
      _showRuleAlert(violations);
      return false;
    }
    return true;
  }

  Future<void> _handleCreatePostNow() async {
    if (!_validateBeforeSubmit()) return;
    await _publishToBackend(publishNow: true);
  }

  Future<void> _handleCreateSchedule() async {
    if (!_validateBeforeSubmit()) return;
    final selectedDateTime = await showDialog<DateTime>(
      context: context,
      builder: (context) => _DateTimePickerDialog(
        initialDateTime: _scheduledAt,
        title: 'Pilih jadwal publikasi',
        confirmLabel: 'Jadwalkan',
        nowProvider: widget.nowProvider,
      ),
    );
    if (!mounted || selectedDateTime == null) return;
    if (!_validateBeforeSubmit(scheduledAt: selectedDateTime)) return;

    setState(() => _scheduledAt = selectedDateTime);
    await _publishToBackend(publishNow: false);
  }

  Future<void> _handleEditSave() async {
    final post = widget.initialPost;
    if (post == null) return;
    final checkSchedule = post.status == PostStatus.published
        ? null
        : _scheduledAt;
    if (!_validateBeforeSubmit(scheduledAt: checkSchedule)) return;
    if (post.isFromBackend) {
      await _updateOnBackend(post);
      return;
    }
    final firstMedia = _mediaItems.isEmpty ? null : _mediaItems.first;
    widget.controller.updatePost(
      post.copyWith(
        caption: _captionController.text.trim(),
        platform: _platforms.first,
        platforms: _platforms.toList(),
        scheduledAt: _scheduledAt,
        format: _format,
        imageBytes: firstMedia?.bytes,
        imageName: firstMedia?.name,
        imageUrl: firstMedia?.url,
        mediaAttachments: _toPostMediaAttachments(),
      ),
    );
    widget.onPostUpdated(_scheduledAt);
  }

  Future<void> _handleEditPostNow() async {
    final post = widget.initialPost;
    if (post == null) return;
    if (!_validateBeforeSubmit()) return;
    if (post.isFromBackend) {
      await _updateOnBackend(post, publishNow: true);
      return;
    }
    final now = _now;
    final firstMedia = _mediaItems.isEmpty ? null : _mediaItems.first;
    final updated = post.copyWith(
      caption: _captionController.text.trim(),
      platform: _platforms.first,
      platforms: _platforms.toList(),
      scheduledAt: now,
      status: PostStatus.published,
      format: _format,
      imageBytes: firstMedia?.bytes,
      imageName: firstMedia?.name,
      imageUrl: firstMedia?.url,
      mediaAttachments: _toPostMediaAttachments(),
    );
    widget.controller.updatePost(updated);
    widget.onPostPublished(updated);
  }

  List<PostMediaAttachment> _toPostMediaAttachments() {
    return [
      for (final item in _mediaItems)
        PostMediaAttachment(
          id: item.uploaded?.id ?? '',
          url: item.uploaded?.publicUrl ?? item.url ?? '',
          thumbnailUrl: item.thumbnailUrl,
          filename: item.name,
          mimeType: item.mimeType,
          bytes: item.bytes,
        ),
    ];
  }

  Future<List<String>> _uploadPendingMedia({
    required String brandId,
    required MediaRepository mediaRepo,
  }) async {
    final mediaIds = <String>[];
    for (final item in _mediaItems) {
      if (item.uploaded != null && item.uploaded!.id.isNotEmpty) {
        mediaIds.add(item.uploaded!.id);
        continue;
      }
      if (item.bytes != null) {
        final uploaded = await mediaRepo.uploadImageWithMeta(
          brandId: brandId,
          bytes: item.bytes!,
          filename: item.name,
          mimeType: item.mimeType ?? _guessMediaMime(item.name),
        );
        item.uploaded = uploaded;
        mediaIds.add(uploaded.id);
      }
    }
    return mediaIds;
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
    final accountRepo =
        widget.socialAccountRepository ?? SocialAccountRepository();
    final scheduleRepo = ScheduleRepository();
    final mediaRepo = MediaRepository();
    try {
      final platform = _platforms.first;
      String? accountId;
      if (platform != post.platform) {
        final accounts = _connectedAccounts.isNotEmpty
            ? _connectedAccounts
            : await accountRepo.listForBrand(brandId);
        final backendKey = SchedulePostRules.platformKeyForBackend(platform);
        final match = accounts
            .where((a) => a.platform.toLowerCase() == backendKey)
            .toList();
        if (match.isEmpty) {
          throw ApiException(
            message:
                'Akun $platform belum terhubung. Hubungkan dulu di Profil → Koneksi.',
          );
        }
        accountId = match.first.id;
      }

      List<String>? mediaIds;
      final hasPendingUploads = _mediaItems.any(
        (item) => item.uploaded == null && item.bytes != null,
      );
      if (_mediaEdited || hasPendingUploads) {
        mediaIds = await _uploadPendingMedia(
          brandId: brandId,
          mediaRepo: mediaRepo,
        );
      }

      final caption = _captionController.text.trim();
      final effectiveScheduledAt = publishNow
          ? _now.add(const Duration(minutes: 5))
          : _scheduledAt;
      await scheduleRepo.update(
        post.id,
        title: _titleFrom(caption),
        caption: caption,
        scheduledAt: effectiveScheduledAt,
        postType: SchedulePostRules.formatToPostType(_format),
        socialAccountId: accountId,
        mediaAssetIds: mediaIds,
      );
      if (publishNow) {
        await scheduleRepo.publishNow(post.id);
      }
      await widget.controller.syncFromBackend();
      if (!mounted) return;
      final firstMedia = _mediaItems.isEmpty ? null : _mediaItems.first;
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
            scheduledAt: _now,
            status: PostStatus.published,
            format: _format,
            imageBytes: firstMedia?.bytes,
            imageName: firstMedia?.name,
            imageUrl: firstMedia?.url,
            mediaAttachments: _toPostMediaAttachments(),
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
        message: formatUserError(error),
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
    } finally {
      _saving = false;
      if (widget.socialAccountRepository == null) accountRepo.close();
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

    final accountRepo =
        widget.socialAccountRepository ?? SocialAccountRepository();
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
        final backendKey = SchedulePostRules.platformKeyForBackend(uiLabel);
        final match = accounts
            .where(
              (a) =>
                  a.platform.toLowerCase() == backendKey && !a.isDisconnected,
            )
            .toList();
        if (match.isEmpty) {
          throw ApiException(
            message:
                'Akun $uiLabel belum terhubung. Hubungkan dulu di Profile → Koneksi.',
          );
        }
        targets.add(match.first);
      }

      // Upload semua media yang dipilih (maksimal 5) ke storage sekali saja.
      final uploadedIds = await _uploadPendingMedia(
        brandId: brandId,
        mediaRepo: mediaRepo,
      );
      final mediaIds = uploadedIds.isEmpty ? null : uploadedIds;

      // Buat 1 schedule per platform
      final whenToSchedule = publishNow
          ? _now.add(const Duration(seconds: 10))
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
          postType: SchedulePostRules.formatToPostType(_format),
          mediaAssetIds: mediaIds,
        );
        if (publishNow) {
          await scheduleRepo.publishNow(created.id);
        }
      }

      if (!mounted) return;
      await widget.controller.syncFromBackend();
      if (!mounted) return;
      showTopToast(
        context,
        title: publishNow ? 'Terkirim' : 'Dijadwalkan',
        message: publishNow
            ? 'Post berhasil publish ke ${targets.length} platform.'
            : 'Post dijadwalkan pada ${DateFormat('EEE, d MMM yyyy · HH.mm', Localizations.localeOf(context).toString()).format(_scheduledAt)} (${formatTimeZoneLabel(_scheduledAt)}).',
      );
      final firstMedia = _mediaItems.isEmpty ? null : _mediaItems.first;
      if (publishNow) {
        widget.onPostPublished(
          SocialPost(
            id: 'tmp-${DateTime.now().millisecondsSinceEpoch}',
            caption: caption,
            platform: _platforms.first,
            platforms: _platforms.toList(),
            scheduledAt: _now,
            status: PostStatus.published,
            format: _format,
            imageBytes: firstMedia?.bytes,
            imageName: firstMedia?.name,
            imageUrl: firstMedia?.url,
            mediaAttachments: _toPostMediaAttachments(),
            isFromBackend: true,
          ),
        );
      } else {
        widget.onPostScheduled(_scheduledAt);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      showTopToast(
        context,
        title: publishNow ? 'Gagal publish' : 'Gagal jadwal',
        message: formatUserError(e),
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
    } catch (e) {
      if (!mounted) return;
      showTopToast(
        context,
        title: publishNow ? 'Gagal publish' : 'Gagal jadwal',
        message: formatUserError(e),
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
    } finally {
      if (widget.socialAccountRepository == null) accountRepo.close();
      scheduleRepo.close();
      mediaRepo.close();
    }
  }

  String _guessMediaMime(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.mp4')) return 'video/mp4';
    if (lower.endsWith('.mov')) return 'video/quicktime';
    if (lower.endsWith('.webm')) return 'video/webm';
    if (lower.endsWith('.mkv')) return 'video/x-matroska';
    return 'image/jpeg';
  }

  int get _remainingMediaSlots =>
      SchedulePostRules.maxMediaCount - _mediaItems.length;

  Future<void> _pickFromLibrary() async {
    if (_remainingMediaSlots <= 0) {
      await _showRuleAlert([
        'Maksimal ${SchedulePostRules.maxMediaCount} gambar/media yang dapat diunggah dalam satu jadwal postingan.',
      ], title: 'Batas Media Tercapai');
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final brandId = prefs.getString(AuthFlow.currentBrandIdPreferenceKey);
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

    final existingIds = {
      for (final item in _mediaItems)
        if (item.uploaded?.id.isNotEmpty == true) item.uploaded!.id,
    };

    final pickedItems = await showModalBottomSheet<List<LibraryItem>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => _LibraryPickerSheet(
        brandId: brandId,
        maxSelectable: _remainingMediaSlots,
        excludedIds: existingIds,
      ),
    );

    if (pickedItems == null || pickedItems.isEmpty || !mounted) return;

    setState(() => _generatingCaption = true);
    final mediaRepo = MediaRepository();
    try {
      final toAdd = pickedItems.take(_remainingMediaSlots).toList();
      final added = <_AttachedMedia>[];
      for (final picked in toAdd) {
        Uint8List? bytes;
        if (picked.mimeType.startsWith('image/')) {
          try {
            bytes = await mediaRepo.fetchImageBytes(picked.url);
          } catch (_) {
            // Fallback tampilkan via network URL kalau fetch bytes gagal.
          }
        }
        added.add(
          _AttachedMedia(
            bytes: bytes,
            url: picked.url,
            thumbnailUrl: picked.thumbnailUrl ?? picked.url,
            name: picked.filename,
            mimeType: picked.mimeType,
            uploaded: UploadedMedia(id: picked.id, publicUrl: picked.url),
          ),
        );
      }
      if (!mounted) return;
      setState(() {
        _mediaItems.addAll(added);
        _mediaEdited = true;
      });
      showTopToast(
        context,
        title: 'Dipilih dari Pustaka',
        message: added.length == 1
            ? added.first.name
            : '${added.length} media ditambahkan.',
        icon: Icons.photo_library_outlined,
        iconColor: AppColors.teal,
      );
    } on ApiException catch (e) {
      if (mounted) {
        showTopToast(
          context,
          title: 'Gagal muat gambar',
          message: formatUserError(e),
          icon: Icons.error_outline_rounded,
          iconColor: AppColors.red,
        );
      }
    } catch (e) {
      if (mounted) {
        showTopToast(
          context,
          title: 'Gagal muat gambar',
          message: formatUserError(e),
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
    if (_remainingMediaSlots <= 0) {
      await _showRuleAlert([
        'Maksimal ${SchedulePostRules.maxMediaCount} gambar/media yang dapat diunggah dalam satu jadwal postingan.',
      ], title: 'Batas Media Tercapai');
      return;
    }

    try {
      final files = await FilePicker.pickFiles(type: FileType.media);
      if (!mounted || files.isEmpty) return;

      final remaining = _remainingMediaSlots;
      final exceeded = files.length > remaining;
      final selectedFiles = files.take(remaining);
      final added = <_AttachedMedia>[];

      for (final file in selectedFiles) {
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        if (bytes.isEmpty) continue;
        added.add(
          _AttachedMedia(
            bytes: bytes,
            name: file.name,
            mimeType: _guessMediaMime(file.name),
          ),
        );
      }

      if (added.isEmpty) {
        showDemoMessage(context, 'Gambar yang dipilih tidak dapat dibaca.');
        return;
      }

      setState(() {
        _mediaItems.addAll(added);
        _mediaEdited = true;
      });

      if (exceeded && mounted) {
        await _showRuleAlert([
          'Maksimal ${SchedulePostRules.maxMediaCount} gambar/media yang dapat diunggah. Hanya $remaining media pertama yang ditambahkan.',
        ], title: 'Batas Media Tercapai');
      }
    } on PlatformException catch (error) {
      if (mounted) {
        showDemoMessage(
          context,
          error.message ?? 'Tidak dapat membuka pemilih gambar.',
        );
      }
    }
  }

  void _removeMediaAt(int index) {
    if (index < 0 || index >= _mediaItems.length) return;
    setState(() {
      _mediaItems.removeAt(index);
      _mediaEdited = true;
    });
  }

  Future<void> _generateCaption() async {
    if (_generatingCaption) return;
    final firstImage = _mediaItems.where((m) => !m.isVideo).firstOrNull;
    if (firstImage == null) {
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
      String imageUrl;
      if (firstImage.uploaded != null &&
          firstImage.uploaded!.publicUrl.isNotEmpty) {
        imageUrl = firstImage.uploaded!.publicUrl;
      } else if (firstImage.url != null && firstImage.url!.isNotEmpty) {
        imageUrl = firstImage.url!;
      } else if (firstImage.bytes != null) {
        final prefs = await SharedPreferences.getInstance();
        final brandId = prefs.getString(AuthFlow.currentBrandIdPreferenceKey);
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
        final uploaded = await mediaRepo.uploadImageWithMeta(
          brandId: brandId,
          bytes: firstImage.bytes!,
          filename: firstImage.name,
          mimeType: firstImage.mimeType ?? _guessMediaMime(firstImage.name),
        );
        firstImage.uploaded = uploaded;
        imageUrl = uploaded.publicUrl;
      } else {
        return;
      }

      final platform = _platforms.contains('Instagram')
          ? 'instagram'
          : _platforms.contains('Facebook')
          ? 'facebook'
          : _platforms.contains('Threads')
          ? 'threads'
          : 'instagram';

      final result = await aiRepo.captionFromImage(
        imageUrl: imageUrl,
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
          message: formatUserError(e),
          icon: Icons.error_outline_rounded,
          iconColor: AppColors.red,
        );
      }
    } catch (e) {
      if (mounted) {
        showTopToast(
          context,
          title: 'Gagal buat caption',
          message: formatUserError(e),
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
                            : const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: Text(
                          _generatingCaption
                              ? VibrLocalizations.text(
                                  context,
                                  'Membaca gambar...',
                                )
                              : VibrLocalizations.text(context, 'Buat caption'),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Theme.of(
                            context,
                          ).colorScheme.primary,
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
                                foregroundColor: Theme.of(
                                  context,
                                ).colorScheme.onSurface,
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
                                icon: const Icon(Icons.send_rounded, size: 18),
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
                                      foregroundColor: Theme.of(
                                        context,
                                      ).colorScheme.onSurface,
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
    final colors = theme.colorScheme;
    String t(String value) => VibrLocalizations.text(context, value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${t('Media')} (${_mediaItems.length}/${SchedulePostRules.maxMediaCount})',
                key: const ValueKey('media-count-label'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _SmallActionButton(
                  key: const ValueKey('pick-media-library'),
                  label: t('Koleksi'),
                  icon: Icons.photo_library_outlined,
                  onPressed: _pickFromLibrary,
                ),
                _SmallActionButton(
                  key: const ValueKey('pick-media-upload'),
                  label: t('Unggah'),
                  icon: Icons.file_upload_outlined,
                  onPressed: _pickImage,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_mediaItems.isEmpty)
          Container(
            key: const ValueKey('media-empty-placeholder'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.add_photo_alternate_outlined,
                    color: colors.onSurfaceVariant,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t('Belum ada media dipilih'),
                        style: TextStyle(
                          color: colors.onSurface,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t('Unggah hingga 5 gambar atau video dari perangkat maupun koleksi.'),
                        style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          SizedBox(
            height: 88,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _mediaItems.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final item = _mediaItems[index];
                return _buildMediaThumbnail(item, index);
              },
            ),
          ),
      ],
    );
  }

  Widget _buildMediaThumbnail(_AttachedMedia item, int index) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      key: ValueKey('attached-media-$index'),
      width: 88,
      height: 88,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: ColoredBox(
              color: colors.surfaceContainerHighest,
              child: item.isVideo
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.videocam_rounded,
                          color: colors.primary,
                          size: 26,
                        ),
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.onSurfaceVariant,
                              fontSize: 9,
                            ),
                          ),
                        ),
                      ],
                    )
                  : item.bytes != null
                  ? Image.memory(item.bytes!, fit: BoxFit.cover)
                  : (item.thumbnailUrl ?? item.url) != null
                  ? Image.network(
                      item.thumbnailUrl ?? item.url!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const Icon(Icons.broken_image_outlined),
                    )
                  : const Icon(Icons.image_outlined),
            ),
          ),
          Positioned(
            left: 5,
            bottom: 5,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${index + 1}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: InkWell(
              key: ValueKey('remove-media-$index'),
              onTap: () => _removeMediaAt(index),
              customBorder: const CircleBorder(),
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 14,
                ),
              ),
            ),
          ),
        ],
      ),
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
                VibrLocalizations.text(
                  context,
                  'Caption · Ketuk untuk mengedit',
                ),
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
    final hasThreadsSelected = _platforms.contains('Threads');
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
            for (final format in SchedulePostRules.canonicalFormats)
              _ChoicePill(
                key: ValueKey('format-pill-$format'),
                label: VibrLocalizations.text(
                  context,
                  format == SchedulePostRules.formatPost ? 'Post' : format,
                ),
                selected: _format == format,
                unavailable:
                    !SchedulePostRules.isFormatAllowedForPlatforms(
                      _platforms,
                      format,
                    ),
                onTap: () => _selectFormat(format),
              ),
          ],
        ),
        if (hasThreadsSelected) ...[
          const SizedBox(height: 6),
          Text(
            VibrLocalizations.text(
              context,
              'Threads hanya mendukung tipe konten Post/Utas.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
          ),
        ],
      ],
    );
  }

  Widget _buildPlatformPicker() {
    final theme = Theme.of(context);
    final needsMedia =
        _mediaItems.isEmpty &&
        _platforms.any(
          (p) =>
              SchedulePostRules.requiresMedia(platform: p, format: _format),
        );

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
        if (_loadingPlatforms)
          Row(
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 8),
              Text(
                VibrLocalizations.text(context, 'Memeriksa koneksi...'),
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
              ),
            ],
          )
        else if (_connectedPlatforms.isEmpty)
          Container(
            key: const ValueKey('no-connected-platforms-notice'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.link_off_rounded,
                  size: 18,
                  color: AppColors.amber,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    VibrLocalizations.text(
                      context,
                      'Belum ada platform yang terhubung. Hubungkan akun media sosial di Profil → Koneksi terlebih dahulu.',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Wrap(
            spacing: 8,
            children: [
              for (final platform in _connectedPlatforms)
                _ChoicePill(
                  key: ValueKey('platform-pill-$platform'),
                  label: platform,
                  icon: switch (platform) {
                    'Instagram' => Icons.camera_alt_outlined,
                    'Facebook' => Icons.facebook_rounded,
                    'Threads' => Icons.alternate_email,
                    _ => Icons.public,
                  },
                  selected: _platforms.contains(platform),
                  unavailable:
                      !SchedulePostRules.isFormatAllowedForPlatform(
                        platform,
                        _format,
                      ),
                  onTap: () => _togglePlatform(platform),
                ),
            ],
          ),
        if (needsMedia) ...[
          const SizedBox(height: 8),
          Text(
            VibrLocalizations.text(
              context,
              'Platform dan tipe konten yang dipilih wajib menyertakan minimal 1 media (gambar atau video).',
            ),
            key: const ValueKey('media-required-hint'),
            style: const TextStyle(
              color: AppColors.amber,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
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
      builder: (context) => _DateTimePickerDialog(
        initialDateTime: _scheduledAt,
        nowProvider: widget.nowProvider,
      ),
    );
    if (selectedDateTime != null && mounted) {
      setState(() => _scheduledAt = selectedDateTime);
    }
  }
}
