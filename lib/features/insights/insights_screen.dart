import 'package:flutter/material.dart';

import '../../core/localization/vibr_localizations.dart';
import '../../core/theme/app_theme.dart';
import 'insights_models.dart';
import 'widgets/custom_tab_bar.dart';
import 'tabs/overview_tab.dart';
import 'tabs/comments_tab.dart';

enum InsightsTab { overview, comments }

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({
    super.key,
    this.initialComments,
    this.initialTab = InsightsTab.overview,
    this.onTabChanged,
  });

  final List<InsightsComment>? initialComments;
  final InsightsTab initialTab;
  final ValueChanged<InsightsTab>? onTabChanged;

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  late InsightsTab _tab = widget.initialTab;

  @override
  void didUpdateWidget(covariant InsightsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      _tab = widget.initialTab;
    }
  }

  @override
  Widget build(BuildContext context) {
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
          child: _tab == InsightsTab.overview
              ? const OverviewTab()
              : CommentsTab(initialComments: widget.initialComments),
        ),
      ],
    );
  }
}
