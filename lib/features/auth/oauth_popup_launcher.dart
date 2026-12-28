// Conditional export: web implementation kalau target web, stub kalau bukan.
export 'oauth_popup_launcher_stub.dart'
    if (dart.library.html) 'oauth_popup_launcher_web.dart';
