/// Which creation flow a form/result screen belongs to.
enum CreationMode {
  ai,
  canva;

  String get createTitle => switch (this) {
    CreationMode.ai => 'Buat Gambar dengan AI',
    CreationMode.canva => 'Buat dengan Canva',
  };

  /// Reference images are only sent to the AI image generator.
  bool get showsReference => this == CreationMode.ai;
}
