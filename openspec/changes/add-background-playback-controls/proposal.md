## Why

On iOS, active audio currently stops when the app enters the background or the
device is locked, and users cannot control the mix from the lock screen,
Control Center, headset buttons, or equivalent Android system surfaces. A
long-form ambient multi-track player needs continuous mobile playback and
reliable system play/pause controls without requiring the app UI to remain
foregrounded.

## What Changes

- Keep an actively playing project audible when the iOS or Android app enters
  the background or the device is locked, subject to operating-system
  interruption and resource policies.
- Publish the current project mix as one system media session with truthful
  project-level metadata and aggregate playing/paused state.
- Map system, lock-screen, notification, and headset play/pause requests to the
  existing aggregate session commands so only the correct captured track set
  resumes.
- Preserve reliable internal mixing of all active project tracks, typed
  aggregate and interruption resume plans, the no-auto-resume-after-
  interruption rule, partial failure isolation, and independent per-track
  player ownership. Cross-application audio mixing is not a requirement.
- On iOS, use the non-mixable playback configuration required for reliable
  lock-screen and Control Center controls. Audio from other applications may
  be interrupted or replaced by platform audio-session behavior.
- Add capability reporting and structured failure behavior when background
  media controls are unavailable or media-session initialization fails.
- Add iOS and Android platform declarations required for background audio and
  system media controls, with physical-device acceptance coverage for iOS and
  an explicit unverified gate until Android hardware is available.
- Treat iOS as the immediate release-gating implementation target and Android
  as an implementation target whose device-specific acceptance result must not
  be claimed before execution.
- Do not add system previous/next, queue browsing, per-track remote controls,
  system seek/progress for tracks with independent timelines, automatic
  playback after an interruption, silent keep-alive audio, boot-time
  resurrection, CarPlay/Android Auto library browsing, network playback, or
  desktop media-center integration in this change.

## Capabilities

### New Capabilities

- `background-media-control`: Mobile background/lock-screen playback, one
  project-level system media session, aggregate remote play/pause semantics,
  capability/error reporting, and platform verification requirements.

### Modified Capabilities

None. The change delegates to the aggregate and interruption semantics already
defined by the active `mix-session-control` change without redefining them.

## Impact

- Affects application bootstrap and runtime ownership, mix-session
  orchestration adapters, platform capability reporting, structured errors,
  and tests.
- Affects iOS background-mode configuration and Android manifest/service,
  receiver, permission, notification, and activity configuration.
- Adds a background media-session dependency behind an application-owned
  boundary; concrete media-session and player plugin types remain outside
  domain and core application contracts.
- Requires regression checks for foreground controls, project switching,
  player disposal, checkpoints, audio-session interruptions, route loss,
  internal one/four/eight-track mixing, and related behavior.
- Does not change persistent project/media schemas or impose an architectural
  track-count limit.
- macOS, Windows, Linux, and Web retain their current foreground playback
  behavior and are regression-only for this change.
