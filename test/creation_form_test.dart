import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vibr/features/create/create_with_ai_screen.dart';
import 'package:vibr/features/create/creation_mode.dart';

void main() {
  testWidgets('form Buat Gambar tidak punya pilihan Model', (tester) async {
    for (final mode in CreationMode.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: CreateWithAiScreen(key: ValueKey(mode), mode: mode),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Model'), findsNothing);
      expect(find.text('FLUX Schnell'), findsNothing);
    }
  });
}
