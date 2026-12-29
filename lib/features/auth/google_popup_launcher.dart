// Conditional export: launcher web beneran kalau compile ke web, stub kalau
// bukan.
export 'google_popup_launcher_stub.dart'
    if (dart.library.html) 'google_popup_launcher_web.dart';
