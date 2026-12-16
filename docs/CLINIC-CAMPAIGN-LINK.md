# Direct clinic campaign links

The owner’s published-profile screen adds **Share your clinic → Copy clinic link**. It performs a fresh public-profile lookup and checks the current signed-in identity before copying. If the clinic is unpublished, paused, no longer visible or the identity changes while checking, no link is copied. This does not publish a post or send a message.

The destination uses the canonical public clinic slug, independent of private workspace/patient records:

- English: `https://app.bookwell.aladdinpop.com/app/clinics/{public-slug}/`
- Arabic: `https://app.bookwell.aladdinpop.com/ar/app/clinics/{public-slug}/`

The existing public profile and availability/booking flow handle the destination. This feature creates a usable base link; it does not add arbitrary UTM categories, claim campaign attribution or configure native verified app links. Those are separate features. Patient/appointment identifiers, contact values and credentials are never inserted into this URL.

Verification: strict slug tests, EN/AR destinations, fresh-visibility failure, identity change during lookup, clipboard output and existing publication regressions (14 checks); analyzer clean and Android debug build. Actual device clipboard/public-link handoff and signed release verification remain acceptance checks before advertising distribution. Local synthetic review captures are not device proof.
