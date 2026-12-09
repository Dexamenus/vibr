import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:vibr/core/models/app_models.dart';
import 'package:vibr/core/state/app_controller.dart';
import 'package:vibr/core/theme/app_theme.dart';
import 'package:vibr/features/schedule/schedule_post_list_screen.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  testWidgets('shows scheduled posts and opens the selected post', (
    tester,
  ) async {
    final controller = AppController();
    SocialPost? selectedPost;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SchedulePostListScreen(
          controller: controller,
          onPostTap: (post) => selectedPost = post,
          onPostEdit: (_) {},
          onCreate: () {},
        ),
      ),
    );

    expect(find.text('Postingan Terjadwal'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('schedule-post-post-oct-27')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('schedule-post-post-oct-30')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('schedule-post-post-oct-28')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey('schedule-post-post-oct-27')));
    expect(selectedPost?.id, 'post-oct-27');

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('filters posts when opened from a calendar date', (tester) async {
    final controller = AppController();
    final selectedDate = controller.posts.firstWhere(
      (post) => post.status == PostStatus.scheduled,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SchedulePostListScreen(
          controller: controller,
          initialDate: selectedDate.scheduledAt,
          onPostTap: (_) {},
          onPostEdit: (_) {},
          onCreate: () {},
        ),
      ),
    );

    expect(
      find.byKey(ValueKey('schedule-post-${selectedDate.id}')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('schedule-post-post-oct-30')),
      findsNothing,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
