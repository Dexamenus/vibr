/// Which creation flow a form/result screen belongs to.
enum CreationMode {
  ai,
  canva;

  String get createTitle => switch (this) {
    CreationMode.ai => 'Buat Gambar dengan AI',
    CreationMode.canva => 'Buat dengan Canva',
  };

  /// Kedua mode (AI Image Generator & MCP Canva) mendukung reference image.
  bool get showsReference => true;
}
