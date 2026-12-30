import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vibr/core/network/api_exception.dart';
import 'package:vibr/core/theme/app_theme.dart';
import 'package:vibr/features/insights/insights_models.dart';
import 'package:vibr/features/insights/insights_repository.dart';
import 'package:vibr/features/insights/insights_screen.dart';

class _FakeRepository implements InsightsRepository {
  Map<String, dynamic> performanceJson = _performance();
  List<InsightsComment> items = [
    _comment('1', '@naya', 'Harganya berapa?', 'question'),
    _comment('2', 'Arif Studio', 'Keren!', null, platform: 'threads'),
  ];
  ApiException? failure;
  ApiException? replyFailure;
  final requests = <String>[];
  int syncs = 0;

  @override
  Future<InsightsPerformance> performance({
    required int days,
    String? platform,
    String? postType,
  }) async {
    requests.add('$days/$platform/$postType');
    if (failure case final error?) throw error;
    return InsightsPerformance.fromJson(performanceJson);
  }

  @override
  Future<List<InsightsIssue>> sync() async {
    syncs++;
    return const [];
  }

  @override
  Future<PostStatistics?> postStatistics(String publishedPostId) async => null;

  @override
  Future<List<InsightsComment>> comments({String? publishedPostId}) async =>
      items;

  @override
  Future<void> setResolved(String commentId, bool resolved) async =>
      requests.add('resolve $commentId $resolved');

  @override
  Future<void> reply(String commentId, String text) async {
    if (replyFailure case final error?) throw error;
    requests.add('reply $commentId $text');
  }

  @override
  void close() {}
}

Map<String, dynamic> _performance({
  int postCount = 2,
  int trackedCount = 2,
  num? rate = 5,
  List<Map<String, dynamic>> issues = const [],
}) => {
  'postCount': postCount,
  'trackedCount': trackedCount,
  'totals': {
    'views': 17052,
    'interactions': 853,
    'engagementRate': rate,
    'avgReachPerPost': null,
  },
  'series': [
    {
      'date': '2026-12-28',
      'views': 9000,
      'interactions': 400,
      'engagementRate': 4.4,
    },
    {
      'date': '2026-12-29',
      'views': 17052,
      'interactions': 853,
      'engagementRate': 5,
    },
  ],
  'topPosts': [
    {
      'title': 'Promo akhir tahun',
      'platform': 'instagram',
      'interactions': 700,
      'engagementRate': 6.1,
    },
  ],
  'sync': {'syncedAt': null, 'issues': issues},
};

InsightsComment _comment(
  String id,
  String author,
  String message,
  String? label, {
  String platform = 'instagram',
}) => InsightsComment.fromJson({
  'id': id,
  'authorName': author,
  'message': message,
  'commentedAt': DateTime.now()
      .subtract(const Duration(hours: 2))
      .toUtc()
      .toIso8601String(),
  'resolved': false,
  'platform': platform,
  'postTitle': 'Promo akhir tahun',
  'label': label == null ? null : {'label': label, 'confidence': 0.9},
  'replies': <Object>[],
});

