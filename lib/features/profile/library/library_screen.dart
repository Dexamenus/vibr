import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/localization/vibr_localizations.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/user_error_message.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/selectable_pill.dart';
import '../../../shared/widgets/top_toast.dart';
import '../../auth/auth_flow.dart';
import '../../media/media_repository.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, this.mediaRepository});

  final MediaRepository? mediaRepository;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  late final MediaRepository _repo =
      widget.mediaRepository ?? MediaRepository();

  String _searchQuery = '';
  String _selectedFilter = 'Semua';
  bool _loading = true;
  String? _errorMessage;
  List<LibraryItem> _items = const [];
  final Set<String> _deletingIds = {};

  static const _filters = [
    'Semua',
    'Buat Gambar',
    'Hapus BG',
    'Buat Canva',
    'Unggahan',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    if (widget.mediaRepository == null) _repo.close();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final brandId = prefs.getString(AuthFlow.currentBrandIdPreferenceKey);
      if (brandId == null || brandId.isEmpty) {
        setState(() {
          _errorMessage =
              'Brand belum di-setup. Selesaikan onboarding brand dulu.';
          _loading = false;
        });
        return;
      }
      final items = await _repo.listLibrary(brandId: brandId);
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = formatUserError(e);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = formatUserError(e);
        _loading = false;
      });
    }
  }

  List<LibraryItem> get _filtered {
    final query = _searchQuery.trim().toLowerCase();
    return _items.where((item) {
      final matchesSearch =
          query.isEmpty || item.filename.toLowerCase().contains(query);
      if (_selectedFilter == 'Semua') return matchesSearch;
      return matchesSearch && item.categoryLabel == _selectedFilter;
    }).toList(growable: false);
  }

  Future<void> _confirmAndDelete(
    LibraryItem item, {
    bool closePreviewAfter = false,
  }) async {
    if (_deletingIds.contains(item.id)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        String t(String value) => VibrLocalizations.text(dialogContext, value);
        return AlertDialog(
          key: const ValueKey('delete-media-dialog'),
          backgroundColor: theme.colorScheme.surface,
          icon: const Icon(
            Icons.delete_outline_rounded,
            color: AppColors.red,
            size: 28,
          ),
          title: Text(
            t('Hapus media?'),
            textAlign: TextAlign.center,
            style: TextStyle(color: theme.colorScheme.onSurface),
          ),
          content: Text(
            t('Media ini akan dihapus dari Pustaka.'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              key: const ValueKey('cancel-delete-media'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(t('Batal')),
            ),
            FilledButton(
              key: const ValueKey('confirm-delete-media'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.red,
                foregroundColor: Colors.white,
              ),
              child: Text(t('Hapus')),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _deletingIds.add(item.id));
    try {
      await _repo.deleteMedia(item.id);
      if (!mounted) return;
      setState(() {
        _items = _items.where((i) => i.id != item.id).toList(growable: false);
        _deletingIds.remove(item.id);
      });
      if (closePreviewAfter && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      showTopToast(
        context,
        title: 'Media dihapus',
        message: 'Media berhasil dihapus dari Pustaka.',
        icon: Icons.check_circle_outline_rounded,
        iconColor: AppColors.teal,
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _deletingIds.remove(item.id));
      showTopToast(
        context,
        title: 'Gagal menghapus media',
        message: formatUserError(error),
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _deletingIds.remove(item.id));
      showTopToast(
        context,
        title: 'Gagal menghapus media',
        message: formatUserError(error),
        icon: Icons.error_outline_rounded,
        iconColor: AppColors.red,
      );
    }
  }

  String _bucketOf(BuildContext context, LibraryItem item) {
    final now = DateTime.now();
    final createdLocal = item.createdAt.toLocal();
    final sameDay =
        createdLocal.year == now.year &&
        createdLocal.month == now.month &&
        createdLocal.day == now.day;
    if (sameDay) return VibrLocalizations.text(context, 'Hari ini');
    final yesterday = now.subtract(const Duration(days: 1));
    final sameYesterday =
        createdLocal.year == yesterday.year &&
        createdLocal.month == yesterday.month &&
        createdLocal.day == yesterday.day;
    if (sameYesterday) return VibrLocalizations.text(context, 'Kemarin');
    return DateFormat(
      'd MMM yyyy',
      Localizations.localeOf(context).toString(),
    ).format(createdLocal);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String t(String value) => VibrLocalizations.text(context, value);
    final filtered = _filtered;
    final grouped = <String, List<LibraryItem>>{};
    for (final item in filtered) {
      grouped.putIfAbsent(_bucketOf(context, item), () => []).add(item);
    }
    final bucketOrder = grouped.keys.toList();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          tooltip: t('Kembali'),
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(t('Pustaka')),
        actions: [
          IconButton(
            tooltip: t('Muat ulang'),
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loading ? null : _load,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? _buildError(context, _errorMessage!)
          : RefreshIndicator(
              onRefresh: _load,
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            key: const ValueKey('library-search-field'),
                            onChanged: (value) =>
                                setState(() => _searchQuery = value),
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontSize: 15,
                            ),
                            decoration: InputDecoration(
                              hintText: t('Cari kreasi Anda'),
                              prefixIcon: Icon(
                                Icons.search,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              filled: true,
                              fillColor:
                                  theme.colorScheme.surfaceContainerHighest,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 14,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: _filters.map((filter) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: SelectablePill(
                              key: ValueKey('library-filter-$filter'),
                              label: t(filter),
                              selected: _selectedFilter == filter,
                              onTap: () =>
                                  setState(() => _selectedFilter = filter),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  if (filtered.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Padding(
                        padding: const EdgeInsets.all(40),
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.photo_library_outlined,
                                size: 48,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _items.isEmpty
                                    ? t(
                                        'Belum ada kreasi. Buat desain atau upload media untuk mulai.',
                                      )
                                    : t(
                                        'Tidak ada kreasi yang cocok dengan filter.',
                                      ),
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    for (final bucket in bucketOrder) ...[
                      _buildSectionHeader(bucket, grouped[bucket]!.length),
                      _buildGrid(grouped[bucket]!),
                      const SliverToBoxAdapter(child: SizedBox(height: 16)),
                    ],
                  const SliverToBoxAdapter(child: SizedBox(height: 32)),
                ],
              ),
            ),
    );
  }

  Widget _buildError(BuildContext context, String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 40,
              color: AppColors.red,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(VibrLocalizations.text(context, 'Coba lagi')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, int count) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Row(
          children: [
            Text(
              title,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$count ${VibrLocalizations.text(context, 'item')}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGrid(List<LibraryItem> items) {
    String t(String value) => VibrLocalizations.text(context, value);
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 20,
          crossAxisSpacing: 16,
          childAspectRatio: 0.72,
        ),
        delegate: SliverChildBuilderDelegate((context, index) {
          final item = items[index];
          final originLabel = t(item.categoryLabel);
          final isDeleting = _deletingIds.contains(item.id);
          return GestureDetector(
            key: ValueKey('library-item-${item.id}'),
            onTap: isDeleting ? null : () => _showPreview(item),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          width: double.infinity,
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerHighest,
                          child: item.url.isEmpty
                              ? const Icon(Icons.image_outlined, size: 40)
                              : Image.network(
                                  item.thumbnailUrl ?? item.url,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const Center(
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      size: 40,
                                    ),
                                  ),
                                  loadingBuilder: (_, child, progress) =>
                                      progress == null
                                      ? child
                                      : const Center(
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                ),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Material(
                          color: Colors.black.withValues(alpha: 0.6),
                          shape: const CircleBorder(),
                          child: InkWell(
                            key: ValueKey('delete-library-item-${item.id}'),
                            customBorder: const CircleBorder(),
                            onTap: isDeleting
                                ? null
                                : () => _confirmAndDelete(item),
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: isDeleting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.delete_outline_rounded,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  item.filename,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  originLabel,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          );
        }, childCount: items.length),
      ),
    );
  }

  void _showPreview(LibraryItem item) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        String t(String value) => VibrLocalizations.text(dialogContext, value);
        return Dialog(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 500),
                child: Image.network(
                  item.url,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Padding(
                    padding: EdgeInsets.all(32),
                    child: Icon(Icons.broken_image_outlined, size: 60),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.filename,
                      style: Theme.of(dialogContext).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${t(item.categoryLabel)} · ${DateFormat('d MMM yyyy HH:mm', Localizations.localeOf(dialogContext).toString()).format(item.createdAt.toLocal())}',
                      style: Theme.of(dialogContext).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          key: ValueKey('delete-preview-item-${item.id}'),
                          onPressed: () => _confirmAndDelete(
                            item,
                            closePreviewAfter: true,
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.red,
                          ),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                          ),
                          label: Text(t('Hapus')),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          child: Text(t('Tutup')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
