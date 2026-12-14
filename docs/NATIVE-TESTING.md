# Native testing workflow

Use official Dart/Flutter VSCode debugging and bundled DevTools for layout/state inspection and breakpoints. Run focused widget tests before broad regressions. Existing integration_test journeys stay intact.

Patrol4.12.0 and CLI4.10.0 add native Android interaction support. First scope is Android only; iOS native Patrol runners are not configured yet. Android instrumentation uses the exact app package, PatrolJUnitRunner and AndroidX Orchestrator. Orchestrator clears test-package data: run only on the dedicated synthetic-data QA emulator, never a personal device or a live signed-in clinic installation. No Firebase or production API is initialized by the harness smoke test. Dev-only instrumentation is not added with releaseImplementation.

```
PATROL_ANALYTICS_ENABLED=false PATROL_NO_COMPLETION=1 patrol test --target patrol_test/harness_test.dart --device emulator-5556 --debug
```

Wait for exact emulator identity and package-service readiness first. The saved bounded owner runner in the personal operations repo supports --runner patrol on bookwell_android35_qa, binds evidence to clean source and stops only its own emulator. Generated test_bundle.dart and .patrol.env are ignored. Never put credentials in these files, Dart defines or recorded diagnostic bodies.

After first harness acceptance, add focused real permission-denial, notification tap/background/resume journeys using Patrol selectors. A smoke pass is not real authentication, push or clinic acceptance. Reuse test-without-building only with unchanged app/test/native sources. Debug emulator timing is diagnostic; physical-device profile measurements remain distinct.

Sources: https://patrol.leancode.co/documentation and https://patrol.leancode.co/documentation/compatibility-table and https://docs.flutter.dev/tools/devtools . Free core tooling only; no paid device service.

## First-run limitation (14 December 2026)

On Flutter 3.44.5, the first instrumentation build failed before running the harness: `compileFlutterBuildDebug` was missing while configuring `copyJniLibsflutterBuildDebug`. Upstream confirms this regression: https://github.com/flutter/flutter/issues/189049 . Keep this failure distinct from an app/test assertion failure. No successful Patrol acceptance is recorded yet. Investigate the upstream stable patch before retrying; do not silently edit the shared Flutter SDK.

The settings-level workaround requests `:app:assembleDebug` alongside the exact standalone `:app:assembleDebugAndroidTest` task only when Patrol sets `patrol-enabled=true`. Flutter's `shouldConfigureFlutterTask` otherwise omits compile tasks for that single instrumentation assemble. The shared SDK is unchanged; ordinary/release task lists are unchanged. Remove this workaround after adopting an upstream-fixed SDK and verifying the same native test.


## Account-bound push signals

`PushLifecycleSource` isolates the SDK's notification/rotation signals from message payloads. The production source still uses Firebase SDK delivery and current Firebase user identity. Riverpod listeners re-check that identity before refreshing or navigating, cancel subscriptions on disposal, and ignore late initial-notification futures. Rotation calls the existing serialized controller, which requires retained opt-in and never requests permission automatically.

`test/native_push_lifecycle_test.dart` drives these application boundaries with controlled signals, including identity changes, disposal and late completion. It does not prove OS notification tray taps, background delivery or physical-device behavior. Reuse the separately saved real Android FCM and EN/AR Web Push provider receipts; finish OS/authenticated lifecycle acceptance with the owned emulator before merging the native push release.


The optional `patrol_test/notification_lifecycle_test.dart` uses the real Android Firebase Messaging SDK, native notification shade/tap controls and the production lifecycle coordinator. Its actor and registration backend are synthetic; its local TLS bridge pins one ephemeral certificate and sends only generic alerts to the owned emulator. No Firebase user is created. The bridge must keep provider credentials and tokens in memory, expire within20minutes and remove its temporary config on cleanup. Record this as OS delivery/tap/coordinator acceptance, not a complete authenticated clinic journey. iOS Podfile.lock includes the already-pinned Patrol plugin required by simulator builds.
