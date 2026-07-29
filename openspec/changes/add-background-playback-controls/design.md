## Context

The current mobile implementation owns one `just_audio` player per
`ProjectTrack`, coordinates them through `MixSessionController`, and uses
`AudioSessionCoordinator` for interruptions and route loss. Players remain
alive at application-runtime scope rather than Widget scope, but iOS has no
`UIBackgroundModes/audio` declaration and the application publishes no system
media session. Physical iOS testing therefore shows that playback does not
survive backgrounding or device lock and no lock-screen/Control Center
transport is available. Android has not yet been exercised on hardware.

The existing aggregate state machine is the source of truth. It separately
tracks `AggregateResumePlan`, `InterruptionResumePlan`, and explicit per-track
intent; an interruption pauses the captured audible set and never
automatically resumes it. Persistence already samples player positions and
batches periodic, semantic, lifecycle, project-switch, and disposal
checkpoints. This change must extend those behaviors rather than introduce a
second player graph, media queue, common timeline, or persistence loop.

The immediate stakeholders are mobile users who expect long ambient mixes to
continue with the screen off, while release verification must distinguish the
tested iOS result from the still-unverified Android hardware result.

## Goals / Non-Goals

**Goals:**

- Continue an active one-to-eight-track mix on iOS and Android when the app is
  backgrounded or the device is locked, subject to genuine platform
  interruptions and resource termination.
- Advertise one truthful, project-level system media session and expose only
  aggregate play/pause.
- Route every remote command through the existing serialized session
  controller and preserve typed resume-plan semantics, partial failures, and
  single-track isolation.
- Keep all concrete background-media and player packages in infrastructure,
  retain exactly one player/controller per project track, and make runtime
  ownership independent of Widgets and Activity visibility.
- Preserve coarse checkpoint cadence and simultaneous mixing among the
  application's active project tracks. Cross-application audio mixing is not a
  requirement; iOS may use a non-mixable playback configuration so the system
  exposes reliable Now Playing controls.
- Add deterministic lifecycle, capability, error, automated-test, and physical
  device acceptance behavior.

**Non-Goals:**

- A queue or playlist interpretation of project tracks, previous/next,
  per-track system controls, or system seek/progress.
- A global mix position or duration; tracks keep independent timelines.
- Automatic resume after calls, alarms, route loss, Siri/Assistant takeover,
  or any other interruption.
- Silent keep-alive media, arbitrary background computation, launch at boot,
  process resurrection, or restoration that starts audible playback.
- CarPlay or Android Auto browsing, network media, media-library browsing,
  wearable-specific UI, or assistant search commands.
- macOS, Windows, Linux, or Web media-center integration.
- Moving player construction into a Widget, a global mutable player singleton,
  or a second player set owned by the media-session plugin.

## Decisions

### 1. Use an application-owned system media-session boundary

Add a plugin-neutral boundary, named here `SystemMediaSession`, with operations
to initialize, bind/unbind the active project session, publish an immutable
project-level media snapshot, and dispose. The binding accepts application
callbacks for aggregate play and pause plus a stream of aggregate snapshots;
it does not expose an `AudioHandler`, `MediaItem`, `PlaybackState`,
`MPRemoteCommandCenter`, Android service, or `just_audio` type.

The infrastructure implementation will use `audio_service` directly. The
candidate version is pinned to `0.18.19` after the Flutter 3.38.10 resolver
confirms it. Its published constraints are Dart `^3.6.0` and Flutter
`>=3.27.0`, it supports Android/iOS/macOS/Web, and it is MIT licensed; this
project uses only the iOS and Android implementations in this change. It
accepts the existing `audio_session 0.2.4` constraint.

`just_audio_background 0.0.1-beta.17` was rejected because its documented
simple case supports a single `AudioPlayer`; this application owns multiple
simultaneous players. A custom Swift/Kotlin media-session implementation was
rejected for the first iteration because it duplicates mature cross-platform
command, notification, and lifecycle plumbing. Reusing `audio_service`
directly permits multiple player instances while keeping their ownership in
the existing controller graph.

