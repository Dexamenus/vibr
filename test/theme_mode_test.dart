import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibr/app.dart';
import 'package:vibr/core/state/app_controller.dart';
import 'package:vibr/core/theme/app_theme.dart';
import 'package:vibr/features/auth/login_screen.dart';
import 'package:vibr/features/canva/canva_connect_dialog.dart';
import 'package:vibr/features/canva/canva_connection.dart';
import 'package:vibr/features/canva/canva_status_dialog.dart';
import 'package:vibr/features/create/create_with_ai_screen.dart';
import 'package:vibr/features/create/creation_form_controller.dart';
import 'package:vibr/features/create/creation_result_screen.dart';
import 'package:vibr/features/profile/edit_profile/edit_profile_screen.dart';
import 'package:vibr/features/profile/connection/connections_screen.dart';
import 'package:vibr/features/profile/profile_repository.dart';
import 'package:vibr/features/remove_background/remove_background_screen.dart';

class _FakeProfileRepository extends ProfileRepository {
  @override
  Future<UserProfile> updateName(String name) async =>
      UserProfile(name: name, email: 'b@vibr.id');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('English is the default language', (tester) async {
    SharedPreferences.setMockInitialValues({'vibr.brand_setup_complete': true});

    await tester.pumpWidget(const VibrApp());
    await tester.pumpAndSettle();

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.system,
    );
    expect(
      Localizations.localeOf(tester.element(find.text('Home'))).languageCode,
      'en',
    );
  });

  testWidgets('login uses light theme colors', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LoginScreen(
          onSignIn: (_, _) async {},
          onGoogleSignIn: () async {},
          onRegister: () {},
          onLocaleChanged: (_) {},
        ),
      ),
    );

    final theme = Theme.of(tester.element(find.text('Welcome back')));
    final emailField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const ValueKey('login-email-field')),
        matching: find.byType(TextField),
      ),
    );
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      theme.scaffoldBackgroundColor,
    );
    expect(emailField.style?.color, theme.textTheme.bodyLarge?.color);
    expect(emailField.decoration?.fillColor, theme.colorScheme.surface);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Google sign-in button calls the authentication flow', (
    tester,
  ) async {
    var signInRequested = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LoginScreen(
          onSignIn: (_, _) async {},
          onGoogleSignIn: () async {
            signInRequested = true;
          },
          onRegister: () {},
          onLocaleChanged: (_) {},
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('login-google')));
    await tester.pumpAndSettle();

    expect(signInRequested, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('remove background and image creation follow the light theme', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.light,
        home: const RemoveBackgroundScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final theme = AppTheme.light;
    final uploadLabel = tester.widget<Text>(find.text('Unggah gambar'));
    expect(uploadLabel.style?.color, theme.colorScheme.onSurface);
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      theme.scaffoldBackgroundColor,
    );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.light,
        home: const CreateWithAiScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final imageCreationTitle = tester.widget<Text>(
      find.text('Buat Gambar dengan AI'),
    );
    expect(imageCreationTitle.style?.color, theme.textTheme.titleLarge?.color);
    final promptLabel = tester.widget<Text>(find.text('Prompt kamu'));
    expect(promptLabel.style?.color, theme.colorScheme.onSurface);

    final form = CreationFormController();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.light,
        home: CreationResultScreen(controller: form),
      ),
    );
    await tester.pump();

    expect(
      tester.widget<Text>(find.text('Lagi mewujudkan idemu...')).style?.color,
      theme.colorScheme.onSurface,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    form.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Canva connection dialog uses light-theme colors', (
    tester,
  ) async {
    final connection = CanvaConnection();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-canva-connect'),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => CanvaConnectDialog(connection: connection),
              ),
              child: const Text('Open Canva'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('open-canva-connect')));
    await tester.pumpAndSettle();

    final theme = AppTheme.light;
    final panel = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('canva-dialog-panel')),
    );
    expect(
      (panel.decoration as BoxDecoration).color,
      theme.colorScheme.surface,
    );
    expect(
      tester.widget<Text>(find.text('Hubungkan Canva')).style?.color,
      const Color(0xFF14131A),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    connection.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Instagram and Facebook connection dialogs follow light theme', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.light,
        home: const ConnectionsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final theme = AppTheme.light;
    await tester.tap(find.byKey(const ValueKey('instagram-connection-action')));
    await tester.pumpAndSettle();
    var panel = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('instagram-dialog-panel')),
    );
    expect(
      (panel.decoration as BoxDecoration).color,
      theme.colorScheme.surface,
    );
    await tester.tap(find.byKey(const ValueKey('instagram-status-connect')));
    await tester.pumpAndSettle();
    panel = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('instagram-dialog-panel')),
    );
    expect(
      (panel.decoration as BoxDecoration).color,
      theme.colorScheme.surface,
    );
    await tester.tap(find.byKey(const ValueKey('instagram-dialog-close')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('facebook-connection-action')));
    await tester.pumpAndSettle();
    panel = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('facebook-dialog-panel')),
    );
    expect(
      (panel.decoration as BoxDecoration).color,
      theme.colorScheme.surface,
    );
    await tester.tap(find.byKey(const ValueKey('facebook-status-connect')));
    await tester.pumpAndSettle();
    panel = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey('facebook-dialog-panel')),
    );
    expect(
      (panel.decoration as BoxDecoration).color,
      theme.colorScheme.surface,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  testWidgets('login language selector updates and persists language', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'vibr.onboarding_complete': true});

    await tester.pumpWidget(const VibrApp());
    await tester.pumpAndSettle();

    expect(find.text('Welcome back'), findsOneWidget);
    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bahasa Indonesia'));
    await tester.pumpAndSettle();

    expect(find.text('Selamat datang kembali'), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getString('vibr.language'),
      'id',
    );
  });

  testWidgets('English language is used across the main application screens', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'vibr.brand_setup_complete': true,
      'vibr.language': 'en',
    });

    await tester.pumpWidget(const VibrApp());
    await tester.pumpAndSettle();
    expect(find.text('Engagement rate'), findsOneWidget);
    expect(find.text('New comments'), findsOneWidget);

    await tester.tap(find.text('Schedule'));
    await tester.pumpAndSettle();
    expect(find.text('Schedule'), findsWidgets);

    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('New Schedule'), findsOneWidget);
    expect(find.text('Content type'), findsOneWidget);
    expect(find.text('Generate caption'), findsOneWidget);

    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();
    expect(find.text('Content performance'), findsOneWidget);
    await tester.tap(find.text('Comments').first);
    await tester.pumpAndSettle();
    expect(find.text("Today's Comments"), findsOneWidget);
    expect(find.text('Recent comments'), findsOneWidget);
    expect(
      find.text('Could you share a carousel tutorial for this design?'),
      findsOneWidget,
    );

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Social accounts'), findsOneWidget);
  });

  testWidgets('edit profile uses light theme colors', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: EditProfileScreen(
          controller: AppController()
            ..updateUser(const UserProfile(name: 'Budi', email: 'b@vibr.id')),
        ),
      ),
    );

    final theme = Theme.of(tester.element(find.text('Budi').first));
    final name = tester.widget<Text>(find.text('Budi').first);
    expect(theme.brightness, Brightness.light);
    expect(name.style?.color, isNot(Colors.white));
    expect(
      tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
      theme.scaffoldBackgroundColor,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile save feedback appears at the top of the screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => EditProfileScreen(
                    controller: AppController()
                      ..updateUser(
                        const UserProfile(name: 'Budi', email: 'b@vibr.id'),
                      ),
                    repository: _FakeProfileRepository(),
                  ),
                ),
              ),
              child: const Text('Open profile editor'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open profile editor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    final toast = find.text('Profile changes saved');
    expect(toast, findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    final position = tester.widget<Positioned>(
      find.ancestor(of: toast, matching: find.byType(Positioned)).first,
    );
    expect(position.top, lessThan(100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('light appearance updates and persists across app launches', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'vibr.brand_setup_complete': true});

    await tester.pumpWidget(const VibrApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-name')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Appearance'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Preview'),
      300,
      scrollable: find.byType(Scrollable).last,
    );

    expect(
      Theme.of(tester.element(find.text('Preview'))).brightness,
      Brightness.light,
    );
    expect(
      (await SharedPreferences.getInstance()).getString('vibr.theme_mode'),
      'light',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const VibrApp());
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('Home'))).brightness,
      Brightness.light,
    );
  });

  testWidgets('language changes on the Appearance page update selection', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'vibr.brand_setup_complete': true,
      'vibr.language': 'id',
    });

    await tester.pumpWidget(const VibrApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Tampilan'));
    await tester.tap(find.text('Tampilan'));
    await tester.pumpAndSettle();

    final dropdown = find.byKey(const ValueKey('appearance-language-dropdown'));
    await tester.ensureVisible(dropdown);
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inggris').last);
    await tester.pumpAndSettle();

    expect(find.text('Appearance'), findsOneWidget);
    expect(
      tester.widget<DropdownButton<Locale>>(dropdown).value,
      const Locale('en', 'US'),
    );
    expect(
      (await SharedPreferences.getInstance()).getString('vibr.language'),
      'en',
    );
  });

  testWidgets('new schedule form and date picker use light theme colors', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'vibr.brand_setup_complete': true,
      'vibr.theme_mode': 'light',
      'vibr.language': 'id',
    });

    await tester.pumpWidget(const VibrApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buat'));
    await tester.pumpAndSettle();

    final theme = Theme.of(tester.element(find.text('Jadwal Baru')));
    final captionField = tester.widget<TextField>(
      find.byKey(const ValueKey('caption-field')),
    );
    expect(captionField.style?.color, isNot(Colors.white));
    expect(captionField.decoration?.fillColor, theme.colorScheme.surface);

    await tester.ensureVisible(
      find.byKey(const ValueKey('open-date-time-picker')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-date-time-picker')));
    await tester.pumpAndSettle();
    final datePicker = tester.widget<Dialog>(find.byType(Dialog));
    expect(datePicker.backgroundColor, theme.colorScheme.surface);
    expect(
      tester.widget<Text>(find.text('Tanggal & waktu').last).style?.color,
      isNot(Colors.white),
    );
    expect(tester.takeException(), isNull);
  });
}
