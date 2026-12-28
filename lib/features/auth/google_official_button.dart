// Conditional export: web dapat renderButton beneran, platform lain dapat stub.
export 'google_official_button_stub.dart'
    if (dart.library.html) 'google_official_button_web.dart';
