import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/models/app_models.dart';
import 'core/state/app_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/auth_flow.dart';
import 'features/create/create_screen.dart';
import 'features/home/home_screen.dart';
import 'features/insights/insights_screen.dart';
import 'features/posts/post_detail_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/schedule/schedule_post_list_screen.dart';
import 'features/schedule/schedule_screen.dart';
import 'shared/widgets/app_bottom_navigation.dart';

class VibrApp extends StatefulWidget {
  const VibrApp({super.key});

  @override
  State<VibrApp> createState() => _VibrAppState();
}

class _VibrAppState extends State<VibrApp> {
  late final AppController _controller = AppController();
  ThemeMode _themeMode = ThemeMode.dark;

  @override
  void initState() {
    super.initState();
    _loadThemeMode();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadThemeMode() async {
    final preferences = await SharedPreferences.getInstance();
    final storedMode = preferences.getString('vibr.theme_mode');
    final themeMode = switch (storedMode) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };
    if (!mounted) return;
    setState(() {
      _themeMode = themeMode;
    });
    _updateSystemUi(themeMode);
  }

  Future<void> _setThemeMode(ThemeMode themeMode) async {
    setState(() {
      _themeMode = themeMode;
    });
    _updateSystemUi(themeMode);
    final preferences = await SharedPreferences.getInstance();
    final value = switch (themeMode) {
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
      ThemeMode.dark => 'dark',
    };
    await preferences.setString('vibr.theme_mode', value);
  }

  void _updateSystemUi(ThemeMode themeMode) {
    final brightness = switch (themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness,
    };
    final isLight = brightness == Brightness.light;
    final background = isLight
        ? const Color(0xFFF6F5FA)
        : AppColors.background;
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: background,
        statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: background,
        systemNavigationBarIconBrightness: isLight
            ? Brightness.dark
            : Brightness.light,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Vibr',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _themeMode,
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: AuthFlow(
        controller: _controller,
        appBuilder: (onSignOut) => _VibrHome(
          controller: _controller,
          onSignOut: onSignOut,
          themeMode: _themeMode,
          onThemeModeChanged: _setThemeMode,
        ),
      ),
    );
  }
}

class _VibrHome extends StatefulWidget {
  const _VibrHome({
    required this.controller,
    required this.onSignOut,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final AppController controller;
  final Future<void> Function() onSignOut;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  State<_VibrHome> createState() => _VibrHomeState();
}

class _VibrHomeState extends State<_VibrHome> {
  int _selectedIndex = 0;
  int _scheduleVersion = 0;
  int _createVersion = 0;
  DateTime? _selectedScheduleDate;
  SocialPost? _editingPost;

  void _onNavigationSelected(int index) {
    if (index < 0 || index > 4 || index == _selectedIndex) return;
    setState(() {
      _selectedIndex = index;
      if (index != 2) _editingPost = null;
    });
  }

  void _openCreate() {
    setState(() {
      _editingPost = null;
      _selectedIndex = 2;
    });
  }

  void _onPostScheduled(DateTime dateTime) {
    setState(() {
      _selectedScheduleDate = dateTime;
      _scheduleVersion++;
      _createVersion++;
      _selectedIndex = 1;
      _editingPost = null;
    });
  }

  void _onPostPublished(SocialPost post) {
    setState(() {
      _selectedScheduleDate = post.scheduledAt;
      _scheduleVersion++;
      _createVersion++;
      _selectedIndex = 1;
      _editingPost = null;
    });
    _openPostDetail(post);
  }

  void _editPost(SocialPost post) {
    setState(() {
      _editingPost = post;
      _selectedIndex = 2;
    });
  }

  void _onPostUpdated(DateTime dateTime) {
    setState(() {
      _selectedScheduleDate = dateTime;
      _scheduleVersion++;
      _createVersion++;
      _selectedIndex = 1;
      _editingPost = null;
    });
  }

  void _openPostDetail(SocialPost post) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => PostDetailScreen(post: post),
      ),
    );
  }

  void _openScheduleList({DateTime? selectedDate}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => SchedulePostListScreen(
          controller: widget.controller,
          initialDate: selectedDate,
          onPostTap: _openPostDetail,
          onPostEdit: _editPost,
          onCreate: _openCreate,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: SizedBox(
            width: constraints.maxWidth.clamp(0, 1200).toDouble(),
            height: constraints.maxHeight,
            child: IndexedStack(
              index: _selectedIndex,
              children: [
                HomeScreen(
                  controller: widget.controller,
                  onOpenScheduleList: () => _openScheduleList(),
                  showBottomNavigation: false,
                  onNavigationSelected: _onNavigationSelected,
                  onOpenSchedule: () => _onNavigationSelected(1),
                ),
                ScheduleScreen(
                  key: ValueKey(_scheduleVersion),
                  controller: widget.controller,
                  initialSelectedDate: _selectedScheduleDate,
                  onCreate: _openCreate,
                  onPostTap: (post) {
                    if (post.status == PostStatus.scheduled) {
                      _openScheduleList(selectedDate: post.scheduledAt);
                    } else {
                      _openPostDetail(post);
                    }
                  },
                  onPostEdit: _editPost,
                  onNavigationSelected: _onNavigationSelected,
                  showBottomNavigation: false,
                ),
                CreateScreen(
                  key: ValueKey(
                    '${_editingPost?.id ?? 'create'}-$_createVersion',
                  ),
                  controller: widget.controller,
                  onNavigationSelected: _onNavigationSelected,
                  onPostScheduled: _onPostScheduled,
                  onPostPublished: _onPostPublished,
                  onPostUpdated: _onPostUpdated,
                  initialPost: _editingPost,
                  showBottomNavigation: false,
                ),
                const InsightsScreen(),
                ProfileScreen(
                  onBack: () => _onNavigationSelected(0),
                  onSignOut: widget.onSignOut,
                  themeMode: widget.themeMode,
                  onThemeModeChanged: widget.onThemeModeChanged,
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: AppBottomNavigation(
          selectedIndex: _selectedIndex,
          onSelected: _onNavigationSelected,
        ),
      ),
    );
  }
}
