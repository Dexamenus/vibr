import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/models/app_models.dart';
import '../../core/state/app_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_bottom_navigation.dart';
import '../../shared/widgets/primary_button.dart';
import '../../shared/widgets/show_demo_message.dart';
import '../../shared/widgets/surface_card.dart';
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
  String _defaultCaption = _sampleCaption;
  late DateTime _scheduledAt;
  late String _format;
  late final Set<String> _platforms;
  Uint8List? _imageBytes;
  String? _imageName;

  @override
  void initState() {
    super.initState();
    final post = widget.initialPost;
    _captionController = TextEditingController(
      text: post?.caption ?? _sampleCaption,
    );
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
    _captionController.dispose();
    super.dispose();
  }

  void _togglePlatform(String platform) {
    setState(() {
      if (!_platforms.add(platform)) _platforms.remove(platform);
    });
  }

  Future<void> _showSchedulePrompt() async {
    if (widget.initialPost case final post?) {
      if (_platforms.isEmpty) {
        showDemoMessage(context, 'Pilih setidaknya satu platform.');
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
      return;
    }

    final action = await showDialog<_PublishAction>(
      context: context,
      builder: (context) => const _PublishOptionsDialog(),
    );
    if (!mounted || action == null) return;

    if (action == _PublishAction.postNow) {
      final post = _createPost(DateTime.now(), PostStatus.published);
      if (post != null) widget.onPostPublished(post);
      return;
    }

    if (_createPost(_scheduledAt, PostStatus.scheduled) == null) return;
    widget.onPostScheduled(_scheduledAt);
  }

  SocialPost? _createPost(DateTime dateTime, PostStatus status) {
    if (_platforms.isEmpty) {
      showDemoMessage(context, 'Pilih setidaknya satu platform.');
      return null;
    }
    return widget.controller.addPost(
      caption: _captionController.text.trim(),
      platform: _platforms.first,
      platforms: _platforms.toList(),
      scheduledAt: dateTime,
      format: _format,
      imageBytes: _imageBytes,
      imageName: _imageName,
      status: status,
    );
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
    final prompt = await showDialog<String>(
      context: context,
      builder: (context) => const _CaptionPromptDialog(),
    );
    if (!mounted || prompt == null) return;
    final topic = prompt.trim();
    final capitalizedTopic = '${topic[0].toUpperCase()}${topic.substring(1)}';
    _captionController.text =
        '$capitalizedTopic ✨\n\n'
        '${VibrLocalizations.text(context, 'Sedikit inspirasi untuk harimu.')}\n'
        '${VibrLocalizations.text(context, '#IdeSegar')}';
    showDemoMessage(context, 'Caption dibuat dari prompt kamu.');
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
                        onPressed: _generateCaption,
                        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: Text(
                          VibrLocalizations.text(context, 'Buat caption'),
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
                          const SizedBox(height: 16),
                          Divider(
                            height: 1,
                            color: Theme.of(context).dividerColor,
                          ),
                          const SizedBox(height: 16),
                          _buildDateTimeSelector(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (widget.initialPost == null)
                      PrimaryButton(
                        label: VibrLocalizations.text(context, 'Jadwalkan'),
                        icon: Icons.calendar_month_rounded,
                        onPressed: _showSchedulePrompt,
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 54,
                              child: OutlinedButton(
                                key: const ValueKey('cancel-edit-post'),
                                onPressed: () => widget.onNavigationSelected(1),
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
                              label: VibrLocalizations.text(
                                context,
                                'Simpan perubahan',
                              ),
                              icon: Icons.save_outlined,
                              onPressed: _showSchedulePrompt,
                            ),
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
                  'Perbarui media, caption, dan waktu publikasi.',
                )
              : VibrLocalizations.text(
                  context,
                  'Siapkan media, caption, dan waktu publikasi.',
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
              ? Image.asset(
                  'assets/img/Violet orbits artwork.png',
                  width: 76,
                  height: 76,
                  fit: BoxFit.cover,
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
                    onPressed: () => showDemoMessage(
                      context,
                      'Koleksi media kamu siap digunakan.',
                    ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          VibrLocalizations.text(context, 'Caption · Ketuk untuk mengedit'),
          style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('caption-field'),
          controller: _captionController,
          minLines: 3,
          maxLines: 5,
          style: theme.textTheme.bodyLarge?.copyWith(fontSize: 12, height: 1.4),
          decoration: InputDecoration(
            filled: true,
            fillColor: theme.colorScheme.surface,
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
            for (final platform in ['Instagram', 'Facebook'])
              _ChoicePill(
                label: platform,
                icon: platform == 'Instagram'
                    ? Icons.camera_alt_outlined
                    : Icons.facebook_rounded,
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
              VibrLocalizations.text(context, 'WIB (UTC+7)'),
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
