import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vibr/core/models/app_models.dart';
import 'package:vibr/core/network/api_client.dart';
import 'package:vibr/core/network/api_exception.dart';
import 'package:vibr/core/state/app_controller.dart';
import 'package:vibr/features/insights/insights_models.dart';
import 'package:vibr/features/insights/insights_repository.dart';
import 'package:vibr/features/posts/post_detail_screen.dart';
import 'package:vibr/features/schedule/post_schedule.dart';

class _FakeRepository implements InsightsRepository {
  Map<String, dynamic>? before = {'impressions': 900, 'reach': 700, 'likes': 5};
  Map<String, dynamic>? after = {
    'impressions': 1250,
    'reach': 980,
    'likes': 41,
    'comments': 1,
    'shares': 3,
    'saves': 7,
  };
  List<InsightsIssue> issues = const [];
  ApiException? failure;
  ApiException? replyFailure;
  Completer<void>? syncGate;
  bool synced = false;
  final requests = <String>[];

  @override
  Future<PostStatistics?> postStatistics(String publishedPostId) async {
    if (failure case final error?) throw error;
    requests.add('stats $publishedPostId');
    final json = synced ? after : before;
    return json == null ? null : PostStatistics.fromJson(json);
  }

  @override
  Future<List<InsightsComment>> comments({String? publishedPostId}) async {
    requests.add('comments $publishedPostId');
    return [
      InsightsComment.fromJson({
        'id': 'c1',
        'authorName': '@naya',
        'message': 'Harganya berapa?',
        'commentedAt': DateTime.now().toUtc().toIso8601String(),
        'platform': 'instagram',
        'postTitle': 'Promo',
        'label': {'label': 'question'},
        'replies': <Object>[],
      }),
    ];
  }

  @override
  Future<List<InsightsIssue>> sync() async {
    await syncGate?.future;
    synced = true;
    return issues;
  }

  @override
  Future<void> reply(String commentId, String text) async {
    if (replyFailure case final error?) throw error;
    requests.add('reply $commentId $text');
  }

  @override
  Future<void> setResolved(String commentId, bool resolved) async =>
      requests.add('resolve $commentId $resolved');

  @override
  void close() {}

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeApi implements ApiClient {
  _FakeApi(this.response);

  final Object? response;

  @override
  Object? noSuchMethod(Invocation invocation) => Future<dynamic>.value(response);
}

SocialPost _post({
  String platform = 'Instagram',
  String? publishedPostId = 'pub-1',
  PostStatus status = PostStatus.published,
}) => SocialPost(
  id: 'sched-1',
  caption: 'Promo akhir tahun',
  platform: platform,
  scheduledAt: DateTime(2026, 12, 30, 9),
  status: status,
  isFromBackend: true,
  publishedPostId: publishedPostId,
);

void main() {
  late _FakeRepository repository;
  setUp(() => repository = _FakeRepository());

  Future<void> open(
    WidgetTester tester,
    SocialPost post, {
    bool settle = true,
  }) async {
    tester.view.physicalSize = const Size(393, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = AppController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: PostDetailScreen(
          post: post,
          controller: controller,
          insightsRepository: repository,
        ),
      ),
    );
    settle ? await tester.pumpAndSettle() : await tester.pump();
  }

  Finder stat(String label, String value) => find.descendant(
    of: find.byKey(ValueKey('post-stat-$label')),
    matching: find.text(value),
  );

