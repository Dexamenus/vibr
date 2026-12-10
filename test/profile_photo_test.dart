import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibr/features/profile/profile_photo.dart';

void main() {
  testWidgets('profile avatar restores the photo saved on this device', (
    tester,
  ) async {
    final photoPath = File('assets/img/logo.png').absolute.path;
    SharedPreferences.setMockInitialValues({
      'vibr.profile_photo_path': photoPath,
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ProfileAvatar(initials: 'FI', radius: 24)),
      ),
    );
    await tester.pumpAndSettle();

    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    final image = avatar.backgroundImage;
    expect(image, isA<FileImage>());
    if (image is FileImage) {
      expect(image.file.path, photoPath);
    }
    expect(tester.takeException(), isNull);
  });
}
