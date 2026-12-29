import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/config/app_features.dart';
import '../../core/localization/vibr_localizations.dart';

class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLight = theme.brightness == Brightness.light;
    final labels = List.generate(
      5,
      (index) => VibrLocalizations.navigation(context, index),
    );
    final icons = [
      (Icons.home_outlined, Icons.home_rounded),
      (Icons.calendar_month_outlined, Icons.calendar_month_rounded),
      (Icons.add_rounded, Icons.add_rounded),
      (Icons.insights_outlined, Icons.insights_rounded),
      (Icons.person_outline_rounded, Icons.person_rounded),
    ];

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isLight ? 0.12 : 0.3),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface.withValues(
                        alpha: isLight ? 0.92 : 0.88,
                      ),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant.withValues(
                          alpha: isLight ? 0.8 : 0.58,
                        ),
                      ),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: SizedBox(
                        height: 70,
                        child: Row(
                          children: [
                            for (final index in [
                              0,
                              1,
                              2,
                              if (AppFeatures.insights) 3,
                              4,
                            ])
                              Expanded(
                                child: _BottomNavigationDestination(
                                  label: labels[index],
                                  icon: icons[index].$1,
                                  selectedIcon: icons[index].$2,
                                  selected: selectedIndex == index,
                                  isCreateAction: index == 2,
                                  onTap: () => onSelected(index),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavigationDestination extends StatelessWidget {
  const _BottomNavigationDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.isCreateAction,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final bool isCreateAction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;
    final indicatorColor = isCreateAction
        ? colors.primary
        : selected
        ? colors.primary.withValues(alpha: isLight ? 0.13 : 0.22)
        : Colors.transparent;
    final iconColor = isCreateAction
        ? colors.onPrimary
        : selected
        ? colors.primary
        : colors.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                width: isCreateAction ? 38 : 44,
                height: isCreateAction ? 38 : 34,
                decoration: BoxDecoration(
                  color: indicatorColor,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  selected ? selectedIcon : icon,
                  size: 21,
                  color: iconColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: selected ? colors.primary : colors.onSurfaceVariant,
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
