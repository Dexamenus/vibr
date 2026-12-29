// Mapping label Indonesia di UI → nilai enum yang dipakai backend. Backend
// DTO validator IsIn([...]) strict, jadi WAJIB match persis.

String mapStyleToBackend(String uiStyle) {
  switch (uiStyle) {
    case 'Realistis':
      return 'Realistic';
    case 'Ilustrasi':
      return 'Illustration';
    case 'Minimalis':
      return 'Minimal';
    case 'Cerah':
      return 'Vibrant';
    default:
      return 'Illustration';
  }
}

String mapToneToBackend(String uiTone) {
  switch (uiTone) {
    case 'Profesional':
      return 'Professional';
    case 'Santai':
      return 'Casual';
    case 'Ceria':
      return 'Playful';
    default:
      return 'Casual';
  }
}

String mapRotationToBackend(String uiRotation) {
  switch (uiRotation) {
    case 'Potret':
      return 'Portrait';
    case 'Lanskap':
      return 'Landscape';
    default:
      return 'Portrait';
  }
}
