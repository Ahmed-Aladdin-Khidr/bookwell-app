# Native workspace introduction

An optional English/Arabic guide highlights the existing clinic browser, appointments entry, notification icon and profile form in the native account screen. Back/Next, Skip, Done and replay are available. It does not invoke booking or clinic actions and never grants permissions. Sign-out changes the guide host identity and removes the panel/highlights. A device-level version boolean records dismissal; no account identifier or clinic information is written to preferences.

The compact bottom panel scrolls at enlarged text sizes. Targets remain in the real screen; scrolling places a target near the top without animated motion. Tutorial telemetry uses fixed event/action/step categories through the existing opt-out-aware native collector. Analytics initialization failure does not prevent manual use. Keyboard Escape skips; dismissal restores focus to replay, and progress digits are isolated in RTL.

Verification commands:

- `flutter analyze --no-pub`
- `flutter test --no-pub`
- `dart run build_runner build` (must leave generated code unchanged)
- `node tools/brand/generate.mjs --check`
- `integration_test/native_workspace_guide_test.dart` on the owned Android and iPhone emulators via the workspace runner

The four guide-specific journeys cover highlight order and version-only storage, replay/skip, sign-out cleanup, and320px Arabic at125% text with delivery opt-out. Their fixture exercises the real guide host/target components; the full regression suite separately covers existing native auth/profile workflows. Emulator receipts and both CI builds remain merge gates. Physical-device, deployed authentication, final screenshot and public-release acceptance remain separate requirements.
