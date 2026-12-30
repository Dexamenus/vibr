import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibr/core/models/app_models.dart';
import 'package:vibr/core/state/app_controller.dart';
import 'package:vibr/features/create/create_screen.dart';
import 'package:vibr/features/posts/post_detail_screen.dart';
import 'package:vibr/features/posts/published_post_repository.dart';
import 'package:vibr/features/posts/published_posts_screen.dart';
import 'package:vibr/features/schedule/post_schedule.dart';
import 'package:vibr/features/schedule/schedule_repository.dart';

class _FakeScheduleRepository extends ScheduleRepository {
  _FakeScheduleRepository(this.items);

  final List<PostScheduleBrief> items;

  @override
  Future<List<PostScheduleBrief>> list({
    required String brandId,
    String? status,
    DateTime? from,
    DateTime? to,
    int page = 1,
    int limit = 50,
  }) async => items;
}

class _FakePublishedPostRepository extends PublishedPostRepository {
  _FakePublishedPostRepository(this.items);

  final List<PostScheduleBrief> items;

  @override
  Future<List<PostScheduleBrief>> list({
    required String brandId,
    String? platform,
    int page = 1,
    int limit = 50,
  }) async => items;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'published posts are limited to the last seven days and filter by platform',
    () {
      final controller = AppController();
      final now = DateTime.now();
      final start = now.subtract(const Duration(days: 7));

      final allPosts = controller.publishedPostsBetween(start, now);
      final facebookPosts = controller.publishedPostsBetween(
        start,
        now,
        platform: 'Facebook',
      );

      expect(allPosts, hasLength(2));
      expect(facebookPosts, hasLength(1));
      expect(
        allPosts.every((post) => post.status == PostStatus.published),
        isTrue,
      );
      expect(
        allPosts.every(
          (post) =>
              !post.scheduledAt.isBefore(start) &&
              !post.scheduledAt.isAfter(now),
        ),
        isTrue,
      );
    },
  );

  testWidgets('published list filter updates count and opens a post', (
    tester,
  ) async {
    final controller = AppController();
    SocialPost? selectedPost;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id', 'ID'),
        home: PublishedPostsScreen(
          controller: controller,
          onPostTap: (post) => selectedPost = post,
          onPostEdit: (_) {},
        ),
      ),
    );

    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('published-post-count')))
          .data,
      '2',
    );
    await tester.tap(find.byKey(const ValueKey('published-filter-Facebook')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('published-post-count')))
          .data,
      '1',
    );
    expect(
      find.text('Kreasi minggu ini, dibuat dengan penuh warna.'),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const ValueKey('published-post-post-recent-facebook')),
    );
    expect(selectedPost?.id, 'post-recent-facebook');
  });

  testWidgets('published list can open edit for a recent post', (tester) async {
    final controller = AppController();
    SocialPost? selectedPost;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id', 'ID'),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-published-posts'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PublishedPostsScreen(
                    controller: controller,
                    onPostTap: (_) {},
                    onPostEdit: (post) => selectedPost = post,
                  ),
                ),
              ),
              child: const Text('Open published posts'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('open-published-posts')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        const ValueKey('published-post-options-post-recent-instagram'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Edit'));
    await tester.pumpAndSettle();

    expect(selectedPost?.id, 'post-recent-instagram');
    expect(find.byType(PublishedPostsScreen), findsNothing);
  });

  testWidgets('post details can add comments to the selected post', (
    tester,
  ) async {
    final controller = AppController();
    final post = controller
        .publishedPostsBetween(
          DateTime.now().subtract(const Duration(days: 7)),
          DateTime.now(),
        )
        .first;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id', 'ID'),
        home: PostDetailScreen(post: post, controller: controller),
      ),
    );

    expect(find.text('Warna dan komposisinya cantik sekali!'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('post-comment-field')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('post-comment-field')),
      'Terima kasih atas komentarnya!',
    );
    await tester.tap(find.byKey(const ValueKey('add-post-comment')));
    await tester.pumpAndSettle();

    expect(find.text('Terima kasih atas komentarnya!'), findsOneWidget);
    expect(controller.commentsForPost(post.id), hasLength(2));
    expect(
      find.byKey(const ValueKey('edit-post-comment-post-comment-recent-1')),
      findsNothing,
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey('reply-post-comment-post-comment-recent-1')),
    );
    await tester.tap(
      find.byKey(const ValueKey('reply-post-comment-post-comment-recent-1')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reply-post-comment-field')),
      'Terima kasih!',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('send-post-comment-reply')));
    await tester.pumpAndSettle();
    expect(find.text('Terima kasih!'), findsOneWidget);
    expect(
      controller.repliesForPostComment('post-comment-recent-1'),
      hasLength(1),
    );
  });

  testWidgets('edit post cancel returns to schedule without saving', (
    tester,
  ) async {
    final controller = AppController();
    final post = controller.posts.firstWhere(
      (post) => post.status == PostStatus.scheduled,
    );
    var selectedTab = -1;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id', 'ID'),
        home: CreateScreen(
          controller: controller,
          initialPost: post,
          onNavigationSelected: (index) => selectedTab = index,
          onPostScheduled: (_) {},
          onPostPublished: (_) {},
          onPostUpdated: (_) {},
          showBottomNavigation: false,
        ),
      ),
    );

    await tester.ensureVisible(find.byKey(const ValueKey('cancel-edit-post')));
    await tester.tap(find.byKey(const ValueKey('cancel-edit-post')));

    expect(selectedTab, 1);
    expect(controller.posts.firstWhere((item) => item.id == post.id), post);
  });

  test(
    'PostScheduleBrief.fromJson unwraps nested schedule from published-posts response',
    () {
      final now = DateTime.now().toUtc();
      final brief = PostScheduleBrief.fromJson({
        'id': 'published-row-1',
        'platformPostId': 'th_999',
        'platformUrl': 'https://www.threads.net/t/th_999',
        'publishedAt': now.toIso8601String(),
        'schedule': {
          'id': 'sched-threads-1',
          'title': 'Utas pertama di Threads',
          'postType': 'post',
          'status': 'published',
          'scheduledAt': now.add(const Duration(seconds: 10)).toIso8601String(),
          'publishedAt': now.toIso8601String(),
          'caption': 'Halo dari Threads!',
          'thumbnailUrl': null,
          'platform': 'threads',
          'accountName': '@gezsyx',
        },
        'latestSnapshot': null,
      });

      expect(brief.id, 'sched-threads-1');
      expect(brief.publishedPostId, 'published-row-1');
      expect(brief.platform, 'threads');
      expect(brief.caption, 'Halo dari Threads!');
      expect(brief.status, PostScheduleStatus.published);
      expect(brief.hasRenderableContent, isTrue);
    },
  );

  test(
    'syncFromBackend deduplicates published posts, keeps Threads history, and drops empty ghost Instagram rows',
    () async {
      SharedPreferences.setMockInitialValues({
        'vibr.current_brand_id': 'brand-1',
      });
      final now = DateTime.now().toUtc();

      // Simulasi respons /brands/:brandId/schedules (punya Threads published + 1 entri kosong rusak)
      final scheduleItems = [
        PostScheduleBrief.fromJson({
          'id': 'sched-threads-1',
          'title': 'Utas Threads',
          'postType': 'post',
          'status': 'published',
          // publishNow biasanya set scheduledAt beberapa detik ke depan
          'scheduledAt': now.add(const Duration(seconds: 10)).toIso8601String(),
          'publishedAt': now.subtract(const Duration(minutes: 2)).toIso8601String(),
          'caption': {'caption': 'Post Threads berhasil tayang!'},
          'socialAccount': {'platform': 'threads', 'accountName': '@gezsyx'},
          'media': const [],
        }),
        PostScheduleBrief.fromJson({
          'id': 'sched-ig-1',
          'title': 'Foto IG',
          'postType': 'post',
          'status': 'published',
          'scheduledAt': now.subtract(const Duration(hours: 2)).toIso8601String(),
          'publishedAt': now.subtract(const Duration(hours: 2)).toIso8601String(),
          'caption': {'caption': 'Post IG dengan gambar'},
          'socialAccount': {'platform': 'instagram', 'accountName': '@Gezsyx'},
          'media': [
            {
              'mediaAsset': {
                'id': 'm-1',
                'url': 'https://example.com/ig.jpg',
                'thumbnailUrl': 'https://example.com/ig_thumb.jpg',
                'filename': 'ig.jpg',
                'mimeType': 'image/jpeg',
              },
            },
          ],
        }),
        // Ghost record tanpa caption, title, maupun media
        PostScheduleBrief.fromJson({
          'id': 'ghost-empty-1',
          'title': '',
          'status': 'scheduled',
          'scheduledAt': now.add(const Duration(hours: 1)).toIso8601String(),
          'socialAccount': {'platform': 'instagram'},
          'media': const [],
        }),
      ];

      // Simulasi respons /brands/:brandId/published-posts (membungkus `schedule`)
      final publishedItems = [
        PostScheduleBrief.fromJson({
          'id': 'pub-row-threads',
          'publishedAt': now.subtract(const Duration(minutes: 2)).toIso8601String(),
          'schedule': {
            'id': 'sched-threads-1',
            'title': 'Utas Threads',
            'postType': 'post',
            'status': 'published',
            'scheduledAt': now.add(const Duration(seconds: 10)).toIso8601String(),
            'publishedAt': now.subtract(const Duration(minutes: 2)).toIso8601String(),
            'caption': 'Post Threads berhasil tayang!',
            'thumbnailUrl': null,
            'platform': 'threads',
            'accountName': '@gezsyx',
          },
        }),
        PostScheduleBrief.fromJson({
          'id': 'pub-row-ig',
          'publishedAt': now.subtract(const Duration(hours: 2)).toIso8601String(),
          'schedule': {
            'id': 'sched-ig-1',
            'title': 'Foto IG',
            'postType': 'post',
            'status': 'published',
            'scheduledAt': now.subtract(const Duration(hours: 2)).toIso8601String(),
            'publishedAt': now.subtract(const Duration(hours: 2)).toIso8601String(),
            'caption': 'Post IG dengan gambar',
            'thumbnailUrl': 'https://example.com/ig_thumb.jpg',
            'platform': 'instagram',
            'accountName': '@Gezsyx',
          },
        }),
      ];

      final controller = AppController();
      addTearDown(controller.dispose);
      await controller.syncFromBackend(
        scheduleRepo: _FakeScheduleRepository(scheduleItems),
        publishedRepo: _FakePublishedPostRepository(publishedItems),
      );

      // Harus tepat 2 post (tidak terduplikasi, tidak ada entri Instagram kosong).
      expect(controller.posts, hasLength(2));
      expect(
        controller.posts.where((p) => p.caption.trim().isEmpty && p.imageUrl == null),
        isEmpty,
      );

      final recentThreads = controller.publishedPostsBetween(
        DateTime.now().subtract(const Duration(days: 7)),
        DateTime.now().add(const Duration(minutes: 1)),
        platform: 'Threads',
      );
      expect(recentThreads, hasLength(1));
      expect(recentThreads.first.caption, 'Post Threads berhasil tayang!');
      expect(recentThreads.first.platform, 'Threads');

      final recentIg = controller.publishedPostsBetween(
        DateTime.now().subtract(const Duration(days: 7)),
        DateTime.now().add(const Duration(minutes: 1)),
        platform: 'Instagram',
      );
      expect(recentIg, hasLength(1));
      expect(recentIg.first.mediaAttachments, hasLength(1));
    },
  );

  testWidgets('published list shows Threads filter chip and Threads posts', (
    tester,
  ) async {
    final controller = AppController();
    addTearDown(controller.dispose);
    controller.addPost(
      caption: 'Utas Threads terbaru!',
      platform: 'Threads',
      scheduledAt: DateTime.now().subtract(const Duration(hours: 2)),
      format: 'Postingan',
      status: PostStatus.published,
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id', 'ID'),
        home: PublishedPostsScreen(
          controller: controller,
          onPostTap: (_) {},
          onPostEdit: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('published-filter-Threads')), findsOneWidget);
    expect(find.text('Utas Threads terbaru!'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('published-filter-Threads')));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('published-post-count')))
          .data,
      '1',
    );
    expect(find.text('Utas Threads terbaru!'), findsOneWidget);
    expect(find.byIcon(Icons.alternate_email_rounded), findsOneWidget);
  });
}
