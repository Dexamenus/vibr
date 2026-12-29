// Web: popup browser. Android/iOS: tab browser di dalam aplikasi.
export 'oauth_popup_launcher_mobile.dart'
    if (dart.library.html) 'oauth_popup_launcher_web.dart';
