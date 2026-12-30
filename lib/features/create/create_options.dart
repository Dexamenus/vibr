class AspectRatioOption {
  const AspectRatioOption({required this.value, required this.label});

  final String value;
  final String label;
}

abstract final class CreateOptions {
  static const noneOption = 'None';

  static const styles = [
    noneOption,
    'Photo',
    'Filmic',
    'Minimalist',
    'Moody',
    'Neon',
    'Vibrant',
    'Soft Focus',
    'Anime',
    'Oil Painting',
    'Dreamy',
    '3D',
    'Playful',
    'Gradient',
    'Stained Glass',
    'Doodle',
    'Sketch',
    'Monoline',
    'Line Art',
    'Geometric',
    'Pixel Art',
    'Hand Drawn',
    'Cartoon',
    'Chibi',
    'Comics',
    'Water Color',
    'Scrapbook',
  ];

  static const tones = [
    noneOption,
    'Profesional',
    'Casual',
    'Playful',
    'Tegas',
    'Melankolis',
    'Sarkastik',
    'Eksklusif',
    'Edgy',
    'Nostalgik',
    'Misterius',
    'Teknis',
    'Dramatis',
    'Puitis',
    'Absurd',
    'Personal',
    'Akademis',
    'Provokatif',
    'Dokumenter',
    'Empatis',
    'Mediatif',
  ];

  static const aspectRatios = [
    AspectRatioOption(value: '1:1', label: '1:1 Square'),
    AspectRatioOption(value: '16:9', label: '16:9 Landscape'),
    AspectRatioOption(value: '5:4', label: '5:4 Landscape, for prints'),
    AspectRatioOption(value: '4:3', label: '4:3 Classic Landscape'),
    AspectRatioOption(value: '3:2', label: '3:2 Landscape'),
    AspectRatioOption(value: '2:1', label: '2:1 Landscape'),
    AspectRatioOption(
      value: '9:16',
      label: '9:16 Portrait for stories and reels',
    ),
    AspectRatioOption(value: '4:5', label: '4:5 Portrait, for social post'),
    AspectRatioOption(value: '3:4', label: '3:4 Classic portrait'),
    AspectRatioOption(
      value: '2:3',
      label: '2:3 Portrait, for stories and reels',
    ),
    AspectRatioOption(
      value: '1:2',
      label: '1:2 Portrait, for stories and reels',
    ),
  ];

  static const defaultStyle = noneOption;
  static const defaultTone = noneOption;
  static const defaultRatio = '1:1';
  static const defaultRotation = 'Potret';

  static String orientationForRatio(String ratio) {
    final parts = ratio.split(':');
    if (parts.length != 2) return 'Portrait';
    final width = int.tryParse(parts[0]) ?? 1;
    final height = int.tryParse(parts[1]) ?? 1;
    return width > height ? 'Landscape' : 'Portrait';
  }

  static double aspectOf(String ratio) {
    final parts = ratio.split(':');
    if (parts.length != 2) return 1;
    final width = double.tryParse(parts[0]) ?? 1;
    final height = double.tryParse(parts[1]) ?? 1;
    if (height <= 0) return 1;
    return width / height;
  }
}
