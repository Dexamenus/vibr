import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibr/features/auth/auth_flow.dart';
import 'package:vibr/features/create/create_options.dart';
import 'package:vibr/features/create/create_with_ai_screen.dart';
import 'package:vibr/features/create/creation_form_controller.dart';
import 'package:vibr/features/create/creation_mode.dart';
import 'package:vibr/features/create/creation_result_screen.dart';
import 'package:vibr/features/generator/design_job.dart';
import 'package:vibr/features/generator/generator_repository.dart';
import 'package:vibr/features/generator/option_mapper.dart';

class _FakeGeneratorRepository extends GeneratorRepository {
  final uploadedReferences = <Uint8List>[];
  final savedToLibraryCalls = <({String jobId, String brandId})>[];
  String? lastStyle;
  String? lastTone;
  String? lastAspectRatio;
  String? lastOrientation;
  List<String>? lastReferences;

  @override
  Future<String> uploadReferenceImage(Uint8List bytes) async {
    uploadedReferences.add(bytes);
    return 'canva-ref-${uploadedReferences.length}';
  }

  @override
  Future<DesignJob> generate({
    required String prompt,
    String? preferredStyle,
    String? tone,
    String? orientation,
    String? aspectRatio,
    String? designType,
    String? targetAudience,
    String? brandKitId,
    List<String>? references,
  }) async {
    lastStyle = preferredStyle;
    lastTone = tone;
    lastAspectRatio = aspectRatio;
    lastOrientation = orientation;
    lastReferences = references;
    return const DesignJob(
      jobId: 'job-canva-1',
      status: DesignJobStatus.completed,
      editUrl: 'https://canva.com/design/1',
    );
  }

  @override
  Future<String> saveToLibrary({
    required String jobId,
    required String brandId,
  }) async {
    savedToLibraryCalls.add((jobId: jobId, brandId: brandId));
    return 'media-canva-1';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('CreateOptions contains all Lampiran styles, tones, and aspect ratios', () {
    expect(CreateOptions.styles, hasLength(27));
    expect(CreateOptions.styles.first, 'None');
    expect(CreateOptions.styles, containsAll(['Photo', 'Soft Focus', 'Oil Painting', '3D', 'Scrapbook']));

    expect(CreateOptions.tones, hasLength(21));
    expect(CreateOptions.tones.first, 'None');
    expect(CreateOptions.tones, containsAll(['Profesional', 'Casual', 'Melankolis', 'Mediatif']));

    expect(CreateOptions.aspectRatios, hasLength(11));
    expect(
      CreateOptions.aspectRatios.map((e) => e.value).toList(),
      ['1:1', '16:9', '5:4', '4:3', '3:2', '2:1', '9:16', '4:5', '3:4', '2:3', '1:2'],
    );
    expect(CreateOptions.orientationForRatio('16:9'), 'Landscape');
    expect(CreateOptions.orientationForRatio('9:16'), 'Portrait');

    expect(mapStyleToBackend('None'), isNull);
    expect(mapToneToBackend('None'), isNull);
    expect(mapStyleToBackend('Soft Focus'), 'Soft Focus');
    expect(mapToneToBackend('Nostalgik'), 'Nostalgik');
  });

  testWidgets(
    'Both AI Image and MCP Canva show dropdowns, add reference image, and Create Now button',
    (tester) async {
      for (final mode in CreationMode.values) {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('en', 'US'),
            supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: CreateWithAiScreen(key: ValueKey(mode), mode: mode),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Model'), findsNothing);
        expect(find.text('FLUX Schnell'), findsNothing);
        expect(find.byKey(const ValueKey('creation-style-dropdown')), findsOneWidget);
        expect(find.byKey(const ValueKey('creation-tone-dropdown')), findsOneWidget);
        expect(find.byKey(const ValueKey('creation-ratio-dropdown')), findsOneWidget);
        expect(find.byKey(const ValueKey('add-reference-image-button')), findsOneWidget);
        expect(find.text('Create Now'), findsOneWidget);
        expect(find.text('Create Image'), findsNothing);
        expect(find.text('Create image'), findsNothing);
      }
    },
  );

  testWidgets(
    'MCP Canva uploads reference image, omits None style/tone, auto-saves to library, and hides Save to Library button',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        AuthFlow.currentBrandIdPreferenceKey: 'brand-1',
      });

      final form = CreationFormController();
      addTearDown(form.dispose);
      form.promptController.text = 'Poster promo kopi kekinian';
      form.ratio = '16:9';
      // Valid 1x1 PNG bytes.
      form.addReferences([
        Uint8List.fromList([
          137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0,
          0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0, 31, 21, 196, 137, 0, 0, 0, 10, 73,
          68, 65, 84, 120, 156, 99, 0, 1, 0, 0, 5, 0, 1, 13, 10, 45, 180, 0,
          0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130,
        ]),
      ]);

      final fakeRepo = _FakeGeneratorRepository();

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('id', 'ID'),
          supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: CreationResultScreen(
            controller: form,
            mode: CreationMode.canva,
            generatorRepository: fakeRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Reference uploaded and forwarded to Canva generator.
      expect(fakeRepo.uploadedReferences, hasLength(1));
      expect(fakeRepo.lastReferences, ['canva-ref-1']);
      expect(fakeRepo.lastStyle, isNull);
      expect(fakeRepo.lastTone, isNull);
      expect(fakeRepo.lastAspectRatio, '16:9');
      expect(fakeRepo.lastOrientation, 'Landscape');

      // Auto-saved to library immediately on completion.
      expect(fakeRepo.savedToLibraryCalls, hasLength(1));
      expect(fakeRepo.savedToLibraryCalls.first.jobId, 'job-canva-1');
      expect(fakeRepo.savedToLibraryCalls.first.brandId, 'brand-1');

      // Manual "Simpan ke Library" button is gone.
      expect(find.text('Simpan ke Library'), findsNothing);
      expect(find.byKey(const ValueKey('regenerate-button')), findsOneWidget);
      expect(find.byKey(const ValueKey('download-result-button')), findsOneWidget);
    },
  );
}
