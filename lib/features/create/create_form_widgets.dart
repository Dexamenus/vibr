part of 'create_screen.dart';

class _ChoicePill extends StatelessWidget {
  const _ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.unavailable = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool unavailable;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final foregroundColor = selected
        ? colorScheme.onPrimary
        : unavailable
        ? colorScheme.onSurfaceVariant.withValues(alpha: 0.45)
        : colorScheme.onSurfaceVariant;

    return ChoiceChip(
      label: Text(label),
      avatar: icon == null
          ? null
          : Icon(icon, size: 14, color: foregroundColor),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      backgroundColor: unavailable
          ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.45)
          : colorScheme.surface,
      selectedColor: colorScheme.primary,
      side: BorderSide(
        color: selected
            ? colorScheme.primary
            : unavailable
            ? Theme.of(context).dividerColor.withValues(alpha: 0.45)
            : Theme.of(context).dividerColor,
      ),
      labelStyle: TextStyle(color: foregroundColor, fontSize: 11),
      shape: const StadiumBorder(),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _SmallActionButton extends StatelessWidget {
  const _SmallActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 34,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: colorScheme.onSurface,
          backgroundColor: colorScheme.surfaceContainerHighest,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: icon == null
            ? Text(label)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 14),
                  const SizedBox(width: 5),
                  Text(label),
                ],
              ),
      ),
    );
  }
}

class _LibraryPickerSheet extends StatefulWidget {
  const _LibraryPickerSheet({
    required this.brandId,
    required this.maxSelectable,
    this.excludedIds = const {},
  });

  final String brandId;
  final int maxSelectable;
  final Set<String> excludedIds;

  @override
  State<_LibraryPickerSheet> createState() => _LibraryPickerSheetState();
}

class _LibraryPickerSheetState extends State<_LibraryPickerSheet> {
  final _repo = MediaRepository();
  bool _loading = true;
  String? _errorMessage;
  List<LibraryItem> _items = const [];
  final List<LibraryItem> _selected = [];
  String _filter = 'Semua';

  static const _filters = ['Semua', 'Buat Gambar', 'Buat Canva', 'Unggahan'];

  static const _originToFilter = <String, String>{
    'image_ai': 'Buat Gambar',
    'canva': 'Buat Canva',
    'gallery': 'Unggahan',
    'background_removal': 'Hapus BG',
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
      final items = await _repo.listLibrary(brandId: widget.brandId);
      if (!mounted) return;
      setState(() {
        _items = items
            .where(
              (i) =>
                  (i.mimeType.startsWith('image/') ||
                      i.mimeType.startsWith('video/')) &&
                  !widget.excludedIds.contains(i.id),
            )
            .toList();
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
    if (_filter == 'Semua') return _items;
    return _items
        .where((i) => _originToFilter[i.origin] == _filter)
        .toList(growable: false);
  }

  void _toggleItem(LibraryItem item) {
    final existingIndex = _selected.indexWhere((s) => s.id == item.id);
    if (existingIndex != -1) {
      setState(() => _selected.removeAt(existingIndex));
      return;
    }
    if (_selected.length >= widget.maxSelectable) {
      showTopToast(
        context,
        title: 'Batas media tercapai',
        message:
            'Maksimal ${SchedulePostRules.maxMediaCount} gambar/media yang dapat dipilih.',
        icon: Icons.warning_amber_rounded,
        iconColor: AppColors.amber,
      );
      return;
    }
    setState(() => _selected.add(item));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = _filtered;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scrollCtrl) => Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: theme.dividerColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        VibrLocalizations.text(context, 'Pilih dari Pustaka'),
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        '${_selected.length}/${widget.maxSelectable} ${VibrLocalizations.text(context, 'dipilih')}',
                        style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded),
                  onPressed: _loading ? null : _load,
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                for (final f in _filters) ...[
                  ChoiceChip(
                    label: Text(VibrLocalizations.text(context, f)),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _errorMessage!,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.photo_library_outlined,
                          size: 40,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          VibrLocalizations.text(
                            context,
                            'Belum ada media di Pustaka.',
                          ),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  )
                : GridView.builder(
                    controller: scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          childAspectRatio: 1,
                        ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      final selectedIndex = _selected.indexWhere(
                        (s) => s.id == item.id,
                      );
                      final isSelected = selectedIndex != -1;
                      return GestureDetector(
                        onTap: () => _toggleItem(item),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                decoration: BoxDecoration(
                                  color:
                                      theme.colorScheme.surfaceContainerHighest,
                                  border: isSelected
                                      ? Border.all(
                                          color: AppColors.accent,
                                          width: 2.5,
                                        )
                                      : null,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Image.network(
                                  item.thumbnailUrl ?? item.url,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const Center(
                                    child: Icon(Icons.broken_image_outlined),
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
                            if (isSelected)
                              Positioned(
                                top: 6,
                                right: 6,
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: AppColors.accent,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    '${selectedIndex + 1}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: PrimaryButton(
                label: _selected.isEmpty
                    ? VibrLocalizations.text(context, 'Pilih media')
                    : '${VibrLocalizations.text(context, 'Tambahkan')} (${_selected.length})',
                onPressed: _selected.isEmpty
                    ? null
                    : () => Navigator.of(context).pop(List<LibraryItem>.from(_selected)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
