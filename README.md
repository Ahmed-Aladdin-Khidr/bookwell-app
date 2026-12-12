# Bookwell app

> Native rewrite in progress: the development entry point now uses real Flutter account widgets, not a WebView. Google/email signup, verification, recovery and EN/AR are implemented in the native-auth feature. The signed-in clinic workspace is explicitly pending API integration. Existing public APK remains the last verified hybrid prototype; automatic publication is held until full native/analytics acceptance.


Bilingual Flutter Android/iOS client for [Bookwell](https://booking.aladdinpop.com/). WordPress marketing, clinic data and the authenticated REST API live in [the separate backend repository](https://github.com/Ahmed-Aladdin-Khidr/bookwell).

## Development

Flutter3.44.5. Run `flutter pub get --enforce-lockfile`, `flutter analyze`, `flutter test`, and `flutter build apk --debug`. Android and iOS CI live in this repository. Each feature has its own PR.

Release builds need BOOKWELL_KEYSTORE_FILE and BOOKWELL_KEYSTORE_PASSWORD in the process environment; they never use debug signing as a fallback. Never commit the keystore, credentials, local.properties or generated builds.

The client opens the private WordPress `/app/` or `/ar/app/` route. Native Google authentication uses a bridge restricted to the exact HTTPS app origin. WordPress supplies public Firebase identifiers and independently validates tokens and tenant permissions. Camera/microphone access requires the private consultation page and OS consent.

## Distribution

Public web/PWA is the universal free route. Android APK publication and automatic website release metadata are part of the release pipeline work, not established by a successful debug build. iOS simulator builds do not provide a publicly installable iPhone app; the free public iPhone route is the installed web app.

## Repository split

Extracted from `apps/bookwell` in the WordPress repository with `git subtree split`, preserving the app commits. The merged Android foundation is on main; the pending iOS feature is transferred as its own PR. The WordPress cleanup PR removes its old app directory and native workflows after this repository is established.