Adoption remains gated on dependency resolution, license inventory, an
iOS/Android multi-player spike, and disposal/engine-lifecycle tests. If
`0.18.19` fails a gate, the design and tasks must be revised and re-approved
rather than silently selecting another package or version.

### 2. Represent the mix as one media item, not a queue

The system sees one active media item for the current `MixProject`:

- stable id derived from `ProjectId`, without exposing managed file paths;
- title equal to the current project title;
- application/album label `叠声 / Layered Audio`;
- optional short subtitle such as the count of currently audible tracks;
- no duration, queue index, art URI requiring network access, or aggregate
  position.

The published transport state derives from `MixSessionState`: `playing=true`
when at least one track is playing or buffering with play requested; otherwise
it is paused/ready when the active binding has an eligible play action.
Degraded or mixed playback remains playing when at least one track is audible,
while diagnostics retain per-track failures. Only play and pause are
advertised. Previous, next, skip, seek, fast-forward, rewind, rating, and queue
browsing are disabled.

The system media item becomes active after the first successful user-initiated
aggregate or individual playback in the current project and stays available
while paused so the user can resume it. Explicit aggregate stop, active-project
closure/switch, orderly application shutdown, or loss of every playable track
clears the old item and disables stale controls. This avoids allowing a remote
play command to start a project that the user has never started.

Alternative considered: select one of the audible tracks as the system
"current item." It was rejected because the choice would be arbitrary, would
misrepresent the other simultaneous tracks, and would invite invalid
queue/progress semantics.

### 3. Remote play/pause are serialized aggregate user intents

The handler never calls an individual player. It delegates through one
generation-stamped active binding:

| Current state | Remote command | Application effect |
| --- | --- | --- |
| Any audible/mixed/degraded state | pause | Call `pauseAll`; atomically capture only playing or play-requested-buffering ids in a new `AggregateResumePlan`, pause those ids, and leave already individually paused tracks untouched. |
| `pausedByMaster` | play | Call `playAll`; consume the eligible aggregate plan and resume only its remaining ids. |
| `pausedByInterruption` | play | Treat the command as explicit user action; consume the eligible interruption plan first according to existing priority rules. |
| Ready/paused with no active typed plan, after media-session activation | play | Use existing `playAll` semantics for all present playable tracks. |
| Stopped, disposed, switching, or unbound | play/pause | Reject or ignore deterministically, publish a non-playing/idle state, and never address a stale session. |

All remote callbacks enter the same `_serialize`/epoch mechanism used by UI
commands. A binding generation is checked both before dispatch and before
publishing completion, so a slow command from project A cannot mutate or
re-publish project B after a switch. Per-track failures remain structured;
successful siblings continue, and the media session publishes the aggregate
result that actually follows.

System interruption and route-loss events remain distinct from remote pause.
They call `beginInterruption`, capture an `InterruptionResumePlan`, pause and
checkpoint the affected set, and remain silent after `endInterruption`. A
later remote play is a user command and may resume eligible interrupted
tracks. Player-level automatic interruption handling must be disabled or
otherwise proven not to race the coordinator, leaving exactly one application
owner for interruption capture.

### 4. Runtime ownership outlives the visible mobile UI

Application bootstrap creates the system media-session adapter once, before
configuring the final audio-session policy. `BootstrappedProject` (or a
successor application-runtime owner) binds the active project controller and
owns the binding subscription; Widgets only render and call application
commands. Backgrounding or locking does not dispose the runtime, players,
subscriptions, handler, timer, or database and does not create replacements.

Project switch uses this order:

1. mark the old binding as switching and reject new remote commands;
2. checkpoint the old project;
3. unpublish and detach the old system media item/subscription;
4. dispose every old track player exactly once;
5. open and bind the new project under a new generation;
6. publish the new project only after it becomes eligible under Decision 2.

