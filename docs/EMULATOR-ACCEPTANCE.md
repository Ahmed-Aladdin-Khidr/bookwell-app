# Native emulator acceptance

Use the installed Android pixel_dev emulator and iPhone17Pro simulator sequentially on the 8GB development Mac. Run the native shell against the real HTTPS clinic app:

```
flutter test integration_test/clinic_shell_test.dart -d DEVICE_ID --timeout 180s
```

The integration test uses the public WebView controller API, with no production test hooks or authentication bypass. It requires live sign-in readiness (native Firebase configuration completed), email/password controls, no private Clarity/GTM scripts, no horizontal overflow, native Arabic switching, RTL and the recovery form. It enters no credentials, sends no mail and creates no accounts. It is a client UI acceptance check; it does not prove a completed native Google/email login, reset-email delivery or camera/microphone hardware behavior.

12 December 2026 evidence: iOS simulator test passed; analysis and all seven unit/widget tests passed. Android signed release6178d26 was installed and verified manually through saved ADB scripts for English/Arabic, offline fallback and retry recovery. The Android test emulator was restored online and stopped afterward. The career operations repo retains private screenshots and the reusable `tools/mobile/android-ui-check.py` runner.

Native builds remain separate from distribution: public iOS access is the installed web app; simulator builds are not public IPA/App Store/TestFlight releases. Android APK installation depends on the device's installation and developer-verification requirements. The web app remains the universal free access route.
