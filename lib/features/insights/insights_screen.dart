import 'package:flutter/material.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/theme/app_theme.dart';
import 'insights_controller.dart';
import 'insights_repository.dart';
import 'widgets/custom_tab_bar.dart';
import 'tabs/overview_tab.dart';
import 'tabs/comments_tab.dart';

enum InsightsTab { overview, comments }

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({
    super.key,
    this.active = true,
    this.repository,
    this.initialTab = InsightsTab.overview,
    this.onTabChanged,
  });

  /// false = tab belum dibuka, jadi data belum dimuat.
  final bool active;
  final InsightsRepository? repository;
  final InsightsTab initialTab;
  final ValueChanged<InsightsTab>? onTabChanged;

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  late InsightsTab _tab = widget.initialTab;
  late final _controller = InsightsController(repository: widget.repository);

  @override
  void initState() {
    super.initState();
    if (widget.active) _controller.refresh();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant InsightsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _tab = widget.initialTab;
    }
    // Setelah frame ini, karena refresh() langsung memberi tahu listener.
    if (widget.active && !oldWidget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.refresh();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Selama tab lain dibuka, animasi loading di sini berhenti (hemat baterai).
    return TickerMode(enabled: widget.active, child: _buildScaffold(context));
  }

  Widget _buildScaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) => Center(
            child: SizedBox(
              width: constraints.maxWidth.clamp(0, 1100).toDouble(),
              height: constraints.maxHeight,
              child: _buildInsights(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInsights() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  VibrLocalizations.text(context, 'Wawasan'),
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontSize: 24, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 16),
              CustomTabBar(
                selectedTab: _tab,
                onTabChanged: (newTab) {
                  setState(() => _tab = newTab);
                  widget.onTabChanged?.call(newTab);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: ListenableBuilder(
            listenable: _controller,
            builder: (context, _) => _tab == InsightsTab.overview
                ? OverviewTab(controller: _controller)
                : CommentsTab(controller: _controller),
          ),
        ),
      ],
    );
  }
}
