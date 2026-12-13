# Native notification inbox

This feature uses the separate Bookwell API and generated SDK 0.11.1. It is an in-app inbox, not an operating-system push notification release.

Signed-in, verified accounts can open their private updates from account, appointment, reception, availability and private queue headers. Public queue browsing does not initialize account/inbox access. The unread summary and inbox poll every 30 seconds while foregrounded; queues retain their 15-second cadence. Polling cancels on disposal/backgrounding, backs off after transient failures, and removes private data on permission denial.

Reading the list or opening an appointment never acknowledges an update. A deliberate “Mark as read” sends the generated confirmRead body and validates the returned notification ID/read timestamp before claiming success. Account identity or membership changes replace the inbox session. Current appointment details require a fresh patient request; only a 404 permits a staff lookup followed by fresh membership validation. A notification navigation hint is never authority.

EN/AR labels, RTL, local timestamp hints and narrow enlarged-text behavior are included. Analytics use fixed notification categories; private labels, appointment IDs, credentials and contact details are excluded. Turning analytics off while a read is pending suppresses its eventual telemetry without cancelling the user's product action.

## Verification

- `flutter analyze`
- `flutter test` (including `test/native_notifications_test.dart`)
- `dart run build_runner build`, twice with identical library-source hashes on the second run
- `node tools/brand/generate.mjs --check`
- `integration_test/native_notifications_test.dart` runs the same six interaction journeys on owned Android/iOS emulators using the personal workspace runner.

Emulator receipts and CI results must be recorded before merging. This feature does not enable public native download publication. Real Google-provider lifecycle acceptance, push channels and final deployed analytics gates remain separate release requirements.
