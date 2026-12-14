# Historical implementation snapshot — superseded14December2026

This is the pre-launch README preserved for technical history. Its prototype, disabled-production, pending-feature and old-domain statements are historical, not current setup or release status. Use the repository root README and current source/configuration.

# Bookwell app

Native Flutter Android/iOS client for the bilingual Bookwell clinic platform, built for all clinic specialties. The development app uses Flutter account and profile widgets with the shared Bookwell logo and calm healthcare theme. The public APK remains the last verified hybrid prototype; publication is held until the complete native workflows and per-platform analytics pass acceptance.

## Platform repositories

- [WordPress marketing](https://github.com/Ahmed-Aladdin-Khidr/bookwell)
- [React browser/PWA client](https://github.com/Ahmed-Aladdin-Khidr/bookwell-web)
- [Independent JavaScript API and D1](https://github.com/Ahmed-Aladdin-Khidr/bookwell-api)
- [Shared OpenAPI and generated clients](https://github.com/Ahmed-Aladdin-Khidr/bookwell-sdk)

Firebase provides Google and email/password identity, signup, verification and recovery. Verified users load and edit their name, optional phone and preferred language through the generated account API at `https://api.booking.aladdinpop.com/v1`. The SDK is pinned to reviewed commit `1fedee2f466a00e380f6b5e73dec5d3ab6290f1d`. Riverpod generates UID-scoped account/loading/error state; disposal cancels requests, and token reads verify the expected UID before and after refresh. Tokens do not follow redirects or leave the fixed HTTPS API origin. No profile values enter analytics or persistent client caches.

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

## Native engagement analytics

The development client sends bounded shared-contract screen, action, outcome and load/error categories to the public analytics endpoint. Native sessions are random, memory-only and rotate after30minutes of inactivity. Only the usage opt-out boolean persists. Usage privacy is available in the app header; preference read/write failures disable collection. Disabling collection clears queued events and invalidates in-flight action/load completions, including after re-enabling. Delivery failures are dropped without retries or payload logs. Public analytics never creates a Firebase guest identity or sends an account bearer token.

Authentication, profile saves, clinic creation, owner directory publication/withdrawal, invitation review/acceptance and staff management use fixed categories. No entered values, private identifiers, invitation links/tokens or raw errors are accepted by the instrumentation. Native publication tests exercise actual form actions and the privacy switch with synthetic transport. Local tests and synthetic collector receipts do not establish deployed per-platform analytics acceptance; Android/iOS runtime and end-to-end delivery gates remain required before publication.

## Clinic appointment availability

Native EN/AR availability uses the generated SDK0.6 client and UID/clinic-scoped Riverpod providers. Owners/clinicians can create explicitly approved public labels and clinic/video times, while receptionists read the schedule. Public browsing remains bearer-free. Patient booking is a separate feature, not implied by an available-time card.

Date/time pickers interpret the clinic IANA time zone using pinned timezone0.11.2 data, reject skipped clock times and require an explicit UTC offset when a time repeats. Uncertain saves retain a stable request identity; edits reset publication consent. Identity changes unmount private forms and cancel requests. No private profile names are copied into public labels.

`integration_test/native_availability_test.dart` exercises synthetic native pickers, save retry/idempotency, role boundaries, identity changes, Arabic enlarged text and actual form analytics opt-out on the owned Android/iOS emulators. These fixtures do not write production availability or prove real-account deployment acceptance.

## Native patient appointments

Patients can choose a published time, sign in with native account forms, and return directly to review that exact selection. Generated Riverpod state loads the public clinic/slot without a bearer and bootstraps a verified UID-scoped account. Contact-sharing consent starts unchecked and resets after name/phone edits. A random request identity survives uncertain booking responses; a cancelled replay is clearly labelled rather than presented as a fresh reservation.

My appointments retains durable history, pagination/retry and confirmation before cancellation. Pending requests cancel on disposal/identity changes. Appointment payloads derive their patient identity/status on the server. Native analytics use fixed booking/appointment categories only, including validation, failures, success and abandonment; opt-out invalidates pending completions. No appointment, contact or selected clinic/slot data is persisted in the client or collected in telemetry.

`integration_test/native_appointments_test.dart` repeats synthetic consent, exact public transport, uncertain retry, cancellation history, disposal, native sign-in return and analytics privacy journeys on owned Android/iOS runtimes. These do not create production bookings or establish final real-account/provider acceptance. Public native release stays disabled until the full product, migration and deployed analytics release gates pass.

## Native patient arrival

Eligible physical appointments offer an explicit arrival confirmation on the booked clinic's local calendar day. A request keeps the appointment booked until reception confirms check-in. Video, cancelled, already requested/checked-in and unassigned-clinician appointments do not offer physical arrival. Removed assignments show a handover/contact explanation. A changed or cancelled response is shown accurately and classified as a conflict rather than successful arrival.

The generated0.8 operation sends only confirmPresent=true, with the token bound to the expected UID. Dialog dismissal alone sends nothing; requests cancel on disposal and errors retain a retry path without raw provider details. Native action metrics exclude appointment/contact details and respect opt-out. `integration_test/native_arrival_test.dart` repeats six synthetic clinic-day, presence, retry, changed-state, Arabic enlarged-text, disposal and analytics journeys; real backend account activation and deployed analytics release gates remain separate.

## Native reception

Clinic staff can open a separate native schedule for a clinic-local day. Generated Riverpod state is scoped by verified UID, clinic, day, timezone and a private permission-cache namespace; that namespace is never submitted as server authority. Practitioners receive a read-only assigned schedule, receptionists/owners explicitly verify physical presence before confirming check-in, and patient memberships do not load staff contacts.

Day windows follow the shared pinned timezone database, including23/25-hour DST days and skipped calendar days. Pagination, retry, access-loss contact clearing and disposal cancellation remain explicit. Check-in feedback stays outside the scrolling schedule so it remains visible with enlarged text. Changed-state results are not labelled newly checked in. Native metrics use fixed categories only; patient contacts, IDs and raw errors are excluded and opt-out invalidates completions.

`integration_test/native_reception_test.dart` exercises seven synthetic role/presence/retry/cache/authorization/mobile/date-picker/disposal/analytics journeys on owned Android/iOS runtimes. Final provider identity/migration and deployed per-platform analytics gates remain before public release.

Native appointment analytics follow business state rather than HTTP success: active bookings count as booking success, physical arrival/check-in require the persisted timestamp, and cancellation succeeds only for a cancelled record. Changed or terminal replays report a conflict without patient data. A changed cancellation response preserves the current record and shows the changed-state message. Abort, privacy-epoch and opt-out handling remain in place. These source checks do not publish a replacement APK.

Video inbox kinds from shared contract0.13 use English/Arabic labels. A request update belongs to the assigned clinician; admission readiness belongs to the patient. Delivery does not acknowledge an update or start media. Existing current-appointment navigation reauthorizes access and keeps joining a separate explicit action. New native screen tests cover both kinds at mobile EN/AR widths, enlarged Arabic text, explicit read acknowledgement and privacy-safe analytics. This source support does not itself activate accounts, push delivery or on-demand calling.

Release publication requires successful Android and iOS checks for the current main commit. The pipeline checks main again after uploading and verifying draft assets; if main advanced during the build, those assets stay draft and cannot replace the public latest download. Public release remains disabled until the platform acceptance gates pass.