void main() {
  late _FakeRepository repository;
  setUp(() => repository = _FakeRepository());

  Future<void> open(WidgetTester tester, {ThemeData? theme}) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(InsightsScreen(repository: repository), theme: theme),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('angka dan postingan teratas berasal dari server', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('17.052'), findsWidgets);
    expect(find.text('853'), findsWidgets);
    expect(find.text('5.0%'), findsWidgets);
    // Jangkauan tidak diberikan platform: tanda "–", bukan nol.
    expect(find.text('–'), findsOneWidget);
    expect(repository.syncs, 1);
    await tester.scrollUntilVisible(
      find.text('Promo akhir tahun'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('tema terang dipakai di halaman dan sheet filter', (
    tester,
  ) async {
    await open(tester, theme: AppTheme.light);
    expect(
      Theme.of(tester.element(find.text('Kinerja konten'))).brightness,
      Brightness.light,
    );
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Filter analitik'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filter periode, platform, dan tipe konten dikirim ke server', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Reels'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('30 hari'));
    await tester.tap(find.text('Threads'));
    await tester.tap(find.text('Terapkan filter'));
    await tester.pumpAndSettle();
    expect(repository.requests.first, '7/null/null');
    expect(repository.requests.last, '30/Threads/reel');
  });

  testWidgets('tanpa postingan dan tanpa izin dijelaskan, bukan angka palsu', (
    tester,
  ) async {
    repository.performanceJson = _performance(
      postCount: 0,
      trackedCount: 0,
      issues: [
        {'platform': 'facebook', 'accountName': 'Toko', 'issue': 'permission'},
      ],
    );
    await open(tester);
    expect(find.text('Belum ada postingan'), findsOneWidget);
    expect(find.textContaining('Toko (Facebook): Izin'), findsOneWidget);
    expect(find.text('17.052'), findsNothing);
  });

  testWidgets('gagal memuat menampilkan pesan dan bisa dicoba lagi', (
    tester,
  ) async {
    repository.failure = const ApiException(message: 'Server sibuk');
    await open(tester);
    expect(find.text('Server sibuk'), findsOneWidget);
    repository.failure = null;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('17.052'), findsWidgets);
  });

  testWidgets('komentar asli tampil, bisa ditandai selesai dan dibalas', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Komentar').first);
    await tester.pumpAndSettle();
    expect(find.text('Semua 2'), findsOneWidget);
    expect(find.text('@naya'), findsOneWidget);
    expect(find.text('Belum dianalisis'), findsOneWidget);
    expect(find.text('2 jam'), findsNWidgets(2));

    await tester.tap(find.text('Tandai selesai').first);
    await tester.pumpAndSettle();
    expect(repository.requests, contains('resolve 1 true'));

    await tester.tap(find.text('Balas').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Rp10.000');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();
    expect(repository.requests, contains('reply 1 Rp10.000'));
    expect(find.textContaining('Rp10.000'), findsOneWidget);
  });

  testWidgets('balasan yang gagal tidak ditampilkan sebagai terkirim', (
    tester,
  ) async {
    repository.replyFailure = const ApiException(message: 'Belum ada izin');
    await open(tester);
    await tester.tap(find.text('Komentar').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Balas').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Halo kak');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Belum ada izin'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.textContaining('Halo kak'), findsNothing);
  });

  testWidgets('komentar netral dan stiker tampil dan bisa disaring', (
    tester,
  ) async {
    repository.items = [
      _comment('1', '@naya', 'Harganya berapa?', 'question'),
      _comment('2', '@ani', InsightsComment.mediaMessage, 'neutral'),
    ];
    await open(tester);
    await tester.tap(find.text('Komentar').first);
    await tester.pumpAndSettle();
    expect(find.text('Netral'), findsOneWidget);
    await tester.tap(find.text('Netral 1'));
    await tester.pumpAndSettle();
    expect(find.text('[Stiker atau gambar]'), findsOneWidget);
    expect(find.text('@naya'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tidak ada komentar', (tester) async {
    repository.items = [];
    await open(tester);
    await tester.tap(find.text('Komentar').first);
    await tester.pumpAndSettle();
    expect(find.text('Semua 0'), findsOneWidget);
    expect(find.text('Belum ada komentar'), findsOneWidget);
  });

  testWidgets('tab yang belum dibuka tidak memuat data', (tester) async {
    await tester.pumpWidget(
      _app(InsightsScreen(active: false, repository: repository)),
    );
    await tester.pumpAndSettle();
    expect(repository.requests, isEmpty);
    await tester.pumpWidget(_app(InsightsScreen(repository: repository)));
    await tester.pumpAndSettle();
    expect(find.text('17.052'), findsWidgets);
  });
}

Widget _app(Widget home, {ThemeData? theme}) => MaterialApp(
  locale: const Locale('id', 'ID'),
  supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  theme: theme ?? AppTheme.dark,
  home: home,
);
