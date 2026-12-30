// Mapping opsi dropdown UI → nilai untuk backend.
// Nilai 'None' bersifat opsional sehingga dikirim sebagai null (diabaikan).

String? mapStyleToBackend(String uiStyle) {
  final trimmed = uiStyle.trim();
  if (trimmed.isEmpty || trimmed.toLowerCase() == 'none') return null;
  switch (trimmed) {
    case 'Realistis':
      return 'Realistic';
    case 'Ilustrasi':
      return 'Illustration';
    case 'Minimalis':
      return 'Minimalist';
    case 'Cerah':
      return 'Vibrant';
    default:
      return trimmed;
  }
}

String? mapToneToBackend(String uiTone) {
  final trimmed = uiTone.trim();
  if (trimmed.isEmpty || trimmed.toLowerCase() == 'none') return null;
  switch (trimmed) {
    case 'Santai':
      return 'Casual';
    case 'Ceria':
      return 'Playful';
    default:
      return trimmed;
  }
}

String mapRotationToBackend(String uiRotation) {
  switch (uiRotation.trim().toLowerCase()) {
    case 'lanskap':
    case 'landscape':
      return 'Landscape';
    default:
      return 'Portrait';
  }
}
