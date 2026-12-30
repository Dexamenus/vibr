import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibr/core/models/dashboard_home.dart';
import 'package:vibr/core/network/api_exception.dart';
import 'package:vibr/core/network/user_error_message.dart';
import 'package:vibr/core/state/app_controller.dart';
import 'package:vibr/core/theme/app_theme.dart';
import 'package:vibr/features/auth/auth_flow.dart';
import 'package:vibr/features/dashboard/dashboard_repository.dart';
import 'package:vibr/features/home/home_screen.dart';

class _FakeDashboardRepository extends DashboardRepository {
  _FakeDashboardRepository({this.errorToThrow})
    : super(tokenReader: () async => 'token');

  final Object? errorToThrow;
  int homeCalls = 0;

  @override
  Future<DashboardHome> home(String brandId, {String? timezone}) async {
    homeCalls++;
    if (errorToThrow != null) throw errorToThrow!;
    return DashboardHome(
      greeting: 'Hi, Tester',
      date: 'Wednesday, Dec 30',
      brandId: brandId,
      brandName: 'Vibr Studio',
      scheduledCount: 2,
      publishedThisWeek: 4,
      needReplyCount: 1,
      newComments: 3,
      tools: const [],
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UserErrorMessage sanitizer', () {
    test('turns network/socket/IP/URL errors into clean internet message', () {
      final dioErr = DioException.connectionError(
        requestOptions: RequestOptions(
          path: 'http://103.10.20.30:3000/api/brands/b1/dashboard',
        ),
        reason:
            "SocketException: Failed host lookup: '103.10.20.30' (OS Error: No address associated with hostname, errno = 7)",
      );

      final formatted = formatUserError(dioErr);
      expect(formatted, kInternetErrorMessage);
      expect(formatted, isNot(contains('103.10.20.30')));
      expect(formatted, isNot(contains('http')));
      expect(formatted, isNot(contains('DioException')));
      expect(formatted, isNot(contains('SocketException')));
    });

    test('strips raw JSON, HTML, IPs, URLs, and exception prefixes', () {
      expect(
        sanitizeErrorMessage(
          '{"success":false,"statusCode":500,"message":"internal"}',
          statusCode: 500,
        ),
        kServerErrorMessage,
      );
      expect(
        sanitizeErrorMessage('<html><body>502 Bad Gateway</body></html>', statusCode: 502),
        kServerErrorMessage,
      );
      final stripped = sanitizeErrorMessage(
        'ApiException (HTTP 400): Gagal menghubungi https://api.example.com:8443/v1/test',
      );
      expect(stripped, isNot(contains('https://')));
      expect(stripped, isNot(contains('api.example.com')));
      expect(stripped, isNot(contains('ApiException')));

      const cleanApi = ApiException(message: 'Email sudah terdaftar.');
      expect(cleanApi.toString(), 'Email sudah terdaftar.');
      expect(formatUserError(cleanApi), 'Email sudah terdaftar.');
    });
  });

  group('HomeScreen error rendering and auto-refresh', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({
        AuthFlow.currentBrandIdPreferenceKey: 'brand-1',
      });
    });

    testWidgets(
      'HomeScreen shows clean internet error without leaking IP or URL',
      (tester) async {
        final controller = AppController();
        addTearDown(controller.dispose);
        final repo = _FakeDashboardRepository(
          errorToThrow: DioException.connectionError(
            requestOptions: RequestOptions(
              path: 'http://192.168.1.99:3000/api/dashboard',
            ),
            reason: 'Failed host lookup: 192.168.1.99',
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('id', 'ID'),
            supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: AppTheme.dark,
            home: HomeScreen(
              controller: controller,
              dashboardRepository: repo,
              onOpenScheduleList: () {},
              onOpenPublishedPosts: () {},
              onOpenInsightsOverview: () {},
              onOpenProfile: () {},
              showBottomNavigation: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('home-error-banner')), findsOneWidget);
        expect(find.text('Pastikan terhubung dengan internet.'), findsOneWidget);
        expect(find.textContaining('192.168.1.99'), findsNothing);
        expect(find.textContaining('http://'), findsNothing);
        expect(find.textContaining('DioException'), findsNothing);
        expect(find.textContaining('ApiException'), findsNothing);
      },
    );

    testWidgets(
      'HomeScreen refreshes every time it becomes active or refreshToken changes',
      (tester) async {
        final controller = AppController();
        addTearDown(controller.dispose);
        final repo = _FakeDashboardRepository();

        Widget buildHome({required bool active, required int token}) {
          return MaterialApp(
            locale: const Locale('id', 'ID'),
            supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: AppTheme.dark,
            home: HomeScreen(
              controller: controller,
              dashboardRepository: repo,
              active: active,
              refreshToken: token,
              onOpenScheduleList: () {},
              onOpenPublishedPosts: () {},
              onOpenInsightsOverview: () {},
              onOpenProfile: () {},
              showBottomNavigation: false,
            ),
          );
        }

        // Starts inactive -> no fetch yet.
        await tester.pumpWidget(buildHome(active: false, token: 0));
        await tester.pumpAndSettle();
        expect(repo.homeCalls, 0);

        // Switching to Home tab triggers refresh.
        await tester.pumpWidget(buildHome(active: true, token: 1));
        await tester.pumpAndSettle();
        expect(repo.homeCalls, 1);

        // Switching away and coming back triggers refresh again.
        await tester.pumpWidget(buildHome(active: false, token: 1));
        await tester.pumpAndSettle();
        await tester.pumpWidget(buildHome(active: true, token: 2));
        await tester.pumpAndSettle();
        expect(repo.homeCalls, 2);

        // Returning from a pushed page (refreshToken bump while active) refreshes again.
        await tester.pumpWidget(buildHome(active: true, token: 3));
        await tester.pumpAndSettle();
        expect(repo.homeCalls, 3);
      },
    );
  });
}
