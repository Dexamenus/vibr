import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/localization/vibr_localizations.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/selectable_pill.dart';
import '../../auth/auth_flow.dart';
import '../../media/media_repository.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _repo = MediaRepository();

  String _searchQuery = '';
  String _selectedFilter = 'Semua';
  bool _loading = true;
  String? _errorMessage;
  List<LibraryItem> _items = const [];

  static const _filters = ['Semua', 'Buat Gambar', 'Hapus BG', 'Buat Canva'];

  static const _originToFilter = <String, String>{
    'image_ai': 'Buat Gambar',
    'background_removal': 'Hapus BG',
    'canva': 'Buat Canva',
    'gallery': 'Unggahan',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _repo.close();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final brandId =
          prefs.getString(AuthFlow.currentBrandIdPreferenceKey);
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
        _errorMessage = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _loading = false;
      });
    }
  }

  List<LibraryItem> get _filtered {
    return _items.where((item) {
      final matchesSearch = _searchQuery.isEmpty ||
          item.filename.toLowerCase().contains(_searchQuery.toLowerCase());
      if (_selectedFilter == 'Semua') return matchesSearch;
      final itemFilter = _originToFilter[item.origin];
      return matchesSearch && itemFilter == _selectedFilter;
    }).toList(growable: false);
  }

  String _bucketOf(LibraryItem item) {
    final now = DateTime.now();
    final createdLocal = item.createdAt.toLocal();
    final sameDay = createdLocal.year == now.year &&
        createdLocal.month == now.month &&
        createdLocal.day == now.day;
    if (sameDay) return 'Hari ini';
    final yesterday = now.subtract(const Duration(days: 1));
    final sameYesterday = createdLocal.year == yesterday.year &&
        createdLocal.month == yesterday.month &&
        createdLocal.day == yesterday.day;
    if (sameYesterday) return 'Kemarin';
    return DateFormat('d MMM yyyy', 'id').format(createdLocal);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String t(String value) => VibrLocalizations.text(context, value);
    final filtered = _filtered;
    final grouped = <String, List<LibraryItem>>{};
    for (final item in filtered) {
      grouped.putIfAbsent(_bucketOf(item), () => []).add(item);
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
            tooltip: t('Refresh'),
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
                              Text(
                                '${_items.length} ${t('kreasi tersimpan · Semua di satu tempat')}',
                                style: theme.textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 20),
                              TextField(
                                onChanged: (value) =>
                                    setState(() => _searchQuery = value),
                                style: theme.textTheme.bodyLarge
                                    ?.copyWith(fontSize: 15),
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
                                  label: t(filter),
                                  selected: _selectedFilter == filter,
                                  onTap: () => setState(
                                    () => _selectedFilter = filter,
                                  ),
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
                                    color:
                                        theme.colorScheme.onSurfaceVariant,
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
                                    style: theme.textTheme.bodyMedium
                                        ?.copyWith(fontSize: 15),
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
                          const SliverToBoxAdapter(
                            child: SizedBox(height: 16),
                          ),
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
            Icon(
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
              label: const Text('Coba lagi'),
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
          final originLabel =
              _originToFilter[item.origin] ?? item.origin;
          return GestureDetector(
            onTap: () => _showPreview(item),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: double.infinity,
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      child: item.url.isEmpty
                          ? const Icon(
                              Icons.image_outlined,
                              size: 40,
                            )
                          : Image.network(
                              item.thumbnailUrl ?? item.url,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Center(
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
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 500),
              child: Image.network(
                item.url,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Padding(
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
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_originToFilter[item.origin] ?? item.origin} · ${DateFormat('d MMM yyyy HH:mm', 'id').format(item.createdAt.toLocal())}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Tutup'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
