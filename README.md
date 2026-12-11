# Bookwell app

Flutter client for the Bookwell WordPress clinic platform. Android and the shared bilingual client live here; iOS configuration follows in a separate feature PR. Public marketing stays in WordPress. The private app route is /app/ or /ar/app/.

Run `flutter pub get`, `flutter analyze`, `flutter test`, and `flutter build apk --debug`. Release builds require BOOKWELL_KEYSTORE_FILE and BOOKWELL_KEYSTORE_PASSWORD in the build process environment. Never commit signing keys, credentials, local.properties, or build artifacts. Release configuration does not fall back to a debug key.

Google authentication uses the native SDK and a bridge restricted to the exact HTTPS private app routes. The WordPress app supplies public Firebase client identifiers; the server must verify tokens and tenant permissions independently. Do not pass tokens in URLs or use Google OAuth inside the embedded browser.

Camera and microphone are requested only when the private consultation page requests them. Server Permissions-Policy must allow media only for the same-origin app. No background notification, native publication, or complete clinic release is implied by this client foundation.

Validated locally: Flutter analysis and five tests; signed Android release APK built and verified. Physical-device and end-to-end clinic sign-in checks remain required before release. `permission_handler`12.0.3 is pinned for the current Android SDK35+ toolchain.
