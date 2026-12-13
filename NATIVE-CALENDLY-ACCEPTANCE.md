# Clinician Calendly settings

Independent Flutter feature, depending on SDK0.14 merge1df0d955 and API PR32, with the matching web settings delivered by bookwell-web PR28. No production account or integration flag is changed.

A generated Riverpod provider loads the typed connection through the shared Firebase-bound API client. Only practitioner/dentist clinic roles see the entry. English/Arabic native settings show status and the clinician's own provider identity, require separate version-bound disconnect confirmation, and discard/cancel work after identity/context changes. Return from an external browser refreshes status.

Consent uses the ordinary external browser at the fixed branded web app, never a WebView. The clinician signs into the same Bookwell account there, selects their clinic and completes the web consent flow, then returns to refresh native status. This is a browser handoff, not automatic native deep-link completion. Minimum identity scope does not share patient data or create calendar bookings. Navigation and operations emit categorical analytics through existing preference gates.

Validation so far: clean Flutter analysis; all141 tests passed, including three new widget journeys for explicit/cancel/versioned disconnect,320px Arabic at150% text and immediate hiding of provider details after identity revocation. One initial test harness failure used overlapping pump calls; corrected to a sequential signed-in-then-revoked stream, retaining the original assertions. Android debug build is running. iOS build/CI and emulator feature journeys remain required. No APK or iOS binary published from this branch, no real provider acceptance claimed.