Orderly shutdown detaches and clears system state before disposing players and
the database. Initialization failure disposes partially created
subscriptions/handlers and continues with a declared foreground-only
capability when safe. The handler is an app runtime service, not a mutable
global domain singleton.

On Android, `audio_service` supplies the service/engine integration that keeps
the handler reachable when the Activity is not visible. This change promises
background/lock playback, not survival after force-stop, OS process
termination, reboot, or an explicitly cleared task unless physical acceptance
records the exact behavior as an additional platform fact.

### 5. Preserve one audio-session policy owner

Initialize the media-session plugin first, then have
`AudioSessionCoordinator` apply the final application-owned audio policy so
another plugin cannot silently overwrite it. The policy guarantees that the
independent project players remain concurrently mixable within this
application; it does not promise that audio from another application will
continue at the same time.

On iOS, use the playback category without `mixWithOthers`. Physical testing
showed that the non-mixable configuration is required for reliable Now Playing,
lock-screen, and Control Center controls. The operating system may therefore
interrupt or replace another application's audio. Android uses its media/music
attributes and does not intentionally request ducking or exclusive focus where
the selected backend supports that distinction; any platform difference is
reported through `PlatformCapabilities` and device evidence rather than
claimed as exact cross-application mixing.

`AudioSessionCoordinator` remains the sole adapter for interruption,
becoming-noisy, and relevant route events. Individual `just_audio` players
must not each independently alter recovery state. Media-session initialization
does not change the rule that interruption end alone never issues play.

Alternative considered: allow each player and the background handler to
manage audio-session activation/interruption independently. It was rejected
because several listeners can pause before the aggregate controller captures
the audible set, overwrite global session configuration, or issue duplicate
resume commands.

### 6. Platform declarations are explicit and minimal

iOS adds `UIBackgroundModes` with only `audio`. No background fetch,
processing, location, or silent-audio entitlement is added. Lock-screen and
Control Center commands are provided by the media-session adapter, and final
acceptance uses a signed physical device because simulator background and
lock behavior is insufficient release evidence.

Android adds `WAKE_LOCK`, `FOREGROUND_SERVICE`, and
`FOREGROUND_SERVICE_MEDIA_PLAYBACK` where required by the target SDK; declares
the plugin playback service with `mediaPlayback`, media-button receiver, and
compatible Activity/Flutter-engine integration; and publishes one media-style
notification while the session is active. Notification actions remain
play/pause only. Android 12+ foreground-service restart restrictions and
paused-service behavior are recorded and tested; the app does not request a
battery-optimization exemption in this change.

Desktop and Web builds do not initialize the mobile adapter. Their capability
model reports this feature unavailable while their existing foreground audio
behavior remains unchanged.

### 7. Capability and failures are explicit

Extend platform capabilities with background playback and system media-control
support/fidelity fields. Initialization and command failures are translated at
the infrastructure boundary into structured failures such as
`BackgroundMediaSessionUnavailable`,
`BackgroundMediaSessionInitializationFailed`, or
`BackgroundMediaCommandFailed`, with operation, platform, and non-sensitive
diagnostic metadata.

An initialization failure must not crash project loading or dispose healthy
players; the project remains foreground-controllable and the capability is
marked unavailable/degraded. A remote command failure affects only its command
result and failing tracks. Unexpected plugin errors are logged and surfaced;
they are not swallowed.

### 8. Backgrounding checkpoints but does not amplify writes

The transition away from interactive foreground still triggers one lifecycle
checkpoint of the latest sampled positions, but it no longer implies pause or
runtime disposal while audio is active. The existing 15-second coarse
checkpoint, semantic command flushes, project-switch flush, and final flush
remain authoritative. System state projection is stream-based and never writes
the database for position events or media-session updates.

Remote pause, successful remote resume, interruption capture, completion, and
stop use the same semantic checkpoint hooks as equivalent in-app commands.
Media-session metadata and control state are transient and are not added to
Drift or preferences.

