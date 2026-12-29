// Conditional export: web impl kalau target web, mobile kalau bukan.
export 'web_platform_mobile.dart'
    if (dart.library.html) 'web_platform_web.dart';
