import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vibr/core/models/app_models.dart';
import 'package:vibr/core/state/app_controller.dart';
import 'package:vibr/features/create/create_screen.dart';
import 'package:vibr/features/posts/post_detail_screen.dart';
import 'package:vibr/features/posts/published_posts_screen.dart';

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
}
