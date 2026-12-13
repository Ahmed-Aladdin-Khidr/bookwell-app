# Bookwell mobile app

Personal clean-room Flutter Android/iOS client. The original fictional studio WordPress project remains in Ahmed-Aladdin-Khidr/bookwell at booking.aladdinpop.com. Separate Bookwell marketing is planned at bookwell.aladdinpop.com; the web app uses app.bookwell.aladdinpop.com and the separate API is Ahmed-Aladdin-Khidr/bookwell-api at api.bookwell.aladdinpop.com. Keep each feature in a separate PR. Most visitors are mobile/LinkedIn users: preserve Bookwell branding, simple flows, EN/AR and RTL, touch targets and enlarged-text behavior.

Never commit signing keys, passwords, service-account credentials or build artifacts. Firebase client identifiers are public; verify tokens and clinic membership on the separate API server. No patient data/tokens in URLs, analytics, logs or offline caches. Google sign-in uses the native SDK; no Google OAuth inside WebView.

Use pinned Flutter3.44.5 and locked dependencies. Run flutter analyze and flutter test, plus the relevant Android or iOS build. Never accept licenses/terms for Ahmed. Free distribution only: website/PWA, signed Android APK; iOS simulator/development builds are not public IPA distribution. Keep actual release status honest. Publishing the app and updating website download metadata must follow successful release checks.
