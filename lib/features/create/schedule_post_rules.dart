abstract final class SchedulePostRules {
  static const int maxMediaCount = 5;

  static const String formatPost = 'Postingan';
  static const String formatReel = 'Video pendek';
  static const String formatStory = 'Cerita';

  static const List<String> canonicalFormats = [
    formatPost,
    formatReel,
    formatStory,
  ];

  static const List<String> canonicalPlatforms = [
    'Instagram',
    'Facebook',
    'Threads',
  ];

  /// Menormalisasi segala format lama (seperti 'Gambar 1:1' / 'Square image')
  /// ke 3 tipe konten utama yang konsisten antara Buat & Edit Jadwal Post.
  static String normalizeFormat(String? raw) {
    final value = raw?.trim().toLowerCase() ?? '';
    return switch (value) {
      'cerita' || 'story' => formatStory,
      'video pendek' || 'reel' || 'reels' => formatReel,
      _ => formatPost,
    };
  }

  static String formatToPostType(String format) {
    return switch (normalizeFormat(format)) {
      formatStory => 'story',
      formatReel => 'reel',
      _ => 'post',
    };
  }

  static String formatDisplayLabel(String format) {
    return switch (normalizeFormat(format)) {
      formatStory => 'Story',
      formatReel => 'Reel',
      _ => 'Post',
    };
  }

  static String platformLabelFromBackend(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'facebook' => 'Facebook',
      'instagram' => 'Instagram',
      'threads' => 'Threads',
      final other when other != null && other.isNotEmpty => other,
      _ => 'Instagram',
    };
  }

  static String platformKeyForBackend(String label) {
    return switch (label.trim().toLowerCase()) {
      'instagram' => 'instagram',
      'facebook' => 'facebook',
      'threads' => 'threads',
      final other => other,
    };
  }

  /// Rule tipe konten per platform:
  /// - Instagram: Post, Reel, Story
  /// - Facebook: Post, Reel, Story
  /// - Threads: hanya Utas/Post (tidak bisa Reel dan Story)
  static bool isFormatAllowedForPlatform(String platform, String format) {
    final normalizedPlatform = platformKeyForBackend(platform);
    final normalizedFormat = normalizeFormat(format);
    if (normalizedPlatform == 'threads') {
      return normalizedFormat == formatPost;
    }
    return true;
  }

  static bool isFormatAllowedForPlatforms(
    Iterable<String> platforms,
    String format,
  ) {
    return platforms.every(
      (platform) => isFormatAllowedForPlatform(platform, format),
    );
  }

  /// Rule kewajiban media per platform + tipe konten:
  /// - Instagram (Post, Reel, Story): wajib Gambar atau Video
  /// - Facebook:
  ///   - Post: Text, Gambar, Video (media opsional)
  ///   - Reel: wajib Gambar atau Video
  ///   - Story: Text, Gambar, Video (media opsional)
  /// - Threads:
  ///   - Utas/Post: Text, Gambar, Video (media opsional)
  static bool requiresMedia({
    required String platform,
    required String format,
  }) {
    final normalizedPlatform = platformKeyForBackend(platform);
    final normalizedFormat = normalizeFormat(format);
    if (normalizedPlatform == 'instagram') {
      return true;
    }
    if (normalizedPlatform == 'facebook' && normalizedFormat == formatReel) {
      return true;
    }
    return false;
  }

  static String? checkPlatformFormatSelection({
    required Iterable<String> platforms,
    required String format,
  }) {
    final normalizedFormat = normalizeFormat(format);
    for (final platform in platforms) {
      if (!isFormatAllowedForPlatform(platform, normalizedFormat)) {
        return 'Platform $platform hanya mendukung tipe postingan Post/Utas '
            'dan tidak mendukung tipe ${formatDisplayLabel(normalizedFormat)}.';
      }
    }
    return null;
  }

  static List<String> validateSubmission({
    required Iterable<String> platforms,
    required String format,
    required int mediaCount,
    required String caption,
    DateTime? scheduledAt,
    DateTime? now,
  }) {
    final violations = <String>[];
    final platformList = platforms.toList(growable: false);
    final normalizedFormat = normalizeFormat(format);
    final formatLabel = formatDisplayLabel(normalizedFormat);

    if (platformList.isEmpty) {
      violations.add('Pilih setidaknya satu platform yang sudah terhubung.');
      return violations;
    }

    if (mediaCount > maxMediaCount) {
      violations.add(
        'Maksimal $maxMediaCount gambar/media yang dapat diunggah dalam satu jadwal postingan.',
      );
    }

    for (final platform in platformList) {
      if (!isFormatAllowedForPlatform(platform, normalizedFormat)) {
        violations.add(
          'Platform $platform hanya mendukung tipe postingan Post/Utas '
          'dan tidak mendukung tipe $formatLabel.',
        );
        continue;
      }
      if (requiresMedia(platform: platform, format: normalizedFormat) &&
          mediaCount == 0) {
        violations.add(
          'Platform $platform dengan tipe $formatLabel wajib menyertakan '
          'minimal 1 media (gambar atau video).',
        );
      }
    }

    if (mediaCount == 0 && caption.trim().isEmpty) {
      violations.add(
        'Tambahkan caption atau minimal 1 media sebelum menerbitkan atau menjadwalkan postingan.',
      );
    }

    if (scheduledAt != null) {
      final referenceNow = now ?? DateTime.now();
      if (!scheduledAt.isAfter(referenceNow)) {
        violations.add('Waktu jadwal tidak boleh sebelum waktu saat ini.');
      }
    }

    return violations;
  }
}
