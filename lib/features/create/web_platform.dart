// Conditional export: web impl kalau target web, stub kalau bukan.
export 'web_platform_stub.dart'
    if (dart.library.html) 'web_platform_web.dart';
