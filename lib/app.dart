import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/models/app_models.dart';
import 'core/localization/vibr_localizations.dart';
import 'core/state/app_controller.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/auth_flow.dart';
import 'features/chatbot/chatbot_screen.dart';
import 'features/create/create_screen.dart';
import 'features/home/home_screen.dart';
import 'features/insights/insights_screen.dart';
import 'features/notifications/notification_center_controller.dart';
import 'features/notifications/notification_repository.dart';
import 'features/posts/post_detail_screen.dart';
import 'features/profile/notifications/notifications_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/posts/published_posts_screen.dart';
import 'features/schedule/schedule_post_list_screen.dart';
import 'features/schedule/schedule_screen.dart';
import 'shared/widgets/app_bottom_navigation.dart';
import 'shared/widgets/top_toast.dart';

class VibrApp extends StatefulWidget {
  const VibrApp({super.key});

  @override
  State<VibrApp> createState() => _VibrAppState();
}

class _VibrAppState extends State<VibrApp> with WidgetsBindingObserver {
  late final AppController _controller = AppController();
  ThemeMode _themeMode = ThemeMode.system;
  String _accentName = 'Ungu';
  Locale _locale = const Locale('en', 'US');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updateAppAppearance();
    _updateSystemUi(_themeMode);
    _loadThemeMode();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadThemeMode() async {
    final preferences = await SharedPreferences.getInstance();
    final storedMode = preferences.getString('vibr.theme_mode');
    final storedAccent = preferences.getString('vibr.accent_name');
    final storedLanguage = preferences.getString('vibr.language');
    final themeMode = switch (storedMode) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.system,
    };
    if (!mounted) return;
    setState(() {
      _themeMode = themeMode;
      _accentName = _validAccent(storedAccent);
      _locale = storedLanguage == 'id'
          ? const Locale('id', 'ID')
          : const Locale('en', 'US');
    });
    _updateAppAppearance();
    _updateSystemUi(themeMode);
  }

  String _validAccent(String? name) => switch (name) {
    'Biru' || 'Mint' || 'Merah Muda' => name!,
    _ => 'Ungu',
  };

  Brightness get _effectiveBrightness => switch (_themeMode) {
    ThemeMode.light => Brightness.light,
    ThemeMode.dark => Brightness.dark,
    ThemeMode.system =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness,
  };

  void _updateAppAppearance() {
    AppColors.setAppearance(
      accentName: _accentName,
      brightness: _effectiveBrightness,
    );
  }

  Future<void> _setThemeMode(ThemeMode themeMode) async {
    setState(() {
      _themeMode = themeMode;
      _updateAppAppearance();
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

  Future<void> _setAccentName(String accentName) async {
    setState(() {
      _accentName = _validAccent(accentName);
      _updateAppAppearance();
    });
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('vibr.accent_name', _accentName);
  }

  Future<void> _setLocale(Locale locale) async {
    final language = locale.languageCode == 'id' ? 'id' : 'en';
    setState(() {
      _locale = language == 'id'
          ? const Locale('id', 'ID')
          : const Locale('en', 'US');
    });
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('vibr.language', language);
  }

  @override
  void didChangePlatformBrightness() {
    if (_themeMode != ThemeMode.system) return;
    setState(_updateAppAppearance);
    _updateSystemUi(_themeMode);
  }

  void _updateSystemUi(ThemeMode themeMode) {
    final brightness = switch (themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system =>
        WidgetsBinding.instance.platformDispatcher.platformBrightness,
    };
    final isLight = brightness == Brightness.light;
    final background = isLight ? const Color(0xFFF6F5FA) : AppColors.background;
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
      locale: _locale,
      supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: AuthFlow(
        controller: _controller,
        onLocaleChanged: _setLocale,
        appBuilder: (onSignOut) => _VibrHome(
          controller: _controller,
          onSignOut: onSignOut,
          themeMode: _themeMode,
          onThemeModeChanged: _setThemeMode,
          accentName: _accentName,
          onAccentChanged: _setAccentName,
          locale: _locale,
          onLocaleChanged: _setLocale,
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
    required this.accentName,
    required this.onAccentChanged,
    required this.locale,
    required this.onLocaleChanged,
  });

  final AppController controller;
  final Future<void> Function() onSignOut;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final String accentName;
  final ValueChanged<String> onAccentChanged;
  final Locale locale;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<_VibrHome> createState() => _VibrHomeState();
}

class _VibrHomeState extends State<_VibrHome> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  InsightsTab _insightsTab = InsightsTab.overview;
  int _scheduleVersion = 0;
  int _createVersion = 0;
  int _homeRefreshToken = 0;
  int _scheduleRefreshToken = 0;
  DateTime? _selectedScheduleDate;
  SocialPost? _editingPost;
  late final NotificationCenterController _notificationController =
      NotificationCenterController(
        onNewPublishingAlert: _handleNewPublishingAlert,
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.controller.user == null) widget.controller.loadUser();
    _notificationController.init();
    _notificationController.startPolling();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notificationController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _notificationController.refresh(emitAlertsForNew: true);
      _refreshCurrentTab();
    }
  }

  void _refreshCurrentTab() {
    if (!mounted) return;
    setState(() {
      if (_selectedIndex == 0) {
        _homeRefreshToken++;
      } else if (_selectedIndex == 1) {
        _scheduleRefreshToken++;
      }
    });
    if (_selectedIndex == 0) {
      _notificationController.refresh();
    } else if (_selectedIndex == 4) {
      widget.controller.loadUser();
      _notificationController.refresh();
    }
  }

  void _handleNewPublishingAlert(AppNotification notification) {
    if (!mounted) return;
    showTopToast(
      context,
      title: notification.title,
      message: notification.message,
      icon: notification.isFailure
          ? Icons.error_outline_rounded
          : Icons.check_circle_outline_rounded,
      iconColor: notification.isFailure ? AppColors.red : AppColors.teal,
      duration: const Duration(seconds: 4),
    );
    widget.controller.syncFromBackend();
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            NotificationsScreen(controller: _notificationController),
      ),
    );
    _refreshCurrentTab();
  }

  Future<void> _handleSignOut() async {
    await _notificationController.unregisterDeviceToken();
    await widget.onSignOut();
  }

  void _onNavigationSelected(int index) {
    if (index < 0 || index > 4) return;
    if (index == _selectedIndex) {
      _refreshCurrentTab();
      return;
    }
    if (index == 0) {
      _notificationController.refresh();
    } else if (index == 4) {
      widget.controller.loadUser();
      _notificationController.refresh();
    }
    setState(() {
      _selectedIndex = index;
      if (index == 0) _homeRefreshToken++;
      if (index == 1) _scheduleRefreshToken++;
      if (index != 2) _editingPost = null;
    });
  }

  void _openCreate() {
    setState(() {
      _editingPost = null;
      _selectedIndex = 2;
    });
  }

  void _openInsights(InsightsTab tab) {
    setState(() {
      _insightsTab = tab;
      _selectedIndex = 3;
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
    _notificationController.refresh(emitAlertsForNew: true);
  }

  void _onPostPublished(SocialPost post) {
    setState(() {
      _selectedScheduleDate = post.scheduledAt;
      _scheduleVersion++;
      _createVersion++;
      _selectedIndex = 1;
      _editingPost = null;
    });
    _notificationController.refresh(emitAlertsForNew: true);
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

  Future<void> _openPostDetail(SocialPost post) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            PostDetailScreen(post: post, controller: widget.controller),
      ),
    );
    _refreshCurrentTab();
  }

  Future<void> _openPublishedPosts() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => PublishedPostsScreen(
          controller: widget.controller,
          onPostTap: _openPostDetail,
          onPostEdit: _editPost,
        ),
      ),
    );
    _refreshCurrentTab();
  }

  Future<void> _openScheduleList({DateTime? selectedDate}) async {
    await Navigator.of(context).push(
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
    _refreshCurrentTab();
  }

  Future<void> _openChatbot() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => ChatbotScreen(controller: widget.controller),
      ),
    );
    _refreshCurrentTab();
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
                ListenableBuilder(
                  listenable: _notificationController,
                  builder: (context, _) => HomeScreen(
                    controller: widget.controller,
                    active: _selectedIndex == 0,
                    refreshToken: _homeRefreshToken,
                    onOpenScheduleList: () => _openScheduleList(),
                    onOpenPublishedPosts: _openPublishedPosts,
                    onOpenInsightsOverview: () =>
                        _openInsights(InsightsTab.overview),
                    onOpenInsightsComments: () =>
                        _openInsights(InsightsTab.comments),
                    onOpenProfile: () => _onNavigationSelected(4),
                    onOpenNotifications: _openNotifications,
                    unreadNotifications: _notificationController.unreadCount,
                    showBottomNavigation: false,
                    onNavigationSelected: _onNavigationSelected,
                    onOpenSchedule: () => _onNavigationSelected(1),
                    onPostTap: _openPostDetail,
                  ),
                ),
                ScheduleScreen(
                  key: ValueKey(_scheduleVersion),
                  controller: widget.controller,
                  active: _selectedIndex == 1,
                  refreshToken: _scheduleRefreshToken,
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
                  active: _selectedIndex == 2,
                  onNavigationSelected: _onNavigationSelected,
                  onPostScheduled: _onPostScheduled,
                  onPostPublished: _onPostPublished,
                  onPostUpdated: _onPostUpdated,
                  initialPost: _editingPost,
                  showBottomNavigation: false,
                ),
                InsightsScreen(
                  active: _selectedIndex == 3,
                  initialTab: _insightsTab,
                  onTabChanged: (tab) => _insightsTab = tab,
                ),
                ProfileScreen(
                  controller: widget.controller,
                  notificationController: _notificationController,
                  onBack: () => _onNavigationSelected(0),
                  onSignOut: _handleSignOut,
                  themeMode: widget.themeMode,
                  onThemeModeChanged: widget.onThemeModeChanged,
                  accentName: widget.accentName,
                  onAccentChanged: widget.onAccentChanged,
                  locale: widget.locale,
                  onLocaleChanged: widget.onLocaleChanged,
                ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: _ChatbotFloatingButton(onPressed: _openChatbot),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: AppBottomNavigation(
        selectedIndex: _selectedIndex,
        onSelected: _onNavigationSelected,
      ),
    );
  }
}

class _ChatbotFloatingButton extends StatelessWidget {
  const _ChatbotFloatingButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: VibrLocalizations.text(context, 'Asisten AI'),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          FloatingActionButton(
            key: const ValueKey('chatbot-fab'),
            heroTag: 'chatbot-fab',
            onPressed: onPressed,
            backgroundColor: colors.surface,
            elevation: 4,
            shape: const CircleBorder(),
            child: const Padding(
              padding: EdgeInsets.all(2),
              child: ChatbotAvatar(size: 52),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: IgnorePointer(
              child: Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(
                  color: AppColors.teal,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    width: 2,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
