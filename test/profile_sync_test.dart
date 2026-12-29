import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibr/core/network/api_exception.dart';
import 'package:vibr/core/state/app_controller.dart';
import 'package:vibr/features/home/home_screen.dart';
import 'package:vibr/features/profile/edit_profile/edit_profile_screen.dart';
import 'package:vibr/features/profile/profile_photo.dart';
import 'package:vibr/features/profile/profile_repository.dart';

class _FakeProfileRepository extends ProfileRepository {
  final loaded = Completer<UserProfile>();
  String? savedName;
  bool fail = false;

  @override
  Future<UserProfile> me() => loaded.future;

  @override
  Future<UserProfile> updateName(String name) async {
    if (fail) throw const ApiException(message: 'Server menolak');
    savedName = name;
    return UserProfile(name: name, email: 'anjay@vibr.id');
  }
}

const _user = UserProfile(name: 'anjay', email: 'anjay@vibr.id');

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'vibr.backend_session_active': true,
    }),
  );

  test('memuat akun yang sedang login', () async {
    final controller = AppController();
    final repository = _FakeProfileRepository()..loaded.complete(_user);
    await controller.loadUser(repository: repository);
    expect(controller.user?.email, 'anjay@vibr.id');
  });

  test('profil yang terlambat datang diabaikan setelah logout', () async {
    final controller = AppController();
    final repository = _FakeProfileRepository();
    final loading = controller.loadUser(repository: repository);
    await pumpEventQueue();
    controller.updateUser(null);
    repository.loaded.complete(_user);
    await loading;
    expect(controller.user, isNull);
  });

  test('inisial', () {
    expect(profileInitials('Budi  Santoso'), 'BS');
    expect(profileInitials('anjay'), 'AN');
    expect(profileInitials('a'), 'A');
    expect(profileInitials(' '), '');
  });

  testWidgets('avatar Beranda mengikuti akun, bukan brand', (tester) async {
    final controller = AppController()
      ..brandName = 'payakumbuah'
      ..updateUser(_user);
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          controller: controller,
          onOpenScheduleList: () {},
          onOpenPublishedPosts: () {},
          onOpenInsightsOverview: () {},
          onOpenInsightsComments: () {},
          onOpenProfile: () => opened = true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('AN'));
    expect(opened, isTrue);

    controller.updateUser(null);
    await tester.pump();
    expect(find.byIcon(Icons.person_rounded), findsOneWidget);
  });

  Future<(AppController, _FakeProfileRepository)> open(
    WidgetTester tester, {
    bool fail = false,
  }) async {
    final controller = AppController()..updateUser(_user);
    final repository = _FakeProfileRepository()..fail = fail;
    await tester.pumpWidget(
      MaterialApp(
        home: EditProfileScreen(controller: controller, repository: repository),
      ),
    );
    await tester.enterText(find.byType(TextFormField).first, ' Budi ');
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    return (controller, repository);
  }

  testWidgets('menyimpan nama ke server dan controller', (tester) async {
    final (controller, repository) = await open(tester);
    expect(repository.savedName, 'Budi');
    expect(controller.user?.name, 'Budi');
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });

  testWidgets('nama lama tetap dipakai kalau server menolak', (tester) async {
    final (controller, _) = await open(tester, fail: true);
    expect(find.text('Server menolak'), findsOneWidget);
    expect(controller.user?.name, 'anjay');
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });
}
