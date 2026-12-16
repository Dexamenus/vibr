# SociAI

Flutter prototype for the SociAI mobile designs. The app includes sign in and
sign up, brand setup, a home dashboard, a monthly/weekly content calendar, an
AI creation flow, post editing and details, comment classification, insights,
and settings.

## Run

```bash
flutter pub get
flutter run
```

Run the widget tests and static analysis with:

```bash
flutter test
flutter analyze
```

## Project structure

- `lib/core/` — app theme, content models, and in-memory demo state.
- `lib/features/` — authentication, onboarding, dashboard, scheduling,
  creation, comments, insights, settings, and post details.
- `lib/shared/widgets/` — reusable buttons, cards, form controls, status
  indicators, navigation, and generated artwork.

## Demo behavior

Content and preferences are stored in memory and reset when the app restarts.
The artwork is a local visual preview; email/password authentication, social
account linking, uploads, comment replies, analytics, and publishing are not
connected to external services.

## Google sign-in

The Google button sends the ID token to the capstone API at `POST /api/auth/google`.
The backend verifies it against `GOOGLE_CLIENT_ID` and returns the Vibr access
token, which the app stores using platform secure storage.

Configure Google OAuth clients before running:

- Set `GOOGLE_CLIENT_ID` in the backend `.env` to the Google **Web application**
  client ID. The backend Docker Compose service forwards this setting; restart
  the backend after changing it.
- Run the app with the same client ID as
  `--dart-define=GOOGLE_WEB_CLIENT_ID=<web-client-id>`.
- On Windows, run
  `powershell -NoProfile -ExecutionPolicy Bypass -File .\run_with_backend_env.ps1`.
  It reads that existing value from `..\Capstone-Framework\.env` and starts
  Flutter with the Compose API URL. The execution-policy override applies only
  to this PowerShell process.
  Override it with `-ApiBaseUrl http://10.0.2.2:3000/api` if running the API
  directly instead of through Docker Compose.
- Set `API_BASE_URL` to the API's reachable URL, including `/api`. The default
  `http://10.0.2.2:3000/api` targets a directly running API on the Android
  emulator. With the backend Docker Compose setup, use
  `--dart-define=API_BASE_URL=http://10.0.2.2/api` (Nginx exposes port 80).
  For a physical phone, replace `10.0.2.2` with the development machine's LAN
  IP and use the port exposed by the backend. Use HTTPS for production; HTTP
  cleartext is allowed only by the Android debug manifest.
- Register the Android package name (`com.example.vibr`) and its signing
  SHA-1 fingerprint as an Android OAuth client in Google Cloud.
- For iOS, pass the iOS OAuth client ID as
  `--dart-define=GOOGLE_CLIENT_ID=<ios-client-id>` and add its reversed client
  ID as a URL scheme in `ios/Runner/Info.plist` (`CFBundleURLTypes`).

Google sign-in automatically creates a backend account when the Google email
has not been registered. The email/password screens remain in demo mode.
