# Native security and publication gates

Pinned, full-history, fully redacted Gitleaks scans run on every push/PR. Exact historical exceptions cover three owned Firebase public configuration identifiers (restrictions audit still pending) and five public CocoaPods specification checksums. Each exception is a commit/path/rule/line fingerprint; new introductions still fail. No generic path or rule exclusions.

CodeQL security-extended covers JavaScript/TypeScript and Python tooling. It does not claim Dart coverage; the Android/iOS workflows retain Flutter analysis and tests. High/critical/error-level SARIF findings block CI; malformed metadata fails closed and source snippets are not logged. Medium findings remain for review. Actions are immutable pins with minimal permissions.

A public APK requires android,ios,secret-scan and code-security to succeed on the exact current main commit, from GitHub Actions. Latest pending/failing checks supersede older successes. Security workflow completion retriggers eligibility so release ordering cannot miss the final green check. Existing signer/version/current-main checks remain; public release stays disabled until full acceptance. Native Firebase real-provider/push and simulator acceptance remain separate requirements.
