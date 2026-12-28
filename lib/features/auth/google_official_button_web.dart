import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

// Tombol resmi Google (iframe) yang nge-trigger OAuth popup. Di UI, kita render
// INVISIBLE lalu overlay di atas tombol custom Flutter — user lihat desain lama
// tapi click-nya ditangkap iframe ini → Google OAuth popup muncul.
Widget buildGoogleOfficialButton({double width = 300, double height = 48}) {
  return SizedBox(
    width: width,
    height: height,
    child: web.renderButton(
      configuration: web.GSIButtonConfiguration(
        text: web.GSIButtonText.continueWith,
        theme: web.GSIButtonTheme.filledBlack,
        size: web.GSIButtonSize.large,
        shape: web.GSIButtonShape.pill,
      ),
    ),
  );
}
