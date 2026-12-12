# Bookwell app

Native Flutter Android/iOS client for the bilingual Bookwell clinic platform, built for all clinic specialties. The development app uses Flutter account and profile widgets with the shared Bookwell logo and calm healthcare theme. The public APK remains the last verified hybrid prototype; publication is held until the complete native workflows and per-platform analytics pass acceptance.

## Platform repositories

- [WordPress marketing](https://github.com/Ahmed-Aladdin-Khidr/bookwell)
- [React browser/PWA client](https://github.com/Ahmed-Aladdin-Khidr/bookwell-web)
- [Independent JavaScript API and D1](https://github.com/Ahmed-Aladdin-Khidr/bookwell-api)
- [Shared OpenAPI and generated clients](https://github.com/Ahmed-Aladdin-Khidr/bookwell-sdk)

Firebase provides Google and email/password identity, signup, verification and recovery. Verified users load and edit their name, optional phone and preferred language through the generated account API at `https://api.booking.aladdinpop.com/v1`. The SDK is pinned to reviewed commit `fd8764d1a5c10bb67d673b96ebb7362c76e59966`. Riverpod generates UID-scoped account/loading/error state; disposal cancels requests, and token reads verify the expected UID before and after refresh. Tokens do not follow redirects or leave the fixed HTTPS API origin. No profile values enter analytics or persistent client caches.

Production account writes remain disabled pending migration and identity-liveness acceptance. Native clinic setup lists persisted memberships and creates private workspaces with server-owned practitioner ownership. Owner staff management and recipient invitation review/acceptance are implemented with identity-scoped native UI. Appointments, queue, consultations, tutorials and analytics acceptance remain unfinished. Legacy WebView code remains unused by the development entry point and is retained temporarily for the older prototype; it is not the intended native architecture.

## Development and verification

Use Flutter3.44.5. Run `flutter pub get --enforce-lockfile`, `dart run build_runner build`, `flutter analyze`, `flutter test`, and `node tools/brand/generate.mjs --check`. Android/iOS CI builds and verifies generated-source drift. Each feature has its own PR.

`integration_test/native_profile_test.dart` runs the synthetic account/profile wire and UI journeys on an Android emulator or iOS simulator, including Arabic saves, recovery from failed saves and narrow-screen enlarged text. It creates no real accounts, sends no emails and writes no production records. Emulator tests do not establish completed real-token backend acceptance.

Release builds require private `BOOKWELL_KEYSTORE_FILE` and `BOOKWELL_KEYSTORE_PASSWORD` environment values and never fall back to debug signing. Never commit keys, credentials, local.properties or generated builds.

## Free distribution

The web/PWA is the free public route, including iPhone installation. Android uses a signed APK download. Release automation updates shared website metadata only after a verified public release; builds alone do not establish availability. iOS simulator builds do not produce a publicly installable iPhone app.

The app repository was extracted using `git subtree split`, preserving its original history. WordPress marketing, React, Flutter, backend and contract now have independent feature/release histories.

Clinic creation retains a random stable requestId across uncertain network failures and creates a new intent only when name/timezone changes. Roles and ownership never come from submitted form fields. New clinics stay outside the public directory. `integration_test/native_clinic_test.dart` repeats the synthetic wire/UI setup and retry checks on Android/iOS runtimes.

## Public clinic discovery

Native EN/AR clinic browsing uses the shared public directory operations without Firebase guest sign-in or bearer tokens. Filters are collapsed initially; bounded server pages include previous/next navigation. Only owner-published profiles appear, and empty, unavailable and connection-error states are explicit. Public requests use the fixed HTTPS API origin, no redirects or persistent client cache; generated Riverpod providers cancel on disposal and failures require an explicit retry. New clinics remain private until their owner publishes a separate public profile. Owners can open separate native public-profile settings, preview details, save privately, publish with explicit fresh consent, or withdraw with confirmation. Account contacts/internal clinic names are never inherited into public fields. Server ownership remains authoritative.

`integration_test/native_directory_test.dart` repeats synthetic public browsing, filtering, pagination, failure/retry, withdrawn profile and320px Arabic enlarged-text checks on both owned runtimes. It does not publish clinics, create accounts or establish production release acceptance.

`integration_test/native_publication_test.dart` covers synthetic native owner publication/private drafts/withdrawal, error retry, identity-change cancellation, unverified identity denial and320px enlarged Arabic. Owner settings use generated UID/clinic-scoped Riverpod state; requests cancel and private drafts disappear if identity changes. Frontend field hints are advisory; the backend shared validator decides publication validity.
