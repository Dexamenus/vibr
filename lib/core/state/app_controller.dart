import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/auth_flow.dart';
import '../../features/posts/published_post_repository.dart';
import '../../features/profile/profile_repository.dart';
import '../../features/schedule/post_schedule.dart';
import '../../features/schedule/schedule_repository.dart';
import '../models/app_models.dart';
import '../network/api_exception.dart';

class AppController extends ChangeNotifier {
  AppController() {
    _posts = [
      SocialPost(
        id: 'post-oct-27',
        caption: 'Orbit ungu. Kilau mint. ✦ Sambut ide-ide segar.',
        platform: 'Instagram',
        scheduledAt: DateTime.now().add(const Duration(days: 1)),
        status: PostStatus.scheduled,
        format: 'Gambar 1:1',
      ),
      SocialPost(
        id: 'post-oct-28',
        caption: 'Sedikit warna untuk menyemarakkan tengah pekanmu.',
        platform: 'Instagram',
        scheduledAt: DateTime(2026, 10, 23, 12, 30),
        status: PostStatus.published,
        format: 'Karosel',
      ),
      SocialPost(
        id: 'post-oct-30',
        caption: 'Ide sederhana bisa membawa perubahan besar.',
        platform: 'Facebook',
        scheduledAt: DateTime.now().add(const Duration(days: 3)),
        status: PostStatus.scheduled,
        format: 'Gambar 1:1',
      ),
      SocialPost(
        id: 'post-recent-instagram',
        caption: 'Ruang kecil untuk ide-ide besar. ✨',
        platform: 'Instagram',
        scheduledAt: DateTime.now().subtract(const Duration(days: 1)),
        status: PostStatus.published,
        format: 'Gambar 1:1',
      ),
      SocialPost(
        id: 'post-recent-facebook',
        caption: 'Kreasi minggu ini, dibuat dengan penuh warna.',
        platform: 'Facebook',
        scheduledAt: DateTime.now().subtract(const Duration(days: 5)),
        status: PostStatus.published,
        format: 'Karosel',
      ),
    ];
    _comments = [
      SocialComment(
        id: 'comment-1',
        author: 'Maya Putri',
        handle: '@mayaputri',
        message: 'Bisa berbagi tutorial santai untuk desain ini?',
        postTitle: 'Orbit ungu. Kilau mint. ✦',
        sentiment: CommentSentiment.question,
        receivedAt: DateTime(2026, 10, 31, 10, 15),
        isPriority: true,
      ),
      SocialComment(
        id: 'comment-2',
        author: 'Dita S.',
        handle: '@ditastudio',
        message: 'Warnanya indah! Aku suka sekali ✨',
        postTitle: 'Sambut ide-ide segar',
        sentiment: CommentSentiment.positive,
        receivedAt: DateTime(2026, 10, 31, 9, 40),
      ),
      SocialComment(
        id: 'comment-3',
        author: 'Andi K.',
        handle: '@andikreatif',
        message: 'Biasanya pukul berapa kamu mengunggah karya baru?',
        postTitle: 'Sedikit warna untuk pekanmu',
        sentiment: CommentSentiment.question,
        receivedAt: DateTime(2026, 10, 30, 18, 20),
      ),
      SocialComment(
        id: 'comment-4',
        author: 'Studio North',
        handle: '@studionorth',
        message: 'Bukan gayaku, tetapi usahanya terlihat.',
        postTitle: 'Orbit ungu. Kilau mint. ✦',
        sentiment: CommentSentiment.negative,
        receivedAt: DateTime(2026, 10, 30, 16, 5),
      ),
      SocialComment(
        id: 'comment-5',
        author: 'promo_daily',
        handle: '@promo_daily',
        message: 'Dapatkan ribuan pengikut hari ini! Klik bio kami.',
        postTitle: 'Sambut ide-ide segar',
        sentiment: CommentSentiment.spam,
        receivedAt: DateTime(2026, 10, 30, 14),
      ),
    ];
    _postComments = [
      PostComment(
        id: 'post-comment-recent-1',
        postId: 'post-recent-instagram',
        author: 'Maya Putri',
        handle: '@mayaputri',
        message: 'Warna dan komposisinya cantik sekali!',
        createdAt: DateTime.now().subtract(const Duration(hours: 5)),
      ),
      PostComment(
        id: 'post-comment-recent-2',
        postId: 'post-recent-facebook',
        author: 'Andi K.',
        handle: '@andikreatif',
        message: 'Boleh tahu inspirasi di balik desain ini?',
        createdAt: DateTime.now().subtract(const Duration(days: 4)),
        sentiment: CommentSentiment.question,
      ),
    ];
    _postCommentReplies = [];
  }

