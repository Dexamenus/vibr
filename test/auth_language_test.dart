import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vibr/features/auth/auth_widgets.dart';
import 'package:vibr/features/auth/register_screen.dart';

void main() {
  testWidgets('Sign Up screen shows language selector and switches locale', (
    tester,
  ) async {
    Locale? selectedLocale;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: RegisterScreen(
          onRegister: (_, _, _) async {},
          onGoogleSignIn: () async {},
          onSignIn: () {},
          onLocaleChanged: (locale) => selectedLocale = locale,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AuthLanguageSelector), findsOneWidget);
    expect(
      find.byKey(const ValueKey('register-language-selector')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('register-language-selector')));
    await tester.pumpAndSettle();

    expect(find.text('Bahasa Indonesia'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(selectedLocale, const Locale('en', 'US'));
  });
}
