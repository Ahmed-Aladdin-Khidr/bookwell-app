# Verified app downloads and website updates

The release workflow is deliberately disabled until BOOKWELL_PUBLIC_RELEASE_ENABLED is true. Enable it only after the WordPress clinic release and end-to-end acceptance checks are complete. A scaffold build is not a public product release.

Each successful main commit becomes eligible only after the exact commit's Android and iOS GitHub Actions checks pass. The workflow builds Android with the persistent Bookwell release key, verifies the actual package/version/minimum SDK and signing certificate, and produces release.json plus SHA256SUMS. The version code increases above the last published version.

Assets upload to a draft release first. The workflow downloads them again and checks the APK hash/metadata before publishing the complete release. Failed checks/builds/uploads leave the previous public release unchanged; a failed draft can be resumed. The public release.json is the website's app-download contract. It describes iPhone access as an installed web app, not a publicly installable native IPA.

Production needs encrypted ANDROID_KEYSTORE_BASE64 and ANDROID_KEYSTORE_PASSWORD in a production environment limited to protected main. The expected public certificate fingerprint is pinned in tools/make-release.py. Never commit the private key or password. SDK/dependency caches exclude signing material.

The source repository is currently public by Ahmed's instruction. Before making it private later, move public release artifacts/metadata to an accessible distribution channel and update the website contract; private GitHub release links do not provide anonymous public downloads. Existing public clones cannot be retracted.
