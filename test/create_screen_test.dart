import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibr/core/models/app_models.dart';
import 'package:vibr/core/state/app_controller.dart';
import 'package:vibr/core/theme/app_theme.dart';
import 'package:vibr/core/utils/timezone_helper.dart';
import 'package:vibr/features/create/create_screen.dart';
import 'package:vibr/features/create/schedule_post_rules.dart';
import 'package:vibr/features/social/social_account_repository.dart';

class _FakeSocialAccountRepository extends SocialAccountRepository {
  _FakeSocialAccountRepository(this.accounts);

  final List<SocialAccount> accounts;

  @override
  Future<List<SocialAccount>> listForBrand(String brandId) async => accounts;
}

Widget _wrapCreateScreen({
  required AppController controller,
  SocialPost? initialPost,
  List<String>? initialConnectedPlatforms,
  SocialAccountRepository? socialAccountRepository,
  DateTime Function()? nowProvider,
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
      initialConnectedPlatforms: initialConnectedPlatforms,
      socialAccountRepository: socialAccountRepository,
      nowProvider: nowProvider,
      showBottomNavigation: false,
      onNavigationSelected: (_) {},
      onPostScheduled: onPostScheduled ?? (_) {},
      onPostPublished: onPostPublished ?? (_) {},
      onPostUpdated: onPostUpdated ?? (_) {},
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SchedulePostRules', () {
    test('enforces media requirements per platform and content type', () {
      // Instagram: Post, Reel, Story all require media.
      for (final format in SchedulePostRules.canonicalFormats) {
        final violations = SchedulePostRules.validateSubmission(
          platforms: const ['Instagram'],
          format: format,
          mediaCount: 0,
          caption: 'Halo Instagram',
        );
        expect(violations, isNotEmpty, reason: 'Instagram $format needs media');

        final valid = SchedulePostRules.validateSubmission(
          platforms: const ['Instagram'],
          format: format,
          mediaCount: 1,
          caption: 'Halo Instagram',
        );
        expect(valid, isEmpty, reason: 'Instagram $format valid with media');
      }

      // Facebook: Post and Story allow text-only; Reel requires media.
      expect(
        SchedulePostRules.validateSubmission(
          platforms: const ['Facebook'],
          format: SchedulePostRules.formatPost,
          mediaCount: 0,
          caption: 'Text only FB Post',
        ),
        isEmpty,
      );
      expect(
        SchedulePostRules.validateSubmission(
          platforms: const ['Facebook'],
          format: SchedulePostRules.formatStory,
          mediaCount: 0,
          caption: 'Text only FB Story',
        ),
        isEmpty,
      );
      expect(
        SchedulePostRules.validateSubmission(
          platforms: const ['Facebook'],
          format: SchedulePostRules.formatReel,
          mediaCount: 0,
          caption: 'No media FB Reel',
        ),
        isNotEmpty,
      );

      // Threads: only Post/Utas allowed (text/image/video); Reel & Story disallowed.
      expect(
        SchedulePostRules.validateSubmission(
          platforms: const ['Threads'],
          format: SchedulePostRules.formatPost,
          mediaCount: 0,
          caption: 'Utas teks saja',
        ),
        isEmpty,
      );
      expect(
        SchedulePostRules.validateSubmission(
          platforms: const ['Threads'],
          format: SchedulePostRules.formatReel,
          mediaCount: 1,
          caption: 'Threads Reel invalid',
        ),
        isNotEmpty,
      );
      expect(
        SchedulePostRules.validateSubmission(
          platforms: const ['Threads'],
          format: SchedulePostRules.formatStory,
          mediaCount: 1,
          caption: 'Threads Story invalid',
        ),
        isNotEmpty,
      );
    });

    test('enforces max 5 media items and normalizes legacy formats', () {
      expect(
        SchedulePostRules.validateSubmission(
          platforms: const ['Instagram'],
          format: SchedulePostRules.formatPost,
          mediaCount: 5,
          caption: '5 foto',
        ),
        isEmpty,
      );
      expect(
        SchedulePostRules.validateSubmission(
          platforms: const ['Instagram'],
          format: SchedulePostRules.formatPost,
          mediaCount: 6,
          caption: '6 foto',
        ),
        isNotEmpty,
      );

      expect(
        SchedulePostRules.normalizeFormat('Gambar 1:1'),
        SchedulePostRules.formatPost,
      );
      expect(
        SchedulePostRules.normalizeFormat('Square image'),
        SchedulePostRules.formatPost,
      );
      expect(
        SchedulePostRules.normalizeFormat('Reel'),
        SchedulePostRules.formatReel,
      );
      expect(
        SchedulePostRules.normalizeFormat('Story'),
        SchedulePostRules.formatStory,
      );
    });
  });

  testWidgets(
    'Create post hides date-time selector upfront and opens it only after choosing Jadwalkan',
    (WidgetTester tester) async {
      final controller = AppController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapCreateScreen(
          controller: controller,
          initialConnectedPlatforms: const ['Facebook'],
        ),
      );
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

  testWidgets(
    'Shows only connected platforms from backend and hides unconnected ones',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'vibr.current_brand_id': 'brand-1',
      });
      final controller = AppController();
      addTearDown(controller.dispose);
      final fakeRepo = _FakeSocialAccountRepository([
        SocialAccount.fromJson({
          'id': 'ig-1',
          'platform': 'instagram',
          'accountName': '@Gezsyx',
          'status': 'connected',
        }),
        SocialAccount.fromJson({
          'id': 'th-1',
          'platform': 'threads',
          'accountName': '@gezsyx',
          'status': 'connected',
        }),
        SocialAccount.fromJson({
          'id': 'fb-1',
          'platform': 'facebook',
          'accountName': 'Disconnected Page',
          'status': 'disconnected',
        }),
      ]);

      await tester.pumpWidget(
        _wrapCreateScreen(
          controller: controller,
          socialAccountRepository: fakeRepo,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('platform-pill-Instagram')), findsOneWidget);
      expect(find.byKey(const ValueKey('platform-pill-Threads')), findsOneWidget);
      expect(find.byKey(const ValueKey('platform-pill-Facebook')), findsNothing);
    },
  );

  testWidgets(
    'Shows notice when no social platforms are connected',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'vibr.current_brand_id': 'brand-1',
      });
      final controller = AppController();
      addTearDown(controller.dispose);
      final fakeRepo = _FakeSocialAccountRepository(const []);

      await tester.pumpWidget(
        _wrapCreateScreen(
          controller: controller,
          socialAccountRepository: fakeRepo,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('no-connected-platforms-notice')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('platform-pill-Instagram')), findsNothing);
      expect(find.byKey(const ValueKey('platform-pill-Facebook')), findsNothing);
      expect(find.byKey(const ValueKey('platform-pill-Threads')), findsNothing);
    },
  );

  testWidgets(
    'Threads blocks Reel and Story selection with an alert dialog',
    (WidgetTester tester) async {
      final controller = AppController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapCreateScreen(
          controller: controller,
          initialConnectedPlatforms: const ['Threads'],
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('format-pill-Video pendek')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('format-pill-Video pendek')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('schedule-rule-alert')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('schedule-rule-alert-ok')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('format-pill-Cerita')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('schedule-rule-alert')), findsOneWidget);
    },
  );

  testWidgets(
    'Instagram without media shows rule alert and blocks posting/scheduling',
    (WidgetTester tester) async {
      final controller = AppController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapCreateScreen(
          controller: controller,
          initialConnectedPlatforms: const ['Instagram'],
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const ValueKey('create-schedule')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('create-schedule')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('schedule-rule-alert')), findsOneWidget);
      expect(find.text('Pilih jadwal publikasi'), findsNothing);
    },
  );

  testWidgets(
    'Date-time picker supports manual input, +/- 1 step, and blocks times before now',
    (WidgetTester tester) async {
      final controller = AppController();
      addTearDown(controller.dispose);
      final fixedNow = DateTime(2026, 12, 30, 14, 30);
      final editPost = SocialPost(
        id: 'edit-time-1',
        caption: 'Tes waktu manual',
        platform: 'Facebook',
        platforms: const ['Facebook'],
        scheduledAt: DateTime(2026, 12, 30, 14, 31),
        status: PostStatus.scheduled,
        format: 'Postingan',
      );

      await tester.pumpWidget(
        _wrapCreateScreen(
          controller: controller,
          initialPost: editPost,
          initialConnectedPlatforms: const ['Facebook'],
          nowProvider: () => fixedNow,
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('open-date-time-picker')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open-date-time-picker')));
      await tester.pumpAndSettle();

      // At minimum allowed time (14:31), decrementing minute or hour is blocked.
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey('minute-decrement')))
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<IconButton>(find.byKey(const ValueKey('hour-decrement')))
            .onPressed,
        isNull,
      );

      // Increment minute steps by 1 (31 -> 32).
      await tester.tap(find.byKey(const ValueKey('minute-increment')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('minute-input-field')))
            .controller!
            .text,
        '32',
      );

      // Decrement minute steps by 1 (32 -> 31).
      await tester.tap(find.byKey(const ValueKey('minute-decrement')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('minute-input-field')))
            .controller!
            .text,
        '31',
      );

      // Manual input of a past time shows error and blocks confirm.
      await tester.enterText(
        find.byKey(const ValueKey('hour-input-field')),
        '13',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('date-time-error')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('confirm-date-time')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('confirm-date-time')), findsOneWidget);

      // Manual input of a valid future time (16:45) succeeds.
      await tester.enterText(
        find.byKey(const ValueKey('hour-input-field')),
        '16',
      );
      await tester.enterText(
        find.byKey(const ValueKey('minute-input-field')),
        '45',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('date-time-error')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('confirm-date-time')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('confirm-date-time')), findsNothing);
      expect(find.textContaining('16.45'), findsOneWidget);
    },
  );

  testWidgets(
    'Edit schedule post uses consistent content types without Square image and supports up to 5 media',
    (WidgetTester tester) async {
      final controller = AppController();
      addTearDown(controller.dispose);

      // 1x1 transparent PNG bytes.
      final pngBytes = Uint8List.fromList([
        137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0,
        1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 10, 73, 68,
        65, 84, 120, 156, 99, 0, 1, 0, 0, 5, 0, 1, 13, 10, 45, 180, 0, 0, 0,
        0, 73, 69, 78, 68, 174, 66, 96, 130,
      ]);

      final legacyPost = SocialPost(
        id: 'legacy-edit-1',
        caption: 'Edit postingan lama',
        platform: 'Instagram',
        platforms: const ['Instagram'],
        scheduledAt: DateTime.now().add(const Duration(days: 1)),
        status: PostStatus.scheduled,
        format: 'Gambar 1:1', // legacy format that previously showed Square image
        mediaAttachments: [
          for (var i = 0; i < 5; i++)
            PostMediaAttachment(
              id: 'media-$i',
              url: 'https://example.com/$i.png',
              filename: 'img_$i.png',
              mimeType: 'image/png',
              bytes: pngBytes,
            ),
        ],
      );

      await tester.pumpWidget(
        _wrapCreateScreen(
          controller: controller,
          initialPost: legacyPost,
          initialConnectedPlatforms: const ['Instagram', 'Facebook'],
        ),
      );
      await tester.pumpAndSettle();

      // Legacy "Gambar 1:1" / "Square image" must NOT appear.
      expect(find.text('Gambar 1:1'), findsNothing);
      expect(find.text('Square image'), findsNothing);
      expect(find.byKey(const ValueKey('format-pill-Postingan')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('format-pill-Video pendek')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('format-pill-Cerita')), findsOneWidget);

      // Shows 5/5 media items and blocks adding a 6th with an alert.
      expect(find.text('Media (5/5)'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('pick-media-upload')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('schedule-rule-alert')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('schedule-rule-alert-ok')));
      await tester.pumpAndSettle();

      // Removing one image drops count to 4/5.
      await tester.tap(find.byKey(const ValueKey('remove-media-0')));
      await tester.pumpAndSettle();
      expect(find.text('Media (4/5)'), findsOneWidget);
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

      await tester.pumpWidget(
        _wrapCreateScreen(
          controller: controller,
          initialConnectedPlatforms: const ['Facebook'],
        ),
      );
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
        (post) =>
            post.status == PostStatus.scheduled && post.platform == 'Facebook',
      );
      SocialPost? publishedPost;

      await tester.pumpWidget(
        _wrapCreateScreen(
          controller: controller,
          initialPost: scheduledPost,
          initialConnectedPlatforms: const ['Facebook'],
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
        _wrapCreateScreen(
          controller: controller,
          initialPost: publishedPost,
          initialConnectedPlatforms: const ['Instagram', 'Facebook'],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('edit-post-now')), findsNothing);
      expect(find.byKey(const ValueKey('save-edit-post')), findsOneWidget);
    },
  );
}
