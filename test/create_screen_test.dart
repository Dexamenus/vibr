import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vibr/core/models/app_models.dart';
import 'package:vibr/core/state/app_controller.dart';
import 'package:vibr/core/theme/app_theme.dart';
import 'package:vibr/core/utils/timezone_helper.dart';
import 'package:vibr/features/create/create_screen.dart';

Widget _wrapCreateScreen({
  required AppController controller,
  SocialPost? initialPost,
  ValueChanged<DateTime>? onPostScheduled,
  ValueChanged<SocialPost>? onPostPublished,
  ValueChanged<DateTime>? onPostUpdated,
}) {
  return MaterialApp(
    theme: AppTheme.light,
    locale: const Locale('id', 'ID'),
    supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: CreateScreen(
      controller: controller,
      initialPost: initialPost,
      showBottomNavigation: false,
      onNavigationSelected: (_) {},
      onPostScheduled: onPostScheduled ?? (_) {},
      onPostPublished: onPostPublished ?? (_) {},
      onPostUpdated: onPostUpdated ?? (_) {},
    ),
  );
}

void main() {
  testWidgets(
    'Create post hides date-time selector upfront and opens it only after choosing Jadwalkan',
    (WidgetTester tester) async {
      final controller = AppController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrapCreateScreen(controller: controller));
      await tester.pumpAndSettle();

      // Date-time selector is NOT shown upfront on Create Post.
      expect(find.byKey(const ValueKey('open-date-time-picker')), findsNothing);
      expect(find.byKey(const ValueKey('create-post-now')), findsOneWidget);
      expect(find.byKey(const ValueKey('create-schedule')), findsOneWidget);

      // Tapping Jadwalkan opens the schedule date-time picker dialog.
      await tester.ensureVisible(find.byKey(const ValueKey('create-schedule')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('create-schedule')));
      await tester.pumpAndSettle();

      expect(find.text('Pilih jadwal publikasi'), findsOneWidget);
      expect(find.byKey(const ValueKey('picker-timezone-label')), findsOneWidget);
      expect(find.byKey(const ValueKey('confirm-date-time')), findsOneWidget);
    },
  );

  test('formatTimeZoneParts formats abbreviations, half-hour, negative, and long OS names', () {
    expect(
      formatTimeZoneParts(timeZoneName: 'WIB', offset: const Duration(hours: 7)),
      'WIB (UTC+7)',
    );
    expect(
      formatTimeZoneParts(timeZoneName: 'JST', offset: const Duration(hours: 9)),
      'JST (UTC+9)',
    );
    expect(
      formatTimeZoneParts(
        timeZoneName: 'IST',
        offset: const Duration(hours: 5, minutes: 30),
      ),
      'IST (UTC+5:30)',
    );
    expect(
      formatTimeZoneParts(
        timeZoneName: 'EST',
        offset: const Duration(hours: -5),
      ),
      'EST (UTC-5)',
    );
    expect(
      formatTimeZoneParts(
        timeZoneName: 'SE Asia Standard Time',
        offset: const Duration(hours: 7),
      ),
      'UTC+7',
    );
    expect(
      formatTimeZoneParts(timeZoneName: 'UTC', offset: Duration.zero),
      'UTC',
    );
  });

  testWidgets(
    'Caption box expands inline on tap and opens fullscreen editor sheet',
    (WidgetTester tester) async {
      final controller = AppController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(_wrapCreateScreen(controller: controller));
      await tester.pumpAndSettle();

      final beforeField = tester.widget<TextField>(
        find.byKey(const ValueKey('caption-field')),
      );
      expect(beforeField.minLines, 4);
      expect(find.byKey(const ValueKey('collapse-caption-button')), findsNothing);

      // Tapping caption field expands it inline.
      await tester.tap(find.byKey(const ValueKey('caption-field')));
      await tester.pumpAndSettle();

      final expandedField = tester.widget<TextField>(
        find.byKey(const ValueKey('caption-field')),
      );
      expect(expandedField.minLines, 10);
      expect(
        find.byKey(const ValueKey('collapse-caption-button')),
        findsOneWidget,
      );

      // Tapping expand icon opens fullscreen editor modal and syncs text.
      await tester.tap(find.byKey(const ValueKey('expand-caption-button')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('expanded-caption-field')),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('expanded-caption-field')),
        'Caption panjang yang jauh lebih nyaman diedit.',
      );
      await tester.tap(find.byKey(const ValueKey('close-expanded-caption')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('expanded-caption-field')),
        findsNothing,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('caption-field')))
            .controller!
            .text,
        'Caption panjang yang jauh lebih nyaman diedit.',
      );
    },
  );

  testWidgets(
    'Edit post provides Post Now action for scheduled post and publishes immediately',
    (WidgetTester tester) async {
      final controller = AppController();
      addTearDown(controller.dispose);

      final scheduledPost = controller.posts.firstWhere(
        (post) => post.status == PostStatus.scheduled,
      );
      SocialPost? publishedPost;

      await tester.pumpWidget(
        _wrapCreateScreen(
          controller: controller,
          initialPost: scheduledPost,
          onPostPublished: (post) => publishedPost = post,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('open-date-time-picker')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('edit-post-now')), findsOneWidget);
      expect(find.byKey(const ValueKey('save-edit-post')), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('caption-field')),
        'Caption hasil edit langsung tayang!',
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('edit-post-now')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('edit-post-now')));
      await tester.pumpAndSettle();

      expect(publishedPost, isNotNull);
      expect(publishedPost!.status, PostStatus.published);
      expect(publishedPost!.caption, 'Caption hasil edit langsung tayang!');
    },
  );

  testWidgets(
    'Edit post hides Post Now button when post is already published',
    (WidgetTester tester) async {
      final controller = AppController();
      addTearDown(controller.dispose);

      final publishedPost = controller.posts.firstWhere(
        (post) => post.status == PostStatus.published,
      );

      await tester.pumpWidget(
        _wrapCreateScreen(controller: controller, initialPost: publishedPost),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('edit-post-now')), findsNothing);
      expect(find.byKey(const ValueKey('save-edit-post')), findsOneWidget);
    },
  );
}
