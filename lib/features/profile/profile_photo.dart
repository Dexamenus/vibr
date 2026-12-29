import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract final class ProfilePhotoStore {
  static const _preferenceKey = 'vibr.profile_photo_path';
  static const maxFileSizeBytes = 10 * 1024 * 1024;
  static final ValueNotifier<String?> photoPath = ValueNotifier(null);

  static Future<void> load() async {
    final preferences = await SharedPreferences.getInstance();
    final path = preferences.getString(_preferenceKey);
    if (path == null || !File(path).existsSync()) {
      photoPath.value = null;
      if (path != null) await preferences.remove(_preferenceKey);
      return;
    }
    photoPath.value = path;
  }

  static Future<String> save(XFile image) async {
    final source = File(image.path);
    final size = await source.length();
    if (size == 0) throw StateError('The selected image is empty.');
    if (size > maxFileSizeBytes) throw const ProfilePhotoTooLargeException();

    final directory = await getApplicationSupportDirectory();
    final name = image.name;
    final dot = name.lastIndexOf('.');
    final extension = dot > 0 ? name.substring(dot).toLowerCase() : '.jpg';
    final destination = File(
      '${directory.path}${Platform.pathSeparator}profile_photo$extension',
    );
    await source.copy(destination.path);

    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(_preferenceKey, destination.path);
    if (!saved) throw StateError('Could not save the selected profile photo.');

    photoPath.value = destination.path;
    return destination.path;
  }

  static Future<void> clear() async {
    final preferences = await SharedPreferences.getInstance();
    final path = preferences.getString(_preferenceKey);
    await preferences.remove(_preferenceKey);
    photoPath.value = null;
    if (path != null && File(path).existsSync()) await File(path).delete();
  }
}

class ProfilePhotoTooLargeException implements Exception {
  const ProfilePhotoTooLargeException();
}

// Maksimal 2 huruf: "Budi Santoso" -> BS, "anjay" -> AN.
String profileInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  if (parts.first.isEmpty) return '';
  final letters = parts.length > 1
      ? parts[0].characters.first + parts[1].characters.first
      : parts[0].characters.take(2).toString();
  return letters.toUpperCase();
}

class ProfileAvatar extends StatefulWidget {
  const ProfileAvatar({
    super.key,
    required this.initials,
    required this.radius,
  });

  final String initials;
  final double radius;

  @override
  State<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<ProfileAvatar> {
  @override
  void initState() {
    super.initState();
    unawaited(ProfilePhotoStore.load());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<String?>(
      valueListenable: ProfilePhotoStore.photoPath,
      builder: (context, path, _) {
        final file = path == null ? null : File(path);
        final hasPhoto = file?.existsSync() ?? false;
        return CircleAvatar(
          radius: widget.radius,
          backgroundColor: theme.colorScheme.surfaceContainerHighest,
          backgroundImage: hasPhoto ? FileImage(file!) : null,
          child: hasPhoto
              ? null
              : widget.initials.isEmpty
              ? Icon(
                  Icons.person_rounded,
                  size: widget.radius,
                  color: theme.colorScheme.onSurfaceVariant,
                )
              : Text(
                  widget.initials,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: widget.radius * 0.55,
                  ),
                ),
        );
      },
    );
  }
}
