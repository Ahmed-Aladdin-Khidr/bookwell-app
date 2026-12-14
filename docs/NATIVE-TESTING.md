# Native testing workflow

Use official Dart/Flutter VSCode debugging and bundled DevTools for layout/state inspection and breakpoints. Run focused widget tests before broad regressions. Existing integration_test journeys stay intact.

Patrol4.12.0 and CLI4.10.0 add native Android interaction support. First scope is Android only; iOS native Patrol runners are not configured yet. Android instrumentation uses the exact app package, PatrolJUnitRunner and AndroidX Orchestrator. Orchestrator clears test-package data: run only on the dedicated synthetic-data QA emulator, never a personal device or a live signed-in clinic installation. No Firebase or production API is initialized by the harness smoke test. Dev-only instrumentation is not added with releaseImplementation.

```
PATROL_ANALYTICS_ENABLED=false PATROL_NO_COMPLETION=1 patrol test --target patrol_test/harness_test.dart --device emulator-5556 --debug
```

Wait for exact emulator identity and package-service readiness first. The saved bounded owner runner in the personal operations repo supports --runner patrol on bookwell_android35_qa, binds evidence to clean source and stops only its own emulator. Generated test_bundle.dart and .patrol.env are ignored. Never put credentials in these files, Dart defines or recorded diagnostic bodies.

After first harness acceptance, add focused real permission-denial, notification tap/background/resume journeys using Patrol selectors. A smoke pass is not real authentication, push or clinic acceptance. Reuse test-without-building only with unchanged app/test/native sources. Debug emulator timing is diagnostic; physical-device profile measurements remain distinct.

Sources: https://patrol.leancode.co/documentation and https://patrol.leancode.co/documentation/compatibility-table and https://docs.flutter.dev/tools/devtools . Free core tooling only; no paid device service.