### 9. Verification is layered and evidence is platform-specific

Unit tests use a fake `SystemMediaSession` to cover binding generations,
metadata/state projection, unsupported actions, initialization failure, and
disposal. Controller tests cover remote pause/resume with mixed tracks,
interruption-plan priority, stale command completion, partial player failure,
and unchanged checkpoint cadence. Integration tests exercise one, four, and
eight players through foreground/background/lock transitions without adding
an eight-track architectural cap.

Physical iOS acceptance covers backgrounding, lock, Control Center, wired or
Bluetooth media buttons when available, calls/alarms or a reproducible
interruption, route loss, simultaneous internal one/four/eight-track mixing,
project switch, explicit stop, and a four-long-track run. Cross-application
audio behavior is recorded only as an observed platform consequence, not as a
capability requirement. The evidence records
device, OS, Flutter, Dart, plugin versions, fixture formats, duration, CPU,
memory trend, audible glitches, and observed state transitions.

Android receives the same implementation and automated coverage, plus
notification/service/foreground restrictions. Until a physical Android device
matrix is executed, Android is recorded as implemented but unverified and is
not reported as passing. Locally available affected platform builds run in
addition to format, analyze, test, and strict OpenSpec validation.

## Risks / Trade-offs

- **[A single system media item cannot expose independent track progress]** →
  Omit duration, progress, and seek rather than publish misleading values.
- **[Remote pause can race an interruption or project switch]** → Route both
  through the serialized controller, keep interruption and aggregate plans
  distinct, and reject stale binding generations.
- **[Multiple plugins can overwrite the shared audio-session configuration]**
  → Initialize plugins first, apply one final application-owned policy, disable
  duplicate player interruption handling, test simultaneous internal
  multi-track playback, and verify that the selected iOS configuration exposes
  Now Playing controls.
- **[Background service ownership can accidentally duplicate players]** →
  The handler delegates only to the existing controller graph; lifecycle tests
  assert one factory creation and exactly-once disposal per track.
- **[iOS may suspend or terminate idle background work]** → Promise only
  audible background playback, keep paused work bounded, and never use silent
  audio as a keep-alive.
- **[Android OEM and version behavior varies]** → Keep capability fidelity
  explicit, test target-SDK service rules, and retain a hardware verification
  gate instead of extrapolating from iOS or an emulator.
- **[Adding `audio_service` increases native lifecycle and dependency
  surface]** → Pin and inventory the version, isolate it behind one adapter,
  and require resolution, build, command, and soak gates before acceptance.
- **[A background checkpoint can fail while audio continues]** → Preserve the
  existing dirty batch, surface a structured persistence warning, and retry at
  the next checkpoint without stopping playback.

## Migration Plan

1. Add the plugin-neutral boundary, fakes, capabilities, and structured
   failures without enabling platform background declarations.
2. Resolve and pin `audio_service 0.18.19`, inventory its transitive packages
   and license, and run a disposable one/four/eight-player compatibility spike.
3. Implement the adapter, project binding generations, state projection, and
   final audio-session configuration behind mobile capability flags.
4. Add iOS and Android platform declarations and locally available builds.
5. Run automated regressions, then physical iOS acceptance and record Android
   as unverified until hardware evidence exists.
6. Enable the capability only on platforms that pass initialization and the
   applicable acceptance gate.

Rollback removes or disables the mobile adapter and platform declarations,
returns capability reporting to foreground-only, and leaves the existing
player/controller/persistence model intact. No database migration or persisted
data rollback is required.

## Open Questions

- Which physical Android OS versions and vendors will be available for the
  release-gating matrix remains unresolved; Android cannot be marked verified
  until that matrix is recorded.
- The exact Android behavior after task removal and long paused periods must be
  chosen from observed `audio_service 0.18.19` behavior and documented before
  Android acceptance; force-stop, reboot, and silent resurrection remain out of
  scope regardless.