  late List<SocialPost> _posts;
  late List<SocialComment> _comments;
  late List<PostComment> _postComments;
  late List<PostCommentReply> _postCommentReplies;
  String brandName = 'Zahira Studio';
  String brandIndustry = 'Belum dipilih';
  Uint8List? brandImageBytes;
  // Akun yang sedang login; null selama belum dimuat.
  UserProfile? user;
  int _userVersion = 0;
  bool _syncedFromBackend = false;
  Object? lastSyncError;

  bool get syncedFromBackend => _syncedFromBackend;

  Future<String?> _currentBrandId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(AuthFlow.currentBrandIdPreferenceKey);
  }

  void updateUser(UserProfile? value) {
    _userVersion++;
    // Ganti akun atau logout: buang postingan contoh / milik akun sebelumnya.
    if (value?.email != user?.email && (user != null || !_syncedFromBackend)) {
      _posts = [];
      _syncedFromBackend = false;
    }
    user = value;
    notifyListeners();
  }

  // Dipanggil saat app dibuka dengan sesi yang masih tersimpan.
  Future<void> loadUser({ProfileRepository? repository}) async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(AuthFlow.backendSessionPreferenceKey) ?? false)) return;

    // Postingan contoh tidak boleh tampil di akun asli.
    if (!_syncedFromBackend) {
      _posts = [];
      notifyListeners();
    }

    final repo = repository ?? ProfileRepository();
    final version = _userVersion;
    try {
      final loaded = await repo.me();
      // Abaikan kalau selama menunggu user sudah logout atau ganti nama.
      if (version == _userVersion) updateUser(loaded);
    } catch (error) {
      debugPrint('Gagal memuat profil: $error');
    } finally {
      if (repository == null) repo.close();
    }
  }

  // Sync _posts dari backend: GET schedules + GET published-posts, replace
  // demo seed dengan data real. Dipanggil dari schedule_post_list_screen +
  // published_posts_screen + home refresh.
  Future<void> syncFromBackend({ScheduleRepository? scheduleRepo,
      PublishedPostRepository? publishedRepo}) async {
    final brandId = await _currentBrandId();
    if (brandId == null || brandId.isEmpty) {
      lastSyncError = 'Brand belum di-setup.';
      return;
    }
    final sRepo = scheduleRepo ?? ScheduleRepository();
    final pRepo = publishedRepo ?? PublishedPostRepository();
    try {
      final schedules = await sRepo.list(brandId: brandId);
      final published = await pRepo.list(brandId: brandId);

      // Deduplikasi jadwal dan published-posts berdasarkan schedule id agar
      // posting yang sudah tayang tidak muncul ganda atau jadi entri kosong.
      final byId = <String, ({PostScheduleBrief brief, PostStatus fallback})>{};
      for (final s in schedules) {
        if (!s.hasRenderableContent) continue;
        byId[s.id] = (brief: s, fallback: PostStatus.scheduled);
      }
      for (final p in published) {
        if (!p.hasRenderableContent) continue;
        final existing = byId[p.id];
        if (existing != null) {
          byId[p.id] = (
            brief: existing.brief.mergeWithPublished(p),
            fallback: PostStatus.published,
          );
        } else {
          byId[p.id] = (brief: p, fallback: PostStatus.published);
        }
      }

      final combined = <SocialPost>[
        for (final entry in byId.values)
          _briefToSocialPost(entry.brief, defaultStatus: entry.fallback),
      ];
      _posts = combined;
      _syncedFromBackend = true;
      lastSyncError = null;
      notifyListeners();
    } catch (error) {
      lastSyncError = error;
    } finally {
      if (scheduleRepo == null) sRepo.close();
      if (publishedRepo == null) pRepo.close();
    }
  }

  SocialPost _briefToSocialPost(
    PostScheduleBrief brief, {
    required PostStatus defaultStatus,
  }) {
    final status = switch (brief.status) {
      PostScheduleStatus.draft => PostStatus.draft,
      PostScheduleStatus.scheduled => PostStatus.scheduled,
      PostScheduleStatus.publishing => PostStatus.scheduled,
      PostScheduleStatus.published => PostStatus.published,
      PostScheduleStatus.failed => PostStatus.failed,
      PostScheduleStatus.canceled => PostStatus.draft,
      PostScheduleStatus.unknown => defaultStatus,
    };
    final platformLabel = _platformLabel(brief.platform);
    // Untuk posting yang sudah tayang, gunakan publishedAt sebagai waktu utama
    // agar langsung muncul di riwayat "7 hari terakhir" (meski publishNow
    // menjadwalkan beberapa detik di depan).
    final effectiveTimestamp = status == PostStatus.published
        ? (brief.publishedAt ?? brief.scheduledAt ?? DateTime.now())
        : (brief.scheduledAt ?? brief.publishedAt ?? DateTime.now());
    return SocialPost(
      id: brief.id,
      caption: brief.caption?.trim().isNotEmpty == true
          ? brief.caption!
          : brief.title,
      platform: platformLabel,
      platforms: [platformLabel],
      scheduledAt: effectiveTimestamp,
      status: status,
      format: _formatFromPostType(brief.postType),
      imageUrl: brief.thumbnailUrl,
      mediaAttachments: [
        for (final item in brief.media)
          PostMediaAttachment(
            id: item.id,
            url: item.url,
            thumbnailUrl: item.thumbnailUrl,
            filename: item.filename,
            mimeType: item.mimeType,
          ),
      ],
      isFromBackend: true,
      publishedPostId: brief.publishedPostId,
      commentCount: brief.commentCount,
    );
  }

  String _platformLabel(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'facebook':
        return 'Facebook';
      case 'instagram':
        return 'Instagram';
      case 'threads':
        return 'Threads';
      default:
        return 'Instagram';
    }
  }

  String _formatFromPostType(String? type) {
    switch (type?.trim().toLowerCase()) {
      case 'story':
        return 'Cerita';
      case 'reel':
        return 'Video pendek';
      default:
        return 'Postingan';
    }
  }

  List<SocialPost> get posts {
    final result = [..._posts]
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return List.unmodifiable(result);
  }

  List<SocialComment> get comments => List.unmodifiable(_comments);

  List<SocialPost> publishedPostsBetween(
    DateTime start,
    DateTime end, {
    String? platform,
  }) =>
      posts
          .where(
            (post) =>
                post.status == PostStatus.published &&
                !post.scheduledAt.isBefore(start) &&
                !post.scheduledAt.isAfter(end) &&
                (platform == null || post.targetPlatforms.contains(platform)),
          )
          .toList()
        ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));

  List<PostComment> commentsForPost(String postId) => List.unmodifiable(
    _postComments.where((comment) => comment.postId == postId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
  );

  List<PostCommentReply> repliesForPostComment(String commentId) =>
      List.unmodifiable(
        _postCommentReplies
            .where((reply) => reply.commentId == commentId)
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt)),
      );

  void addPostComment({
    required String postId,
    required String author,
    required String message,
    String? handle,
  }) {
    final trimmedMessage = message.trim();
    if (trimmedMessage.isEmpty) {
      throw ArgumentError.value(message, 'message', 'Must not be empty.');
    }
    if (!_posts.any((post) => post.id == postId)) {
      throw StateError('Cannot comment on a post that does not exist.');
    }
    _postComments.add(
      PostComment(
        id: 'post-comment-${DateTime.now().microsecondsSinceEpoch}',
        postId: postId,
        author: author,
        handle: handle,
        message: trimmedMessage,
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
  }

  void addPostCommentReply({
    required String commentId,
    required String author,
    required String message,
  }) {
    final trimmedMessage = message.trim();
    if (trimmedMessage.isEmpty) {
      throw ArgumentError.value(message, 'message', 'Must not be empty.');
    }
    if (!_postComments.any((comment) => comment.id == commentId)) {
      throw StateError('Cannot reply to a comment that does not exist.');
    }
    _postCommentReplies.add(
      PostCommentReply(
        id: 'post-comment-reply-${DateTime.now().microsecondsSinceEpoch}',
        commentId: commentId,
        author: author,
        message: trimmedMessage,
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
  }

  List<SocialPost> postsOn(DateTime day) => posts
      .where(
        (post) =>
            post.scheduledAt.year == day.year &&
            post.scheduledAt.month == day.month &&
            post.scheduledAt.day == day.day,
      )
      .toList();

  List<SocialComment> commentsFor(CommentSentiment? sentiment) =>
      _comments.where((comment) {
        return !comment.isResolved &&
            (sentiment == null || comment.sentiment == sentiment);
      }).toList()..sort((a, b) {
        if (a.isPriority != b.isPriority) return a.isPriority ? -1 : 1;
        return b.receivedAt.compareTo(a.receivedAt);
      });

  void updateBrandName(String value) {
    brandName = value.trim().isEmpty ? 'Merek Anda' : value.trim();
    notifyListeners();
  }

  void updateBrandProfile({
    required String name,
    required String industry,
    Uint8List? imageBytes,
  }) {
    brandName = name.trim();
    brandIndustry = industry;
    brandImageBytes = imageBytes;
    notifyListeners();
  }

  SocialPost addPost({
    required String caption,
    required String platform,
    List<String>? platforms,
    required DateTime scheduledAt,
    required String format,
    Uint8List? imageBytes,
    String? imageName,
    PostStatus status = PostStatus.scheduled,
  }) {
    final post = SocialPost(
      id: 'post-${DateTime.now().microsecondsSinceEpoch}',
      caption: caption,
      platform: platforms?.first ?? platform,
      platforms: platforms ?? [platform],
      scheduledAt: scheduledAt,
      status: status,
      format: format,
      imageBytes: imageBytes,
      imageName: imageName,
    );
    _posts.add(post);
    notifyListeners();
    return post;
  }

  // Hapus di server dulu; kalau gagal, jadwal tetap tampil karena masih akan
  // tayang.
  Future<void> deleteScheduledPost(
    SocialPost post, {
    ScheduleRepository? scheduleRepo,
  }) async {
    if (post.isFromBackend) {
      final repo = scheduleRepo ?? ScheduleRepository();
      try {
        await repo.delete(post.id);
      } on ApiException catch (error) {
        if (error.statusCode != 404) rethrow; // 404 = sudah terhapus.
      } finally {
        if (scheduleRepo == null) repo.close();
      }
    }
    deletePost(post.id);
  }

  void deletePost(String id) {
    _posts.removeWhere((post) => post.id == id);
    notifyListeners();
  }

  void updatePost(SocialPost updated) {
    final index = _posts.indexWhere((post) => post.id == updated.id);
    if (index == -1) return;
    _posts[index] = updated;
    notifyListeners();
  }

  void resolveComment(String id) {
    _comments = [
      for (final comment in _comments)
        if (comment.id == id) comment.copyWith(isResolved: true) else comment,
    ];
    notifyListeners();
  }
}
