import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibr/core/theme/app_theme.dart';
import 'package:vibr/features/auth/brand_setup_screen.dart';
import 'package:vibr/features/auth/brand_social_connect_screen.dart';
import 'package:vibr/features/profile/connection/connections_screen.dart';
import 'package:vibr/features/social/backend_social_connection.dart';
import 'package:vibr/features/social/social_account_repository.dart';
import 'package:vibr/features/social/social_connection_service.dart';

class _FakeSocialAccountRepository extends SocialAccountRepository {
  _FakeSocialAccountRepository(this.accounts);

  final List<SocialAccount> accounts;

  @override
  Future<List<SocialAccount>> listForBrand(String brandId) async => accounts;

  @override
  Future<void> disconnect(String accountId) async {
    accounts.removeWhere((a) => a.id == accountId);
  }
}

class _FakeSocialConnectionService extends SocialConnectionService {
  _FakeSocialConnectionService(_FakeSocialAccountRepository repo)
    : super(repository: repo);

  @override
  Future<bool> connect({
    required String platform,
    required String brandId,
  }) async => true;
}

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('id', 'ID'),
    supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: AppTheme.dark,
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SocialAccount.fromJson', () {
    test('parses backend accountName for Instagram, Facebook, and Threads', () {
      final ig = SocialAccount.fromJson({
        'id': 'acc-1',
        'platform': 'instagram',
        'accountName': '@Gezsyx',
        'accountId': '1784140001',
        'status': 'connected',
      });
      final fb = SocialAccount.fromJson({
        'id': 'acc-2',
        'platform': 'facebook',
        'accountName': 'Gezsyx Official',
        'accountId': '100200300',
        'status': 'connected',
      });
      final threads = SocialAccount.fromJson({
        'id': 'acc-3',
        'platform': 'threads',
        'account_name': '@gezsyx_threads',
        'account_id': '998877',
      });

      expect(ig.preferredAccountName, '@Gezsyx');
      expect(ig.handle, '@Gezsyx');
      expect(ig.displayName, '@Gezsyx');
      expect(ig.isDisconnected, isFalse);

      expect(fb.preferredAccountName, 'Gezsyx Official');
      expect(threads.preferredAccountName, '@gezsyx_threads');
    });

    test('falls back to accountId if accountName/username are absent', () {
      final acc = SocialAccount.fromJson({
        'id': 'acc-4',
        'platform': 'INSTAGRAM',
        'accountId': '1784149999',
        'status': 'disconnected',
      });

      expect(acc.platform, 'instagram');
      expect(acc.preferredAccountName, '1784149999');
      expect(acc.isDisconnected, isTrue);
    });
  });

  group('ConnectionsScreen', () {
    testWidgets('shows connected account usernames/names for each platform', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({
        'vibr.current_brand_id': 'brand-1',
      });

      final repo = _FakeSocialAccountRepository([
        SocialAccount.fromJson({
          'id': 'ig-1',
          'platform': 'instagram',
          'accountName': '@Gezsyx',
          'accountId': '101',
          'status': 'connected',
        }),
        SocialAccount.fromJson({
          'id': 'fb-1',
          'platform': 'facebook',
          'accountName': 'Gezsyx Store',
          'accountId': '202',
          'status': 'connected',
        }),
      ]);
      final service = _FakeSocialConnectionService(repo);

      await tester.pumpWidget(
        _wrap(
          ConnectionsScreen(
            instagramConnection: BackendSocialConnection(
              platform: SocialPlatform.instagram,
              service: service,
            ),
            facebookConnection: BackendSocialConnection(
              platform: SocialPlatform.facebook,
              service: service,
            ),
            threadsConnection: BackendSocialConnection(
              platform: SocialPlatform.threads,
              service: service,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('instagram-connection-card')),
          matching: find.text('@Gezsyx'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('facebook-connection-card')),
          matching: find.text('Gezsyx Store'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('threads-connection-card')),
          matching: find.text('Belum ditautkan'),
        ),
        findsOneWidget,
      );
    });
  });

  group('BrandSetupScreen and BrandSocialConnectScreen', () {
    testWidgets(
      'BrandSetupScreen does not show social connect cards and Skip goes straight to onSkip',
      (tester) async {
        var skipped = false;
        var continued = false;

        await tester.pumpWidget(
          _wrap(
            BrandSetupScreen(
              onSkip: () async => skipped = true,
              onContinue: (name, industry, imageBytes) async {
                continued = true;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Hubungkan akunmu'), findsNothing);
        expect(
          find.byKey(const ValueKey('instagram-brand-connect')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('facebook-brand-connect')),
          findsNothing,
        );

        await tester.tap(find.byKey(const ValueKey('brand-setup-skip')));
        await tester.pumpAndSettle();

        expect(skipped, isTrue);
        expect(continued, isFalse);
      },
    );

    testWidgets(
      'BrandSocialConnectScreen shows connected account names and allows skipping',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'vibr.current_brand_id': 'brand-1',
        });

        final repo = _FakeSocialAccountRepository([
          SocialAccount.fromJson({
            'id': 'ig-1',
            'platform': 'instagram',
            'accountName': '@Gezsyx',
            'accountId': '101',
            'status': 'connected',
          }),
        ]);
        final service = _FakeSocialConnectionService(repo);
        var completed = false;

        await tester.pumpWidget(
          _wrap(
            BrandSocialConnectScreen(
              brandName: 'Gezsyx Brand',
              onComplete: () async => completed = true,
              instagramConnection: BackendSocialConnection(
                platform: SocialPlatform.instagram,
                service: service,
              ),
              facebookConnection: BackendSocialConnection(
                platform: SocialPlatform.facebook,
                service: service,
              ),
              threadsConnection: BackendSocialConnection(
                platform: SocialPlatform.threads,
                service: service,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Instagram'), findsOneWidget);
        expect(find.text('Halaman Facebook'), findsOneWidget);
        expect(find.text('Threads'), findsOneWidget);
        expect(find.text('@Gezsyx · Terhubung'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey('brand-social-connect-skip')),
        );
        await tester.pumpAndSettle();

        expect(completed, isTrue);
      },
    );
  });
}
