import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibr/app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('light appearance updates and persists across app launches', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'vibr.brand_setup_complete': true,
    });

    await tester.pumpWidget(const VibrApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tampilan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terang').last);
    await tester.pumpAndSettle();

    expect(Theme.of(tester.element(find.text('Pratinjau'))).brightness, Brightness.light);
    expect(
      (await SharedPreferences.getInstance()).getString('vibr.theme_mode'),
      'light',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const VibrApp());
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('Jadwal Hari Ini'))).brightness,
      Brightness.light,
    );
  });
}
