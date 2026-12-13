# Native video acceptance

Work in progress, not a public release. Android/iOS use native WebRTC; no video WebView.

## Implemented foundation

- SDK0.12.0 is pinned to merged8b5796439004f3685d3b95121c00c1c185542b2b.
- Private generated transport uses the existing UID-bound Firebase token reader, HTTPS-only API origin, no redirects and no-store requests.
- Request/admission/end require explicit consent payloads. UI must ask before invoking these methods.
- Gateway rejects wrong participants/session/epoch, unapproved relays or ICE servers, invalid admission and signal cursors/acknowledgements.
- Only authorized `video_not_requested` becomes empty; denied and revoked reads remain errors.
- Riverpod room status is UID-scoped, memory-only, foreground-only and disposed with its provider; constructing it acquires no media.
- Native WebRTC1.7.0 is locked. Android audio/network permissions added; existing Android/iOS camera/microphone declarations retained.

## Native peer engine implemented, injected tests passed

- Deliberate audio/camera acquisition, clinician offer/patient answer, serialized description-before-ICE and bounded queued ICE.
- Exact immutable message retry once, three-second signal reads, fifteen-second authorization watchdog, thirty-second connection timeout and five-second disconnect grace.
- Stop invalidates callbacks, cancels transport/timers, clears stream references and releases tracks/streams/peers, including late media or peer creation.
- Five injected peer tests plus five generated transport tests pass; Flutter analyzer is clean. These use synthetic native interfaces and do not prove native plugin/device behavior.

## Native UI implemented; focused widget checks passed

Patient appointments, server-authorized clinician reception and reauthorized notification details open the native EN/AR consultation screen. Request/admit/end and audio/camera join use explicit confirmations. Private renderers, mute/pause controls, account change and background cleanup are wired. Video navigation is mapped to a fixed analytics screen category.

Four widget checks prove initial auth resolution, request confirmation/cancellation, narrow Arabic account revocation, categorical cancellation/success events and pending opt-out suppression. Joined native lifecycle and renderer operation are not yet emulator verified. Join cancellation is also tracked; mute/camera control-specific analytics categories still need shared-contract follow-up.

## Acceptance still required

- Real native plugin peer/media operation and timeout acceptance on Android/iOS, including answer/remote rendering and expired sessions.
- Account changes, backgrounding and route disposal must stop media immediately and end a joined session best-effort.
- Source-bound EN/AR patient and assigned-clinician UI acceptance, confirmations, enlarged text and touch targets on Android/iOS.
- Categorical interaction/connection analytics with delivery-bound opt-out. No identifiers, SDP/ICE, contacts or raw errors in logs/analytics/offline stores.
- Android and iOS emulator journeys, builds and source-bound receipts; physical-device and cross-network acceptance remain separate and unproven.
- No reliability claim for direct-only restrictive networks; no automatic paid relay fallback.

The transport tests use synthetic fixtures only. They do not prove native camera, microphone or peer media operation.


## iOS Simulator audio investigation

The first source-bound iOS run4b90945 passed four screen/analytics journeys but aborted in AURemoteIO::Initialize /VoiceProcessingAudioUnit::Initialize /AudioDeviceIOS::InitRecording. Its failed receipt is retained. A simulator-only integration experiment initializes the plugin with bypassVoiceProcessing=true before any renderer/media work and records fixed stage labels. This does not change production settings or prove production echo processing or physical-device audio. Await the experiment's actual result before claiming simulator native audio acceptance.

## Media-control analytics follow-up

The merged shared SDK0.12.1 supplies fixed microphone mute/unmute and camera pause/resume categories; API0.12.1 is deployed. Native controls measure categorical outcomes, sanitize failures and preserve opt-out behavior. Six actual-screen widget journeys now include track control changes/event categories and background stop/one server end; injected renderer/peer factories keep those widget checks separate from native plugin media acceptance. Production defaults remain real native renderers and peers after explicit Join. Fixtures select the exercised Android/iOS platform and EN/AR language. Final received-event and new source-bound emulator evidence remain required; these widget batches are memory-only.

The expanded background widget journey initially stalled only in the live emulator binding because it awaited frame settling after pausing Flutter. The corrected fixture observes asynchronous cleanup with bounded runAsync, asserts tracks/renderers/server end while paused, then resumes before pumping frames. Production background behavior is unchanged. Preserve the initial failed runtime evidence; repeat source-bound acceptance before marking this follow-up ready.
