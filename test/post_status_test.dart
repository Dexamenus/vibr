import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibr/core/models/app_models.dart';
import 'package:vibr/core/models/dashboard_home.dart';
import 'package:vibr/core/state/app_controller.dart';
import 'package:vibr/features/home/home_screen.dart';
import 'package:vibr/features/posts/published_post_repository.dart';
import 'package:vibr/features/schedule/post_schedule.dart';
import 'package:vibr/features/schedule/schedule_repository.dart';

PostScheduleBrief _brief(String id, String status, DateTime at) =>
    PostScheduleBrief.fromJson({
      'id': id,
      'title': id,
      'status': status,
      'platform': 'threads',
      'scheduledAt': at.toUtc().toIso8601String(),
    });

class _Schedules extends ScheduleRepository {
  @override
  Future<List<PostScheduleBrief>> list({
    required String brandId,
    String? status,
    DateTime? from,
    DateTime? to,
    int page = 1,
    int limit = 50,
  }) async {
    final now = DateTime.now();
    return [
      _brief('gagal-hari-ini', 'failed', now),
      _brief('besok', 'scheduled', now.add(const Duration(days: 1))),
    ];
  }
}

class _Published extends PublishedPostRepository {
  @override
  Future<List<PostScheduleBrief>> list({
    required String brandId,
    String? platform,
    int page = 1,
    int limit = 50,
  }) async => [];
}

void main() {
  testWidgets('postingan gagal tidak diberi label terjadwal', (tester) async {
    SharedPreferences.setMockInitialValues({'vibr.current_brand_id': 'b1'});
    final controller = AppController();
    await controller.syncFromBackend(
      scheduleRepo: _Schedules(),
      publishedRepo: _Published(),
    );
    expect(controller.posts.first.status, PostStatus.failed);

    SharedPreferences.setMockInitialValues({});
    SocialPost? tapped;
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          controller: controller,
          onOpenScheduleList: () {},
          onOpenPublishedPosts: () {},
          onOpenInsightsOverview: () {},
          onOpenInsightsComments: () {},
          onOpenProfile: () {},
          onPostTap: (post) => tapped = post,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('Scheduled'), findsNothing);
    expect(find.text('24'), findsNothing);

    await tester.ensureVisible(find.text('gagal-hari-ini'));
    await tester.tap(find.text('gagal-hari-ini'));
    expect(tapped?.id, 'gagal-hari-ini');
  });

  test('jumlah komentar baru dari server', () {
    DashboardHome parse(Map<String, dynamic> stats) =>
        DashboardHome.fromJson({'stats': stats});
    expect(parse({'newComments': 3}).newComments, 3);
    expect(parse({}).newComments, isNull);
  });
}
