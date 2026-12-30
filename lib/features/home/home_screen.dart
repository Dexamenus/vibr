import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/models/app_models.dart';
import '../../core/models/dashboard_home.dart';
import '../../core/localization/vibr_localizations.dart';
import '../../core/network/user_error_message.dart';
import '../../core/state/app_controller.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_bottom_navigation.dart';
import '../../shared/widgets/metric_card.dart';
import '../../shared/widgets/section_heading.dart';
import '../auth/auth_flow.dart';
import '../auth/auth_repository.dart';
import '../dashboard/dashboard_repository.dart';
import '../profile/profile_photo.dart';
import '../schedule/schedule_post_tile.dart';
import '../../shared/widgets/top_toast.dart';
import '../canva/canva_connection.dart';
import '../canva/canva_flow.dart';
import '../create/create_with_ai_screen.dart';
import '../remove_background/remove_background_screen.dart';

// HomeScreen = halaman Beranda. Pakai StatefulWidget karena menyimpan objek yang
// hidup selama halaman ada (CanvaConnection) dan perlu dibuang di dispose().
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onOpenScheduleList,
    required this.onOpenPublishedPosts,
    required this.onOpenInsightsOverview,
    this.onOpenInsightsComments,
    required this.onOpenProfile,
    this.onOpenNotifications,
    this.unreadNotifications = 0,
    this.onNavigationSelected,
    this.onOpenSchedule,
    this.onPostTap,
    this.showBottomNavigation = true,
    this.active = true,
    this.refreshToken = 0,
    this.dashboardRepository,
  });

  final AppController controller;
  final VoidCallback onOpenScheduleList;
  final VoidCallback onOpenPublishedPosts;
  final VoidCallback onOpenInsightsOverview;
  // null = kartu komentar tidak bisa ditekan.
  final VoidCallback? onOpenInsightsComments;
  final VoidCallback onOpenProfile;
  final VoidCallback? onOpenNotifications;
  final int unreadNotifications;
  final ValueChanged<int>? onNavigationSelected;
  final VoidCallback? onOpenSchedule;
  final ValueChanged<SocialPost>? onPostTap;
  final bool showBottomNavigation;
  final bool active;
  final int refreshToken;
  final DashboardRepository? dashboardRepository;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Fallback kalau dashboard backend belum loaded.
  static const _fallbackUserName = 'Teman VIBR';

  final _canva = CanvaConnection();
  final _tokenStore = SecureAccessTokenStore();
  late final DashboardRepository _dashboardRepo =
      widget.dashboardRepository ??
      DashboardRepository(tokenReader: _tokenStore.read);

  DashboardHome? _dashboardData;
  bool _loadingDashboard = true;
  Object? _dashboardError;

  @override
  void initState() {
    super.initState();
    if (widget.active) {
      _refreshHome();
    } else {
      _loadingDashboard = false;
    }
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final becameActive = widget.active && !oldWidget.active;
    final refreshRequested =
        widget.active && widget.refreshToken != oldWidget.refreshToken;
    if (becameActive || refreshRequested) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshHome();
      });
    }
  }

  Future<void> _refreshHome() async {
    await Future.wait([
      _loadDashboard(),
      widget.controller.syncFromBackend(),
    ]);
  }

  Future<void> _loadDashboard() async {
    if (mounted) {
      setState(() {
        _loadingDashboard = true;
        _dashboardError = null;
      });
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final brandId = prefs.getString(AuthFlow.currentBrandIdPreferenceKey);
      if (brandId == null || brandId.isEmpty) {
        if (!mounted) return;
        setState(() {
          _dashboardData = null;
          _loadingDashboard = false;
        });
        return;
      }
      final data = await _dashboardRepo.home(brandId);
      if (!mounted) return;
      setState(() {
        _dashboardData = data;
        _loadingDashboard = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _dashboardError = error;
        _loadingDashboard = false;
      });
    }
  }

  @override
  void dispose() {
    _canva.dispose();
    if (widget.dashboardRepository == null) _dashboardRepo.close();
    super.dispose();
  }

  // Navigator.push: membuka halaman baru (form buat gambar). MaterialPageRoute = animasi pindah halaman.
  Future<void> _openAiImage() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const CreateWithAiScreen()));
    if (mounted) _refreshHome();
  }

  Future<void> _openRemoveBackground() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const RemoveBackgroundScreen()),
    );
    if (mounted) _refreshHome();
  }

  Future<void> _openCanva() async {
    await openCanva(context, _canva);
    if (mounted) _refreshHome();
  }

  // Menampilkan toast singkat di atas layar untuk fitur yang belum tersedia.
  void _comingSoon() => showTopToast(
    context,
    message: 'Fitur ini segera hadir ya!',
    icon: Icons.hourglass_top_rounded,
    iconColor: AppColors.amber,
  );

  // Dipanggil saat item navigasi bawah ditekan. index 0 = Beranda (halaman ini).
  void _onNavSelected(int index) {
    if (index == 0) return;
    if (index == 1 && widget.onOpenSchedule != null) {
      widget.onOpenSchedule!();
      return;
    }
    // Jadwal, Buat (nanti buat jadwal), Insight, dan Profil belum tersedia.
    _comingSoon();
  }

  // build(): menyusun tampilan halaman dari widget. Dipanggil ulang kalau ada perubahan.
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    // Scaffold: kerangka halaman (body = isi, bottomNavigationBar = menu bawah).
    return Scaffold(
      // SafeArea: supaya isi tidak tertutup notch / status bar.
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (context, _) => LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding = switch (constraints.maxWidth) {
              >= 1200 => 40.0,
              >= 600 => 28.0,
              _ => 20.0,
            };
            final scheduledPosts = widget.controller.posts
                .where((post) => post.status == PostStatus.scheduled)
                .toList();
            // Yang gagal tayang ikut ditampilkan supaya tidak luput dari user.
            final todayPosts = widget.controller
                .postsOn(now)
                .where(
                  (post) =>
                      post.status == PostStatus.scheduled ||
                      post.status == PostStatus.failed,
                )
                .toList();
            final publishedInLastSevenDays = widget.controller
                .publishedPostsBetween(
                  now.subtract(const Duration(days: 7)),
                  now,
                );
            // Angka dari backend kalau ada; fallback ke demo controller.
            final scheduledValue =
                _dashboardData?.scheduledCount.toString() ??
                scheduledPosts.length.toString();
            final publishedValue =
                _dashboardData?.publishedThisWeek.toString() ??
                publishedInLastSevenDays.length.toString();
            final needReplyValue =
                _dashboardData?.needReplyCount.toString() ?? '—';
            final metricCards = [
              MetricCard(
                key: const ValueKey('home-scheduled-post-count'),
                value: scheduledValue,
                label: VibrLocalizations.text(context, 'Postingan terjadwal'),
                icon: Icons.calendar_today_outlined,
                onTap: widget.onOpenScheduleList,
              ),
              MetricCard(
                value: needReplyValue,
                label: VibrLocalizations.text(context, 'Perlu dibalas'),
                icon: Icons.mark_email_unread_outlined,
                tint: AppColors.teal,
                onTap: widget.onOpenInsightsComments,
              ),
              MetricCard(
                value: _dashboardData?.newComments?.toString() ?? '—',
                label: VibrLocalizations.text(context, 'Komentar baru'),
                caption: VibrLocalizations.text(context, '7 hari terakhir'),
                icon: Icons.chat_bubble_outline_rounded,
                onTap: widget.onOpenInsightsComments,
              ),
              MetricCard(
                key: const ValueKey('home-published-post-count'),
                value: publishedValue,
                label: VibrLocalizations.text(
                  context,
                  'Diposting 7 hari terakhir',
                ),
                icon: Icons.publish_rounded,
                caption: VibrLocalizations.text(context, 'Semua platform'),
                tint: AppColors.accent,
                onTap: widget.onOpenPublishedPosts,
              ),
            ];
            Widget metricRow(String key, MetricCard left, MetricCard right) =>
                IntrinsicHeight(
                  child: Row(
                    key: ValueKey(key),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [left, const SizedBox(width: 10), right],
                  ),
                );

            final headerName = _dashboardData?.brandName ?? _fallbackUserName;
            final headerGreetingOverride = _dashboardData?.greeting;

            return RefreshIndicator(
              color: AppColors.accent,
              onRefresh: _refreshHome,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  20,
                  horizontalPadding,
                  24,
                ),
                // Column: menyusun widget dari atas ke bawah.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Sapaan + tanggal + avatar (widget buatan sendiri, ada di bawah file ini).
                    // Nama dari controller didahulukan supaya langsung ikut
                    // berubah setelah profil diedit.
                    ListenableBuilder(
                      listenable: widget.controller,
                      builder: (context, _) {
                        final userName = widget.controller.user?.name.trim();
                        return _Header(
                          name: headerName,
                          now: now,
                          greetingOverride:
                              userName != null && userName.isNotEmpty
                              ? 'Hi, ${userName.split(RegExp(r'\s+')).first}'
                              : headerGreetingOverride,
                          initials: profileInitials(userName ?? ''),
                          onAvatarTap: widget.onOpenProfile,
                          onNotificationsTap: widget.onOpenNotifications,
                          unreadNotifications: widget.unreadNotifications,
                        );
                      },
                    ),
                    if (_loadingDashboard)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: LinearProgressIndicator(minHeight: 2),
                      ),
                    if (_dashboardError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Container(
                          key: const ValueKey('home-error-banner'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.red.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.red.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.wifi_off_rounded,
                                color: AppColors.red,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  VibrLocalizations.text(
                                    context,
                                    formatUserError(_dashboardError),
                                  ),
                                  style: const TextStyle(
                                    color: AppColors.red,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _loadingDashboard
                                    ? null
                                    : _refreshHome,
                                style: TextButton.styleFrom(
                                  minimumSize: Size.zero,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text(
                                  VibrLocalizations.text(context, 'Coba lagi'),
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 20),
                    Column(
                      children: [
                        metricRow(
                          'home-metric-row-1',
                          metricCards[0],
                          metricCards[1],
                        ),
                        const SizedBox(height: 10),
                        metricRow(
                          'home-metric-row-2',
                          metricCards[2],
                          metricCards[3],
                        ),
                      ],
                    ),
                    const SizedBox(height: 26),
                    // SectionHeading: judul bagian + tombol teks 'Lihat semua'.
                    SectionHeading(
                      title: VibrLocalizations.text(context, 'Jadwal Hari Ini'),
                      actionLabel: VibrLocalizations.text(
                        context,
                        'Lihat semua',
                      ),
                      onAction: widget.onOpenScheduleList,
                    ),
                    if (todayPosts.isEmpty)
                      Text(
                        VibrLocalizations.text(
                          context,
                          'Belum ada jadwal untuk hari ini.',
                        ),
                        style: Theme.of(context).textTheme.bodyMedium,
                      )
                    else
                      for (final post in todayPosts.take(3)) ...[
                        SchedulePostTile(
                          post: post,
                          showMenu: false,
                          onTap: () => widget.onPostTap != null
                              ? widget.onPostTap!(post)
                              : widget.onOpenScheduleList(),
                          onMenuAction: (_) => widget.onOpenScheduleList(),
                        ),
                        const SizedBox(height: 12),
                      ],
                    const SizedBox(height: 26),
                    // Bagian Alat: tiga tombol pintasan fitur.
                    SectionHeading(
                      title: VibrLocalizations.text(context, 'Alat'),
                    ),
                    // Row: tombol alat disusun ke samping. _ToolButton = ikon + label yang bisa ditekan.
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _ToolButton(
                          icon: const Icon(Icons.image_outlined, size: 24),
                          label: VibrLocalizations.text(context, 'Buat Gambar'),
                          onTap: _openAiImage,
                        ),
                        _ToolButton(
                          icon: Image.asset(
                            'assets/img/canva_logo.png',
                            width: 28,
                            height: 28,
                            filterQuality: FilterQuality.high,
                          ),
                          label: 'Canva',
                          // Canva: cek koneksi dulu (popup status / hubungkan). Kalau sudah terhubung, buka form Canva.
                          onTap: _openCanva,
                        ),
                        _ToolButton(
                          icon: const Icon(
                            Icons.layers_clear_outlined,
                            size: 24,
                          ),
                          label: VibrLocalizations.text(context, 'Hapus BG'),
                          onTap: _openRemoveBackground,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        ),
      ),
      // Menu navigasi bawah (NavigationBar). selectedIndex 0 = tab Beranda aktif.
      bottomNavigationBar: widget.showBottomNavigation
          ? AppBottomNavigation(
              selectedIndex: 0,
              onSelected: widget.onNavigationSelected ?? _onNavSelected,
            )
          : null,
    );
  }
}

// StatelessWidget: tampilan tetap, tidak menyimpan state sendiri.
// Isinya dikirim lewat parameter (name, now).
class _Header extends StatelessWidget {
  const _Header({
    required this.name,
    required this.now,
    required this.initials,
    required this.onAvatarTap,
    this.onNotificationsTap,
    this.unreadNotifications = 0,
    this.greetingOverride,
  });

  final String name;
  final DateTime now;
  final String initials;
  final VoidCallback onAvatarTap;
  final VoidCallback? onNotificationsTap;
  final int unreadNotifications;
  // Kalau diisi (mis. dari backend), pakai ini; kalau null, hitung dari jam.
  final String? greetingOverride;

  // getter: dihitung dari jam sekarang, jadi sapaan berubah otomatis (pagi / siang / sore / malam).
  String get _greeting {
    final hour = now.hour;
    if (hour < 11) return 'Selamat pagi';
    if (hour < 15) return 'Selamat siang';
    if (hour < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  @override
  Widget build(BuildContext context) {
    final greetingLine =
        greetingOverride != null && greetingOverride!.isNotEmpty
        ? greetingOverride!
        : '${VibrLocalizations.text(context, _greeting)}, $name';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greetingOverride != null && greetingOverride!.isNotEmpty
                    ? greetingLine
                    : '${VibrLocalizations.text(context, _greeting)},\n$name',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                DateFormat(
                  'EEEE, d MMMM yyyy',
                  Localizations.localeOf(context).toString(),
                ).format(now),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        if (onNotificationsTap != null) ...[
          Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                key: const ValueKey('home-notifications-button'),
                tooltip: VibrLocalizations.text(context, 'Notifikasi'),
                onPressed: onNotificationsTap,
                style: IconButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  side: BorderSide(color: Theme.of(context).dividerColor),
                  fixedSize: const Size(40, 40),
                ),
                icon: Icon(
                  unreadNotifications > 0
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_none_outlined,
                  size: 20,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              if (unreadNotifications > 0)
                Positioned(
                  top: -2,
                  right: -2,
                  child: IgnorePointer(
                    child: Container(
                      key: const ValueKey('home-notifications-badge'),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.red,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        unreadNotifications > 99
                            ? '99+'
                            : '$unreadNotifications',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 8),
        ],
        // Avatar akun yang login (foto / inisial), sama dengan halaman Profil.
        Semantics(
          button: true,
          label: VibrLocalizations.text(context, 'Profil'),
          child: InkWell(
            onTap: onAvatarTap,
            customBorder: const CircleBorder(),
            child: ProfileAvatar(initials: initials, radius: 20),
          ),
        ),
      ],
    );
  }
}

// Tombol alat: kotak ikon + label. Ikon dikirim sebagai Widget supaya bisa Icon atau Image.
class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Widget icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // InkWell: membuat area bisa ditekan, dengan efek riak.
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      // SizedBox: kotak lebar tetap 76 supaya ketiga alat sejajar.
      child: SizedBox(
        width: 76,
        child: Column(
          children: [
            // Container: kotak ikon dengan warna, border, dan sudut membulat (BoxDecoration).
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border.all(color: Theme.of(context).dividerColor),
                borderRadius: BorderRadius.circular(16),
              ),
              child: icon,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