  testWidgets('data tersimpan tampil dulu, lalu diperbarui dari platform', (
    tester,
  ) async {
    repository.syncGate = Completer();
    await open(tester, _post(), settle: false);
    await tester.pump();
    expect(stat('Tayangan', '900'), findsOneWidget);

    repository.syncGate!.complete();
    await tester.pumpAndSettle();
    expect(stat('Tayangan', '1.250'), findsOneWidget);
    expect(stat('Jangkauan', '980'), findsOneWidget);
    expect(stat('Suka', '41'), findsOneWidget);
    expect(stat('Disimpan', '7'), findsOneWidget);
    expect(find.text('Harganya berapa?'), findsOneWidget);
    expect(repository.requests, contains('comments pub-1'));
    // Angka contoh tidak pernah tampil di postingan asli.
    expect(find.text('312'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hanya angka yang disediakan platform yang tampil', (
    tester,
  ) async {
    repository.after = {'likes': 2};
    await open(tester, _post(platform: 'Threads'));
    expect(stat('Tayangan', '–'), findsOneWidget);
    expect(stat('Suka', '2'), findsOneWidget);
    expect(find.byKey(const ValueKey('post-stat-Jangkauan')), findsNothing);
    expect(find.byKey(const ValueKey('post-stat-Disimpan')), findsNothing);
  });

  testWidgets('izin kurang dijelaskan, hanya untuk platform postingan ini', (
    tester,
  ) async {
    repository
      ..before = null
      ..after = null
      ..issues = const [
        InsightsIssue(
          platform: 'Instagram',
          accountName: 'toko',
          issue: 'permission',
        ),
        InsightsIssue(
          platform: 'Threads',
          accountName: 'lain',
          issue: 'expired',
        ),
      ];
    await open(tester, _post());
    expect(find.textContaining('toko (Instagram)'), findsOneWidget);
    expect(find.textContaining('lain (Threads)'), findsNothing);
    expect(find.text('Statistik belum tersedia'), findsOneWidget);
  });

  testWidgets('komentar bisa dibalas; gagal kirim tidak dianggap terkirim', (
    tester,
  ) async {
    Future<void> sendReply() async {
      await tester.tap(find.text('Balas'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Rp50.000 kak');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kirim balasan'));
      await tester.pumpAndSettle();
    }

    repository.replyFailure = const ApiException(message: 'Balasan ditolak.');
    await open(tester, _post());
    await sendReply();
    expect(find.text('Balasan ditolak.'), findsOneWidget);
    expect(find.textContaining('Rp50.000 kak'), findsNothing);

    repository.replyFailure = null;
    await sendReply();
    expect(repository.requests, contains('reply c1 Rp50.000 kak'));
    expect(find.textContaining('Rp50.000 kak'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('gagal memuat menampilkan pesan dan bisa dicoba lagi', (
    tester,
  ) async {
    repository.failure = const ApiException(message: 'Server sibuk.');
    await open(tester, _post());
    expect(find.text('Server sibuk.'), findsOneWidget);

    repository.failure = null;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(stat('Suka', '41'), findsOneWidget);
  });

  testWidgets('baru diterbitkan atau belum tayang tidak meminta data', (
    tester,
  ) async {
    await open(tester, _post(publishedPostId: null));
    expect(find.text('Statistik belum tersedia'), findsOneWidget);
    expect(repository.requests, isEmpty);

    await tester.pumpWidget(const SizedBox());
    await open(tester, _post(status: PostStatus.scheduled));
    expect(find.text('Performa'), findsNothing);
    expect(repository.requests, isEmpty);
  });

  test('statistik memakai snapshot terbaru dari server', () async {
    Future<PostStatistics?> read(List<Object> snapshots) => InsightsRepository(
      apiClient: _FakeApi(<String, dynamic>{'snapshots': snapshots}),
    ).postStatistics('pub-1');

    final latest = await read([
      <String, dynamic>{'snapshotDate': '2026-12-29', 'likes': 1},
      <String, dynamic>{'snapshotDate': '2026-12-30', 'likes': 9},
    ]);
    expect(latest?.likes, 9);
    expect(await read([]), isNull);
  });

  test('jumlah komentar daftar berasal dari statistik terakhir', () {
    PostScheduleBrief brief(Object? snapshot) => PostScheduleBrief.fromJson({
      'id': 'pub-1',
      'schedule': <String, dynamic>{'id': 'sched-1', 'title': 'Promo'},
      'latestSnapshot': snapshot,
    });
    expect(brief({'comments': 4}).commentCount, 4);
    expect(brief(null).commentCount, isNull);
  });
}
