import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:vibr/core/models/app_models.dart';
import 'package:vibr/core/state/app_controller.dart';
import 'package:vibr/core/theme/app_theme.dart';
import 'package:vibr/features/schedule/schedule_post_list_screen.dart';
import 'package:vibr/features/schedule/schedule_empty_state.dart';
import 'package:vibr/features/schedule/schedule_screen.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
  });

  testWidgets('schedule empty state follows the light theme', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: ScheduleEmptyState(onCreate: () {})),
      ),
    );

    final theme = AppTheme.light;
    final card = tester.widget<Container>(
      find.byKey(const ValueKey('schedule-empty-state')),
    );
    expect((card.decoration as BoxDecoration).color, theme.colorScheme.surface);
    expect(
      tester
          .widget<Text>(find.text('There is room for your next idea'))
          .style
          ?.color,
      theme.textTheme.bodyLarge?.color,
    );
    expect(
      tester
          .widget<Text>(find.text('Nothing is scheduled for today yet.'))
          .style
          ?.color,
      theme.textTheme.bodyMedium?.color,
    );
    expect(tester.takeException(), isNull);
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

  testWidgets('published calendar posts can be edited', (tester) async {
    final controller = AppController();
    final publishedPost = controller.posts.firstWhere(
      (post) => post.status == PostStatus.published,
    );
    SocialPost? editedPost;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ScheduleScreen(
          controller: controller,
          initialSelectedDate: publishedPost.scheduledAt,
          onCreate: () {},
          onPostTap: (_) {},
          onPostEdit: (post) => editedPost = post,
          onNavigationSelected: (_) {},
          showBottomNavigation: false,
        ),
      ),
    );

    await tester.tap(find.byKey(ValueKey('post-options-${publishedPost.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Edit'));

    expect(editedPost?.id, publishedPost.id);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
