# Shared Bookwell brand

The owned vector `assets/brand/bookwell.svg` is byte-identical to the reviewed WordPress Bookwell theme and React header source. Its provenance and SHA256 appear in `assets/brand/manifest.json`.

Regenerate with `npm ci --prefix tools/brand` then `node tools/brand/generate.mjs`. The pinned patched Sharp renderer produces Android legacy/adaptive launcher assets, native launch images, every iOS AppIcon catalog size and the Flutter header PNG. Android foreground uses the66dp safe artwork area inside108dp. iOS icon images are opaque.

`node tools/brand/generate.mjs --check` requires only Node24, validates source/output hashes and runs in Android/iOS CI. Intentional brand changes must update the reviewed shared vector, regenerate and review actual emulator launcher/header/splash rendering. Do not replace the mark independently on one platform. The shared `BookwellBrand` widget and `bookwellTheme()` own native header and calm control styling.

This is a brand feature, not approval to publish unfinished native workflows. The public release flag remains held until account/clinic/booking/video/analytics/tutorial acceptance passes.

Android12+ splash uses `drawable-v31/bookwell_splash_safe.xml`: a 288dp system viewport with a centered 128dp mark, safely inside the 192dp circular mask. Percentage insets add breathing room at each density. It reuses the canonical generated mark; launcher assets, legacy Android splash and iOS launch artwork keep their existing sources. Day/night API31 themes select the same safe wrapper. Verify the actual Android cold-start frame before release; source geometry alone is not device evidence. Reference: https://developer.android.com/develop/ui/views/launch/splash-screen#dimensions .
