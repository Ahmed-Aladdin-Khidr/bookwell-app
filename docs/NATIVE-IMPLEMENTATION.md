# Native Flutter implementation

Ahmed clarified on 12 December 2026 that the mobile application must have its own Flutter screens. A WebView shell is not the requested final implementation. The currently published 0.1.0 APK is hybrid and must not be described as the finished native app.

WordPress continues to provide marketing, the browser/PWA interface, authenticated clinic REST API and MySQL storage. Flutter uses Firebase Authentication directly and renders its own account, clinic, booking, queue and consultation interfaces. Both clients use the same server-enforced roles and records.

Implement and review separately: native API/data foundation; native account/verification/recovery/profile flow; clinic setup and staff invitations; appointments/check-in/live queue; native WebRTC consultations; analytics/localization/accessibility and emulator acceptance. Preserve the existing public website and last verified download while these features are being completed. Do not publish a launch post or update the GitHub profile to claim a finished native app until the actual native release is verified.

The SDK/Riverpod foundation pins bookwell-sdk commit16e788425c6546929c142ddee58d23fcd4607b4b. Generated asynchronous account providers expose typed loading/error/data; transport denies foreign origins, userinfo, nonstandard ports and redirects before reading a token. API production deployment and native screens remain pending. React, backend and SDK each have their own repositories; the eventual shared backend is independent Node-compatible JavaScript/D1, superseding the older PHP backend plan above. Automatic APK publication is held during this transition; retain the last verified download without claiming native completion.
