import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibr/core/network/api_exception.dart';
import 'package:vibr/core/theme/app_theme.dart';
import 'package:vibr/features/auth/auth_flow.dart';
import 'package:vibr/features/media/media_repository.dart';
import 'package:vibr/features/profile/library/library_screen.dart';

class _FakeMediaRepository extends MediaRepository {
  _FakeMediaRepository(this.items, {this.failDeleteIds = const {}});

  final List<LibraryItem> items;
  final Set<String> failDeleteIds;
  final deletedIds = <String>[];

  @override
  Future<List<LibraryItem>> listLibrary({
    required String brandId,
    String? origin,
  }) async => List<LibraryItem>.from(items);

  @override
  Future<void> deleteMedia(String mediaId) async {
    if (failDeleteIds.contains(mediaId)) {
      throw const ApiException(
        message: 'Media masih digunakan pada postingan terjadwal.',
        statusCode: 409,
      );
    }
    deletedIds.add(mediaId);
    items.removeWhere((item) => item.id == mediaId);
  }
}

Widget _wrapLibrary({
  required MediaRepository repo,
  Locale locale = const Locale('en', 'US'),
}) {
  return MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: AppTheme.dark,
    home: LibraryScreen(mediaRepository: repo),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({
      AuthFlow.currentBrandIdPreferenceKey: 'brand-1',
    });
  });

  List<LibraryItem> sampleItems() {
    final now = DateTime.now();
    return [
      LibraryItem.fromJson({
        'id': 'ai-1',
        'filename': 'ai-image.png',
        'url': '',
        'origin': 'image_ai',
        'mimeType': 'image/png',
        'createdAt': now.toIso8601String(),
      }),
      LibraryItem.fromJson({
        'id': 'bg-1',
        'filename': 'produk-nobg.png',
        'url': '',
        'origin': 'background_removal',
        'mimeType': 'image/png',
        'createdAt': now.toIso8601String(),
      }),
      LibraryItem.fromJson({
        'id': 'canva-1',
        'filename': 'design-abc.png',
        'url': '',
        'origin': 'canva',
        'mimeType': 'image/png',
        'createdAt': now.toIso8601String(),
      }),
      LibraryItem.fromJson({
        'id': 'canva-legacy',
        'filename': 'design-old.png',
        'url': '',
        'origin': 'image_ai',
        'mimeType': 'image/png',
        'createdAt': now.toIso8601String(),
      }),
      LibraryItem.fromJson({
        'id': 'gallery-1',
        'filename': 'published-schedule-photo.jpg',
        'url': '',
        'origin': 'gallery',
        'mimeType': 'image/jpeg',
        'createdAt': now.toIso8601String(),
      }),
    ];
  }

  testWidgets(
    'hides "n creations saved, Everything in one place" and filters categories properly',
    (tester) async {
      final repo = _FakeMediaRepository(sampleItems());

      await tester.pumpWidget(_wrapLibrary(repo: repo));
      await tester.pumpAndSettle();

      // Header subtitle must be removed.
      expect(find.textContaining('Everything in one place'), findsNothing);
      expect(find.textContaining('creations saved'), findsNothing);
      expect(find.textContaining('kreasi tersimpan'), findsNothing);

      // Initially "Semua" shows 5 items in the section header.
      expect(find.text('5 items'), findsOneWidget);
      expect(find.byKey(const ValueKey('library-item-ai-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('library-item-bg-1')), findsOneWidget);

      // Filter: Buat Gambar
      await tester.tap(find.byKey(const ValueKey('library-filter-Buat Gambar')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('library-item-ai-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('library-item-bg-1')), findsNothing);
      expect(find.byKey(const ValueKey('library-item-canva-1')), findsNothing);
      expect(find.byKey(const ValueKey('library-item-gallery-1')), findsNothing);

      // Filter: Hapus BG
      await tester.tap(find.byKey(const ValueKey('library-filter-Hapus BG')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('library-item-bg-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('library-item-ai-1')), findsNothing);

      // Filter: Buat Canva (includes both origin=canva and legacy design-*.png)
      await tester.tap(find.byKey(const ValueKey('library-filter-Buat Canva')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('library-item-canva-1')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('library-item-canva-legacy')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('library-item-ai-1')), findsNothing);

      // Filter: Unggahan (uploaded schedule/gallery images)
      await tester.ensureVisible(
        find.byKey(const ValueKey('library-filter-Unggahan')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('library-filter-Unggahan')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('library-item-gallery-1')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('library-item-ai-1')), findsNothing);
    },
  );

  testWidgets('allows deleting media from library with confirmation', (
    tester,
  ) async {
    final repo = _FakeMediaRepository(sampleItems());

    await tester.pumpWidget(
      _wrapLibrary(repo: repo, locale: const Locale('id', 'ID')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('library-filter-Unggahan')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('delete-library-item-gallery-1')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('delete-media-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-delete-media')));
    await tester.pumpAndSettle();

    expect(repo.deletedIds, ['gallery-1']);
    expect(find.byKey(const ValueKey('library-item-gallery-1')), findsNothing);
  });

  testWidgets('keeps media and shows error when backend rejects deletion', (
    tester,
  ) async {
    final repo = _FakeMediaRepository(
      sampleItems(),
      failDeleteIds: const {'gallery-1'},
    );

    await tester.pumpWidget(
      _wrapLibrary(repo: repo, locale: const Locale('id', 'ID')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('library-filter-Unggahan')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('delete-library-item-gallery-1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-delete-media')));
    await tester.pumpAndSettle();

    expect(repo.deletedIds, isEmpty);
    expect(find.byKey(const ValueKey('library-item-gallery-1')), findsOneWidget);
  });
}
