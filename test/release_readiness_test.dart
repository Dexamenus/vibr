import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibr/core/network/api_exception.dart';
import 'package:vibr/core/models/app_models.dart';
import 'package:vibr/core/state/app_controller.dart';
import 'package:vibr/features/auth/auth_flow.dart';
import 'package:vibr/features/auth/oauth_popup_launcher.dart';
import 'package:vibr/features/profile/delete_account_dialog.dart';
import 'package:vibr/features/profile/profile_repository.dart';
import 'package:vibr/features/schedule/schedule_repository.dart';

final _post = SocialPost(
  id: 's1',
  caption: 'Promo',
  platform: 'Threads',
  scheduledAt: DateTime(2030),
  status: PostStatus.scheduled,
  format: 'Postingan',
  isFromBackend: true,
);

class _Schedules extends ScheduleRepository {
  _Schedules([this.error]);
  final ApiException? error;
  final deleted = <String>[];

  @override
  Future<void> delete(String scheduleId) async {
    if (error != null) throw error!;
    deleted.add(scheduleId);
  }
}

class _Profile extends ProfileRepository {
  _Profile({this.fail = false});
  bool fail;
  int calls = 0;

  @override
  Future<void> deleteAccount() async {
    calls++;
    if (fail) throw const ApiException(message: 'Server sibuk');
  }

  @override
  Future<UserProfile> me() async =>
      const UserProfile(name: 'Budi', email: 'b@vibr.id');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('hapus jadwal', () {
    test('menghapus di server', () async {
      final repo = _Schedules();
      await AppController().deleteScheduledPost(_post, scheduleRepo: repo);
      expect(repo.deleted, ['s1']);
    });

    test('gagal di server: jadwal tetap ada', () async {
      final controller = AppController();
      final post = controller.posts.first.copyWith(isFromBackend: true);
      await expectLater(
        controller.deleteScheduledPost(
          post,
          scheduleRepo: _Schedules(const ApiException(message: 'mati')),
        ),
        throwsA(isA<ApiException>()),
      );
      expect(controller.posts.any((item) => item.id == post.id), isTrue);
    });

    test('sudah tidak ada di server: hilang dari layar', () async {
      final controller = AppController();
      final post = controller.posts.first.copyWith(isFromBackend: true);
      await controller.deleteScheduledPost(
        post,
        scheduleRepo: _Schedules(
          const ApiException(message: 'tidak ada', statusCode: 404),
        ),
      );
      expect(controller.posts.any((item) => item.id == post.id), isFalse);
    });
  });

  test('postingan contoh tidak tampil di akun asli', () async {
    SharedPreferences.setMockInitialValues({
      AuthFlow.backendSessionPreferenceKey: true,
    });
    final controller = AppController();
    expect(controller.posts, isNotEmpty);
    await controller.loadUser(repository: _Profile());
    expect(controller.posts, isEmpty);
  });

  testWidgets('hapus akun perlu konfirmasi dan menampilkan error', (
    tester,
  ) async {
    final repo = _Profile(fail: true);
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id', 'ID'),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showDeleteAccountDialog(
              context,
              repository: repo,
            ),
            child: const Text('buka'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();
    final confirm = find.byKey(const ValueKey('confirm-delete-account'));
    expect(tester.widget<TextButton>(confirm).onPressed, isNull);

    final word = tester
        .widget<TextField>(find.byType(TextField))
        .decoration!
        .hintText!;
    await tester.enterText(find.byType(TextField), word);
    await tester.pump();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.text('Server sibuk'), findsOneWidget);
    expect(result, isNull);

    repo.fail = false;
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(result, isTrue);
    expect(repo.calls, 2);
  });

  group('hubungkan akun di Android', () {
    void background() {
      final binding = TestWidgetsFlutterBinding.instance;
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        binding.handleAppLifecycleStateChanged(state);
      }
    }

    void resume() {
      final binding = TestWidgetsFlutterBinding.instance;
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        binding.handleAppLifecycleStateChanged(state);
      }
    }

    void mockLauncher(WidgetTester tester) =>
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/url_launcher'),
          (_) async => true,
        );

    testWidgets('kembali tanpa selesai = batal', (tester) async {
      mockLauncher(tester);
      bool? result;
      launchOAuthPopupAndPoll(
        url: 'https://contoh.id',
        checkConnected: () async => false,
      ).then((value) => result = value);
      await tester.pump();
      background();
      await tester.pump(const Duration(seconds: 3));
      expect(result, isNull);
      resume();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(result, isFalse);
    });

    testWidgets('terdeteksi terhubung', (tester) async {
      mockLauncher(tester);
      var connected = false;
      bool? result;
      launchOAuthPopupAndPoll(
        url: 'https://contoh.id',
        checkConnected: () async => connected,
      ).then((value) => result = value);
      await tester.pump();
      background();
      connected = true;
      resume();
      await tester.pump();
      await tester.pump();
      expect(result, isTrue);
    });
  });
}
