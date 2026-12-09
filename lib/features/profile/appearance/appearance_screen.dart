import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/selectable_pill.dart';
import '../../../shared/widgets/surface_card.dart';

class AppearanceScreen extends StatefulWidget {
  const AppearanceScreen({
    super.key,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  State<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends State<AppearanceScreen> {
  late ThemeMode _selectedThemeMode;
  String _selectedAccent = 'Ungu';

  @override
  void initState() {
    super.initState();
    _selectedThemeMode = widget.themeMode;
  }

  final Map<String, Color> _accentColors = {
    'Ungu': AppColors.accent,
    'Biru': const Color(0xFF6495ED),
    'Mint': AppColors.teal,
    'Merah Muda': const Color(0xFFE5A4B4),
  };

  String get _themeLabel => switch (_selectedThemeMode) {
    ThemeMode.dark => 'Gelap',
    ThemeMode.light => 'Terang',
    ThemeMode.system => 'Sistem',
  };

  void _handleAccentChange(String accent) {
    setState(() => _selectedAccent = accent);
  }

  void _handleThemeChange(ThemeMode mode) {
    setState(() => _selectedThemeMode = mode);
    widget.onThemeModeChanged(mode);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          tooltip: 'Kembali',
          icon: Icon(
            Icons.arrow_back,
            color: Theme.of(context).colorScheme.onSurface,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Tampilan',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: SizedBox(
            width: constraints.maxWidth.clamp(0, 720).toDouble(),
            child: ListView(
              padding: EdgeInsets.symmetric(
                horizontal: constraints.maxWidth < 420 ? 16 : 24,
                vertical: 8,
              ),
              children: [
                Text(
                  'Jadikan ruang kerja Anda terasa seperti milik sendiri.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                Text('Tema', style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _buildThemeOption(
                      'Gelap',
                      ThemeMode.dark,
                      _buildDarkMockup(),
                    ),
                    _buildThemeOption(
                      'Terang',
                      ThemeMode.light,
                      _buildLightMockup(),
                    ),
                    _buildThemeOption(
                      'Sistem',
                      ThemeMode.system,
                      _buildSystemMockup(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  '$_themeLabel dipilih. Tema sistem mengikuti tampilan perangkat Anda.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 32),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Warna aksen',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      '$_selectedAccent dipilih',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SurfaceCard(
                  padding: const EdgeInsets.symmetric(
                    vertical: 20,
                    horizontal: 12,
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceEvenly,
                    spacing: 12,
                    runSpacing: 12,
                    children: _accentColors.entries
                        .map(
                          (entry) => _buildColorOption(entry.key, entry.value),
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  'Pratinjau',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                SurfaceCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.auto_awesome,
                            color: _accentColors[_selectedAccent],
                            size: 24,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Ruang kerja kreatif Anda',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _getPreviewDescription(),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Tema ${_themeLabel.toLowerCase()} · Aksen ${_selectedAccent.toLowerCase()}',
                        style: TextStyle(
                          color: _accentColors[_selectedAccent]!.withValues(
                            alpha: 0.9,
                          ),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _getPreviewDescription() {
    final themeText = switch (widget.themeMode) {
      ThemeMode.dark => 'Kanvas gelap yang tenang',
      ThemeMode.light => 'Kanvas terang yang bersih',
      ThemeMode.system => 'Kanvas dinamis yang menyesuaikan perangkat',
    };
    return '$themeText dengan sorotan ${_selectedAccent.toLowerCase()} untuk menjaga konten Anda tetap fokus.';
  }

  Widget _buildThemeOption(String title, ThemeMode mode, Widget mockup) {
    final isSelected = _selectedThemeMode == mode;
    return GestureDetector(
      onTap: () => _handleThemeChange(mode),
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected
                    ? _accentColors[_selectedAccent]!
                    : AppColors.border,
                width: isSelected ? 2 : 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: mockup,
            ),
          ),
          const SizedBox(height: 8),
          SelectablePill(
            label: title,
            selected: isSelected,
            onTap: () => _handleThemeChange(mode),
          ),
        ],
      ),
    );
  }

  Widget _buildColorOption(String name, Color color) {
    final isSelected = _selectedAccent == name;
    return GestureDetector(
      onTap: () => _handleAccentChange(name),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: isSelected
                ? const Icon(Icons.check, color: Colors.white, size: 22)
                : null,
          ),
          const SizedBox(height: 8),
          Text(
            name,
            style: TextStyle(
              color: isSelected
                  ? Theme.of(context).colorScheme.onSurface
                  : Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDarkMockup() {
    return Container(
      color: const Color(0xFF1E1E1E),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 16,
            height: 16,
            decoration: const BoxDecoration(
              color: Color(0xFF2C2C2C),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(height: 8),
          Container(width: 40, height: 4, color: const Color(0xFF424242)),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            height: 20,
            decoration: BoxDecoration(
              color: const Color(0xFF2C2C2C),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const Spacer(),
          Container(
            width: 24,
            height: 4,
            color: _accentColors[_selectedAccent],
          ),
        ],
      ),
    );
  }

  Widget _buildLightMockup() {
    return Container(
      color: const Color(0xFFF5F5F5),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 16,
            height: 16,
            decoration: const BoxDecoration(
              color: Color(0xFFE0E0E0),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(height: 8),
          Container(width: 40, height: 4, color: const Color(0xFFBDBDBD)),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            height: 20,
            decoration: BoxDecoration(
              color: const Color(0xFFE0E0E0),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const Spacer(),
          Container(width: 24, height: 4, color: const Color(0xFF9E9E9E)),
        ],
      ),
    );
  }

  Widget _buildSystemMockup() {
    return Row(
      children: [
        Expanded(child: _buildDarkMockup()),
        Expanded(child: _buildLightMockup()),
      ],
    );
  }
}
