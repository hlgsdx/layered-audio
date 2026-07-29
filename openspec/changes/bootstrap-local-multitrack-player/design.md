## Context

This repository currently contains a healthy OpenSpec 1.6.0 structure, a newly
initialized local Git repository, and no Flutter application, baseline
capability specs, or existing application data. No remote or commit exists.
The local toolchain is Flutter 3.38.10 stable with Dart 3.10.9. The product is
`叠声` (`Layered Audio`), Dart package `layered_audio`, with bundle/application
id `io.github.hlgsdx.layeredaudio`.

The MVP SHALL function with one through eight project tracks. Four
simultaneously playing long-form compressed tracks are the primary performance
baseline; eight is not an architectural maximum, and this change does not
optimize for tens or hundreds of simultaneous players. iOS, macOS, and Windows
10/11 x64 are release-gating platforms.

The supplied mobile reference establishes hierarchy rather than pixel output:
project/aggregate status, a vertical set of independently controlled track
cards, an always-accessible aggregate control surface, and navigation. This
bootstrap change defines the cross-platform interaction and state-preservation
baseline at narrow and wide widths; it deliberately does not prescribe a
sidebar, desktop multi-region composition, or other final visual layout
strategy.

The architecture must tolerate small start-time differences. It must not imply
a shared sample clock, a common timeline, or a meaningful global position.
Concrete players, file permissions, codecs, and audio-session behavior vary by
platform, so application behavior must be expressed independently of plugin
types.

### Confirmed constraints

- Flutter is fixed to 3.38.10 and bundled Dart 3.10.9 with null safety and
  strict analysis.
- A project may contain one track; one logical `ProjectTrack` owns one
  independent runtime player.
- Imported native files are copied into application-managed storage.
- `MediaAsset` owns managed media identity and file metadata;
  `ProjectTrack` owns the association and per-project controls. An asset may be
  referenced by multiple project tracks.
- Removing a project track never directly deletes its managed asset or file.
  Only user-confirmed orphan cleanup may delete managed media after a fresh
  reference-count check.
- Critical project state is stored in Drift, not preferences.
- Master volume is applied per player as
  `masterVolume * trackVolume * muteFactor`.
- Aggregate pause and system interruption own separate typed resume plans;
  neither is represented by one `wasPlaying` boolean.
- Active project tracks mix concurrently within the application by default.
  Cross-application audio mixing is not guaranteed; iOS may use a non-mixable
  playback session to expose reliable Now Playing controls.
- System interruption never auto-resumes audio.
- A naturally completed track remains at its end and replays from zero only
  after an explicit play command.
- Domain and storage support multiple projects, while the MVP UI presents only
  the current project, creates a default project on first launch, and restores
  the most recently opened project later.
- Web is not a durable local-media MVP acceptance platform; capabilities are
  declared before use and any session-only playback is experimental.
- Windows 10 and Windows 11 x64 are the MVP Windows targets. ARM64 is deferred
  without being prevented by domain or application architecture.
- Background media-center integration and `audio_service` are separate future
  changes.

### Remaining implementation assumptions

- A new aggregate play command with no active resume plan starts every playable
  project track; aggregate play when a typed resume plan is active consumes
  only the highest-priority applicable plan described below.
- Foreground playback is the first release gate. Entering a non-interactive app
  lifecycle state checkpoints state and does not promise continued playback.
- Duplicate imports are allowed in the MVP and receive distinct managed asset
  identities; an inexpensive metadata match may warn the user but is not
  treated as proof of equality.
- MP3, M4A/AAC, WAV, and FLAC are attempted, but successful decoding remains
  subject to the selected platform backend and file encoding.

## Goals / Non-Goals

**Goals:**

- Establish a small feature-first Flutter architecture that keeps domain,
  orchestration, infrastructure, and presentation responsibilities clear.
- Specify durable project/media storage, transactional import, independent
  playback, aggregate state transitions, and deterministic recovery.
- Provide structured, isolated failures and deterministic disposal.
- Support one through eight project tracks and keep the four-long-track
  performance baseline responsive.
- Gate dependency adoption through SDK resolution, license review, and
  multi-player smoke tests on primary platforms.
- Define automated unit, controller, widget, persistence, and later integration
  verification.

**Non-Goals:**

- Sample-accurate synchronization, a master audio bus, PCM mixing, BPM sync,
  offsets, waveforms, editing, recording, or export.
- Network, HLS, embedded video, YouTube, yt-dlp, or live-stream playback.
- Background playback, lock-screen/system media controls, or `audio_service`.
- A single aggregate position or duration.
- Cross-device project sync, cloud storage, or a desktop reference-in-place
  import mode.
- A complete project browser, project search, duplication, archive, or batch
  deletion.
- Automatic scheduled media cleanup or a recoverable trash system.
- Ducking mode in the MVP.
- Durable Web managed-media copy or browser-restart file-permission recovery.
- Windows ARM64 validation in the MVP.
- Optimizing for tens or hundreds of simultaneous players.
- Final visual styling or pixel parity with the reference image.

## Decisions

### 1. Bootstrap and source layout

The repository has been initialized locally with Git. Its `.gitignore` excludes
Flutter/Dart output, IDE caches, signing material, private environment data,
runtime databases, and private imported/managed media without ignoring planned
redistributable test fixtures. No remote, commit, or global Git configuration
is part of this change.

After artifact approval, initialize a Flutter application for all six targets
with package name `layered_audio`, application id
`io.github.hlgsdx.layeredaudio`, localized Chinese display name `叠声`, and
English display name `Layered Audio`. Remove sample counter code, pin the SDK
expectation in project documentation, and enable strict analyzer modes
(`strict-casts`, `strict-inference`, and `strict-raw-types`). The project will
use the following initial structure:

```text
lib/
  app/
    app.dart
    bootstrap.dart
    routing/
    theme/
  core/
    errors/
    ids/
    lifecycle/
    logging/
  features/
    mix_session/
      domain/
      application/
      infrastructure/
      presentation/
        mobile/
        desktop/
        widgets/
    media_library/
      domain/
      application/
      infrastructure/
      presentation/
    settings/
      domain/
      application/
      infrastructure/
      presentation/
  shared/
    presentation/
test/
  unit/
  controllers/
  widgets/
  persistence/
integration_test/
test_assets/audio/
```

`domain/` contains immutable meaning and plugin-neutral contracts.
`application/` contains orchestration and lifecycle policy.
`infrastructure/` contains Drift, filesystem, file-selector, audio-session, and
player adapters. Presentation may vary by viewport without duplicating domain
behavior.

Alternative considered: a full Clean Architecture template with repositories,
DTOs, mappers, and use cases for every action. It was rejected because this
small local app would gain ceremony without meaningful isolation. Interfaces
are introduced only at I/O and backend boundaries.

### 2. Domain state is partitioned by lifetime

Persistent objects:

- `ProjectId`, `ProjectTrackId`, and `MediaAssetId`: validated opaque value
  types. `TrackId` in player-facing APIs means `ProjectTrackId`, never a media
  asset identity.
- `MixProject`: id, editable title, ordered project-track identities, project
  master volume, timestamps, and schema provenance.
- `MediaAsset`: id, managed locator, original file metadata, format hints,
  optional known duration, import timestamp, and cleanup lifecycle marker.
  It has no project id or per-project playback controls.
- `ProjectTrack`: id, project id, media asset id, display title, order, volume,
  mute, saved position, durable completion marker, and timestamps. Multiple
  project tracks may reference one media asset.
- `TrackSource`: a sealed source family resolved from a media asset. Only
  `LocalFileSource` is constructible in this change; future source shapes are
  named but not implemented.

Runtime objects:

- `PlayableSource`: the backend-ready, permission-resolved local source passed
  into a player.
- `TrackPlaybackSnapshot`: phase, `playRequested`, position, duration, buffered
  position where available, effective volume, and optional structured failure.
- `TrackPlaybackPhase`: `idle`, `loading`, `ready`, `buffering`, `playing`,
  `paused`, `completed`, `stopped`, `failed`, and `disposed`.
- `AggregateResumePlan`: immutable project-track id set captured by an explicit
  aggregate pause plus a monotonically increasing session epoch.
- `InterruptionResumePlan`: a separate immutable project-track id set captured
  when the system interrupts playback, plus interruption identity/epoch and an
  opt-out set. It is never merged into the aggregate plan implicitly.
- `TrackPlaybackIntent`: per-track user intent used to distinguish an explicit
  individual pause/stop from a pause caused by aggregate or interruption
  orchestration.
- `MixSessionState`: active project identity, master volume, runtime track
  summary, aggregate transport mode, both typed resume plans, interruption
  status, platform capabilities, and session-level failure.
- `MasterPlaybackState`: `idle`, `playing`, `mixed`, `pausedByMaster`,
  `pausedByInterruption`, `stopped`, and `degraded`. It is derived from track
  snapshots plus explicit orchestration state; it is not inferred by a Widget.

UI-only objects remain local to presentation: slider drag values, expansion,
selection, focus, scroll position, and presentation-only navigation visibility.

Alternative considered: serialize a single state graph containing player
instances and UI flags. It was rejected because player lifecycle, migrations,
and restoration would become unsafe and platform types would leak across all
layers.

### 3. Player boundary and lifecycle

The application depends on:

```text
TrackPlayer
  load(PlayableSource, initialPosition)
  play()
  pause()
  stop()
  seek(position)
  setVolume(value)
  snapshots
  dispose()

TrackPlayerFactory
  create(TrackId) -> TrackPlayer
```

Every `TrackController` owns exactly one `TrackPlayer` for a `ProjectTrack` and
all of its stream subscriptions. A `MixSessionController` owns the set of
track-controller subscriptions needed to keep active project players alive even
when a card is off-screen. Removing a project-track association,
closing/switching a project, provider disposal, or application shutdown cancels
subscriptions and disposes the player exactly once without deleting its
`MediaAsset`. Disposal is idempotent and commands after disposal return a
structured failure.

Track failure never calls stop on sibling players. Aggregate commands collect
per-track outcomes and expose partial success instead of failing fast.

Riverpod family providers isolate each track. UI reads use `select` or a
track-specific sampled snapshot; the session provider exposes only aggregate
fields. No Widget constructs an audio player.

Alternative considered: one playlist player. It cannot provide independent
position, seek, volume, and overlapping playback, so it does not satisfy the
domain.

### 4. Explicit aggregate and interruption state machines

The session controller owns `aggregateMode`, `AggregateResumePlan`,
`InterruptionResumePlan`, and per-track explicit user intent. The UI only sends
commands and renders the pause cause. A single `wasPlaying` boolean is
insufficient and prohibited.

| Current condition | Event or command | Transition and effect |
| --- | --- | --- |
| No active typed resume plan | `playAll` | Request play for every present playable non-failed project track. A completed track first seeks to zero. |
| Any active mix | `pauseAll` | Atomically capture ids whose snapshots are playing or buffering with `playRequested=true` into a new `AggregateResumePlan`, increment epoch, pause only those ids, and enter `pausedByMaster`. |
| `pausedByMaster` with no interruption plan | `playAll` | Consume the aggregate plan and request play only for ids still present, playable, and not explicitly opted out. |
| Any actively playing state | interruption begins | Independently capture the currently playing/play-requested-buffering ids into `InterruptionResumePlan`, pause only those ids, checkpoint, and enter `pausedByInterruption`. Do not overwrite an existing aggregate plan. |
| Interruption ends | system event | Keep all interrupted tracks paused, retain the interruption plan, and expose that playback awaits user action. Never emit audible playback automatically. |
| Active interruption plan | `playAll` | Consume only eligible ids from the interruption plan. If an aggregate plan also exists, preserve it for a later explicit aggregate play; do not merge the two sets. |
| Either typed plan active | individual `pause`, `stop`, or explicit “keep paused” | Remove that project-track id from every applicable active plan before issuing the command, even when the backend is already paused. |
| Either typed plan active | remove project track | Remove the id from both plans before disposing runtime resources and deleting only the project-track association. |
| Either typed plan active | add project track | Do not add the new id to a previously captured plan. |
| Either typed plan active | individual `play` | Play that track immediately, seeking to zero first if completed, and remove it from both plans to avoid a duplicate later intent. |
| Any state | `stopAll` | Stop every live player, reset successful positions to zero, clear both typed plans, and enter `stopped`. |
| Any state | a track command fails | Preserve sibling states, mark the failed track, and derive `mixed` or `degraded`; retain unrelated resume ids. |

The two-plan priority rule makes an interruption-resume click restore only the
tracks that were audible immediately before the interruption. Tracks already
paused by the user or by aggregate pause are never silently included. If an
older aggregate plan remains, a later explicit aggregate play is required to
consume it.

Commands are serialized by the session controller. Each asynchronous result is
applied only if its epoch still matches, preventing a slow pause/interruption
result from overwriting a newer play/stop decision.

The playing count is the number of snapshots in `playing`, plus buffering
snapshots whose `playRequested` is true. This count does not imply phase
alignment and works for a one-track project.

Alternative considered: reconstruct resume eligibility from card icons or one
`wasPlaying` flag. Both lose pause cause and pre-pause intent and race
asynchronous player streams.

### 5. Volume and progress behavior

`masterVolume` and `trackVolume` are clamped to `[0.0, 1.0]`.
`muteFactor` is either `0.0` or `1.0`. Each relevant change computes:

```text
effectiveVolume = masterVolume * trackVolume * muteFactor
```

and sends the result to that track's player. Master changes fan out to all live
players and return partial outcomes. UI slider motion may be coalesced to
roughly 50-100 ms for player updates; durable volume writes are debounced
separately (target 250-500 ms) and flushed on interaction end or lifecycle
checkpoint.

Native position events are mapped into controller snapshots, but presentation
samples at 250 ms by default (configurable within 200-500 ms). A seek slider
uses local drag state and commits one seek on release or an intentionally
throttled preview. No aggregate progress is produced.

Alternative considered: a platform master-bus API. The selected backends do not
offer a portable app-owned bus, and relying on one would violate replacement
and Web constraints.

### 5.1 Completion and replay semantics

A natural backend completion sets phase `completed`, retains the reported
position at the media duration, and records a durable completion marker at the
next semantic checkpoint. It never performs an automatic zero seek.

An individual play or aggregate/session resume that includes a completed track
must first await `seek(Duration.zero)`, clear the completion marker after the
seek succeeds, and then request play. If the zero seek fails, the track exposes
`AudioSeekFailed` and does not issue play. A user seek away from the end clears
the completed phase and marker. A restored project track whose saved completion
marker and current duration remain compatible is positioned at the end and
shown as completed without auto-playing.

### 6. Persistence model and checkpoint policy

Drift owns schema versioning, transactions, and typed queries. Initial tables:

- `projects`: id, title, master volume, created/updated/last-opened timestamps.
- `media_assets`: id, managed path or Web storage key, original name,
  extension, optional MIME type, byte size, optional original modified time,
  imported timestamp, optional known duration, and cleanup lifecycle marker.
- `project_tracks`: id, project id, media asset id, title, integer order, track
  volume, mute, saved position milliseconds, durable completion marker, and
  timestamps.
- `schema_metadata`: schema version, app version that performed migration, and
  migration timestamp.

Foreign keys protect project/project-track/media-asset relationships without
cascading project-track deletion into media-asset deletion. A media asset may
be referenced by project tracks in multiple projects. Reordering updates all
affected order values in one transaction. Durations and positions use integer
milliseconds and are range-checked on mapping.

On an empty database, application bootstrap creates one default project named
`Layered Audio` or its localized equivalent and marks it current. Later
launches open the project with the greatest committed `lastOpenedAt`. The
repository exposes multi-project operations and never encodes a singleton
project assumption, but the MVP presentation queries and edits only the current
project and does not expose a project browser.

Position checkpoint triggers are:

- an elapsed periodic checkpoint while any track plays (initial target 15
  seconds, batched per project);
- successful pause, stop, seek completion, or track removal;
- natural completion and replay-from-zero transition;
- app lifecycle transition away from interactive foreground;
- project switch and orderly disposal.

The latest sampled positions are written in one transaction. Database failure
does not stop audio; it surfaces a recoverability warning and retries at the
next checkpoint. The database is never written per position event.

Drift schema generation is justified because it provides compile-time column
and mapping checks plus migration tooling. Riverpod and domain models remain
hand-written to avoid broad generator coupling.

Alternative considered: `shared_preferences` or one JSON document. Both make
atomic reordering, migration, querying, and partial corruption recovery weaker.

### 7. Managed local-media import

`MediaImportService` coordinates a `LocalFilePicker`, `ManagedMediaStore`,
format policy, and project persistence:

1. Select one or more files without loading entire files into memory.
2. Validate extension, accessible length, and basic metadata.
3. Allocate a unique managed asset id and sanitized extension.
4. Stream-copy into a temporary file under the app media directory.
5. Close the stream and atomically rename within the same directory.
6. Insert a `MediaAsset` and its initial `ProjectTrack` association
   transactionally, or add a new association to an existing reusable asset.
7. Remove temporary/orphaned data on failure or startup recovery.
8. Ask the player adapter to load the managed copy and capture duration if the
   backend can parse it.

An extension allowlist is only a preflight hint. Actual decoder load determines
support, and errors retain platform diagnostics. Missing managed files are
reported and can be removed or re-imported. The original picker path or
security-scoped URL is metadata only after copying, so durable playback does
not depend on temporary grants.

Duplicates are allowed by default. Full-file hashing is not part of the MVP;
if later added, it must stream off the UI isolate. Large files are copied in
bounded chunks with progress/cancellation hooks and free-space failures.

Native platforms use application support/documents paths selected through a
path service. Web does not participate in durable managed-media acceptance.
An explicit `PlatformCapabilities` model declares, before the user starts an
operation, whether the platform supports durable managed import, session-only
file selection/playback, restart recovery, and the requested audio policy. Web
may implement session-only selection/playback behind an experimental label, but
it never promises durable long-audio copies or browser-restart permission
recovery and never changes native storage design.

Removing a track deletes only its `ProjectTrack` row and runtime controller.
It retains the `MediaAsset` row and managed copy even when the reference count
becomes zero. The MVP exposes a manual “clean unused media” operation:

1. Query assets with zero current `ProjectTrack` references across every stored
   project and show the proposed count/size to the user.
2. Require explicit confirmation; never run cleanup on a timer.
3. For each confirmed asset, serialize cleanup with project-track creation,
   re-query the reference count, and atomically mark the asset `deleting` only
   when the count is still zero.
4. Prevent new project-track references to an asset marked `deleting`.
5. Delete the managed file, then delete the asset row. If file or database
   deletion fails, retain a diagnostic/tombstone state for retry rather than
   claiming success.

This two-phase lifecycle prevents a stale candidate query from deleting an
asset that a project began using before confirmation. The MVP has neither
scheduled cleanup nor a recoverable trash.

Alternative considered: retain the picker path. It is not durable under iOS
and macOS sandbox/security-scoped access and may point at temporary data.

### 8. Structured failures

Application failures are immutable, user-messageable, and retain a diagnostic
cause/stack plus platform/backend code where available:

- `UnsupportedAudioFormat`
- `AudioFileMissing`
- `AudioLoadFailed`
- `AudioPlaybackFailed`
- `AudioSeekFailed`
- `FileImportFailed`
- `StorageUnavailable`
- `DatabaseFailure`
- `PermissionDenied`

Infrastructure adapters translate plugin/filesystem/database exceptions at
their boundary. Expected failures are returned in controller state; truly
unexpected programming errors are logged and exposed as a generic diagnostic
failure without being silently swallowed.

### 9. Audio-session and lifecycle policy

An `AudioPolicy` application value is mapped by `AudioSessionCoordinator`.
The MVP value is `applicationMixing`: allow all active project tracks to play
simultaneously within the application. Cross-application mixing is not a
guarantee. The architecture reserves a future `exclusive` value. Intentional
ducking is not an MVP mode.

Platform adapters must record the closest actual mapping and capability:

- iOS configures the playback category without `mixWithOthers` so the app can
  reliably appear in Now Playing and expose lock-screen/Control Center
  controls. The independent project players still mix within the app.
- macOS configures its shared/default playback path without requiring
  cross-application mixing.
- Android avoids an exclusive focus request and avoids intentional ducking;
  actual OEM/app interactions remain a platform validation item.
- Windows and Linux use the backend's shared/default audio path and do not
  request exclusive device access.
- Web behavior remains user-agent controlled and is reported as experimental,
  not equivalent evidence for native policy.

If a platform cannot exactly express this policy, its
`PlatformCapabilities.audioPolicyFidelity` declares the difference and the UI
or diagnostics expose it. No application/domain code imports
`audio_session` types.

Interruption handling delegates to the separate interruption state machine.
At interruption start it captures the currently audible set, pauses and
checkpoints it, and marks the UI pause cause. At interruption end it remains
paused. Only a later user aggregate-play command consumes eligible
`InterruptionResumePlan` ids. The default and only MVP auto-resume setting is
off; a future setting may offer auto-resume but must default to off.

Windows/Linux adapters expose only interruption/route events supported by
their backends. Background playback can later attach to the same controller
commands without replacing domain state.

### 10. Responsive presentation

Mobile keeps the reference hierarchy:

- current editable project title/settings entry and aggregate playing count;
- aggregate play/pause action;
- reorderable vertical track cards;
- each card shows artwork placeholder, order, title/format, independent
  progress/time, volume/mute, play/pause, errors, reload, and remove;
- a persistent aggregate bar exposes master volume, play/pause, and stop;
- navigation excludes misleading previous/next transport semantics.

The MVP has no project browser. Presentation surfaces display only the
automatically selected current project and allow renaming it. Search, copy,
archive, and batch delete are not present.

At narrow and wide widths, Presentation SHALL preserve pointer, keyboard,
focus, accessible reorder, filename overflow inspection, semantic
accessibility, and local rebuild boundaries. Resizing SHALL not recreate
players, reset tracks, or lose slider/session state, and essential controls
SHALL remain usable without overlap. The bootstrap deliberately leaves sidebar,
split-view, multi-region, card-density, and stretching policy to a later
Presentation change; width adaptation never branches business behavior.

Each track card subscribes only to its track's sampled presentation state.
Aggregate controls subscribe to aggregate fields only. Slider drag and card
expansion stay local.

When paused by system interruption, the primary surface shows a visible,
semantically labeled interruption status. A per-track “keep paused” action can
remove an interrupted track from recovery eligibility even though its backend
is already paused. Web shows declared experimental/unavailable badges before
file operations rather than reporting the limitation only after failure.

### 11. Dependency review and adoption gates

Reviewed on 2026-07-28 against Flutter 3.38.10 / Dart 3.10.9. “Constraint
compatible” means published minimum Dart constraints admit 3.10.9; it does not
claim a successful project build. No package is added until approval and
resolver/platform spikes.

| Package | Reviewed stable version | Published support/license | Decision |
| --- | --- | --- | --- |
| [`just_audio`](https://pub.dev/packages/just_audio) | 0.10.6, Dart >=3.6 | Android, iOS, macOS, Web; Apache-2.0. Desktop requires a federated implementation. Official docs demonstrate multiple players. | Preferred API/backend on iOS, macOS, and Android; optional session-only Web adapter is experimental. Wrap completely. Primary-platform one/four/eight-player spikes required. |
| [`just_audio_windows`](https://pub.dev/packages/just_audio_windows) | 0.2.3, Dart >=2.16 | Windows WinRT `MediaPlayer`; MIT. The package page does not by itself prove every CPU architecture. | First Windows candidate because it is native, small, and recently updated. Must pass Windows 10/11 x64 codec, one/four/eight-player, seek, volume, stop/dispose, and long-run gates. Do not claim ARM64. |
| [`just_audio_media_kit`](https://pub.dev/packages/just_audio_media_kit) | 2.1.0, Dart >=3.1 | Windows/Linux binding; Unlicense; transitive media_kit is MIT and native libraries have separate obligations. The uploader is unverified and the release is older; docs call out Linux allocator/memory considerations. Native library architecture support must be inventoried separately. | Linux candidate and Windows x64 fallback, not accepted until native-binary architecture/license inventory, packaging, and multi-instance soak tests pass. ARM64 remains a future gate. |
| [`flutter_riverpod`](https://pub.dev/packages/flutter_riverpod/versions) | 3.3.2, Dart >=3.7 | Android, iOS, Linux, macOS, Windows; MIT. Current 3.4.1 requires Dart 3.12. | Pin to a 3.3.x constraint compatible with Dart 3.10.9; no Riverpod code generation. |
| [`drift`](https://pub.dev/packages/drift) | 2.34.x, Dart >=3.10 for current line | All targets; MIT. | Select with matching `drift_flutter`/`drift_dev` after resolver proof; use generated typed schema and migration snapshots. |
| [`drift_flutter`](https://pub.dev/packages/drift_flutter/versions) | 0.3.1, Dart >=3.10 | All targets; MIT. Web needs `sqlite3.wasm` and a worker asset. | Preferred cross-platform opener; Web asset and persistence behavior are a separate gate. |
| [`drift_dev`](https://pub.dev/packages/drift_dev/versions) | 2.34.5, Dart >=3.10 | Generator; MIT. | Dev-only, version-aligned with Drift. |
| [`build_runner`](https://pub.dev/packages/build_runner/versions) | 2.15.1, Dart >=3.8 | Dart/Flutter build tool. Newer 2.15.2+ requires Dart 3.11. | Pin to the latest resolver-compatible line, currently 2.15.1, only for Drift. |
| [`path_provider`](https://pub.dev/packages/path_provider/versions) | 2.1.6, Dart >=3.10 | Android, iOS, Linux, macOS, Windows; BSD-3-Clause. | Preferred native app-directory locator; Web uses a separate store. |
| [`file_selector`](https://pub.dev/packages/file_selector/versions) | 1.1.0, Dart >=3.9 | All targets; BSD-3-Clause. | Preferred picker behind `LocalFilePicker`; platform sandbox behavior needs tests. |
| [`audio_session`](https://pub.dev/packages/audio_session/versions) | 0.2.4, Dart >=3.6 | Android, iOS, macOS, Web; MIT. | Use behind coordinator on supported platforms; do not make it a cross-platform domain contract. |

Known review findings:

- `just_audio` documents that macOS local decoding depends on a correct file
  extension, so managed copies preserve a validated extension.
- An open `just_audio` issue reports retained custom `StreamAudioSource`
  instances; the MVP uses file sources, not byte-stream sources, and still
  includes disposal/memory tests.
- `just_audio_media_kit` documents Linux allocator guidance related to memory;
  Linux soak testing and packaging remain explicit gates.
- Web codecs and durable file storage depend on browser capabilities. Web is
  never used as evidence for native compatibility and is not a durable-media
  acceptance platform.
- A package's Windows platform badge is not proof of x64 and ARM64 parity. MVP
  evidence is required on Windows 10/11 x64; ARM64 remains unclaimed.
- The package resolver, Xcode/CocoaPods, Windows CMake/MSVC, and Linux native
  dependencies have not yet been executed because no Flutter project or
  dependencies exist.

### 12. Test strategy

Unit tests cover effective-volume math, mute, separate aggregate/interruption
plan capture/consume/priority, aggregate-state derivation, plan cleanup,
completion replay, failure isolation, media/project-track mapping, reference
counts, capabilities, and persistence mapping.

Controller tests inject `FakeTrackPlayer` and fake clocks/stores to cover add,
remove, per-track play/pause/stop/seek/reload/completion, all aggregate and
interruption commands, master-volume fan-out, stale async epochs, runtime
errors, and exactly-once disposal.

Widget tests cover each track phase, mixed/degraded aggregate controls, master
volume accessibility, import/load errors, reorder behavior, slider-local state,
interruption status/opt-out, Web capability labels, current-project-only scope,
and mobile/desktop breakpoints. Rebuild-count instrumentation proves unrelated
cards do not rebuild on a track position tick.

Persistence tests use an in-memory Drift database plus migration schema
snapshots. Filesystem/import tests use a temporary managed store and bounded
streams, with shared-asset reference and confirmed cleanup races.

Integration tests use small redistributable fixtures only after dependency
approval. They exercise one, four, and eight concurrent players with short
fixtures, independent volume and seek, aggregate/interruption resume, completed
replay, shared-asset removal/cleanup, and restart recovery. Four long-duration
tracks remain the primary performance gate. Long-duration/manual performance
gates use locally generated or explicitly licensed files and record
platform/hardware/backend/architecture versions.

## Risks / Trade-offs

- **[Windows backend cannot sustain independent players or all target codecs]**
  → Run the Windows 10/11 x64 backend matrix before feature work; keep the
  interface neutral and switch to media_kit if WinRT fails acceptance. Do not
  claim ARM64.
- **[Native decoder limits cause one file/track to fail]** → Use structured
  per-track failures, preserve siblings, and test four-player scenarios on
  physical primary targets.
- **[Long files consume excessive memory or buffering]** → Use file paths and
  streaming decoders, never byte arrays; expose backend buffer configuration
  only inside adapters and run memory soaks.
- **[Asynchronous aggregate commands race user actions]** → Serialize commands,
  stamp operations with epochs, and ignore stale completions.
- **[Frequent position/volume updates cause jank or write amplification]** →
  Sample UI at 250 ms, isolate track subscriptions, debounce volumes, and batch
  15-second/lifecycle checkpoints.
- **[Sandbox-selected files become inaccessible]** → Copy during the active
  grant into managed storage and retain original metadata only for diagnosis.
- **[Copy succeeds but database write fails, or vice versa]** → Temporary names,
  atomic rename, transactions, compensating cleanup, and startup orphan scan.
- **[Web appears to support import but loses access after restart]** → Declare
  session-only/unsupported capabilities before selection, label the UI
  experimental, and make no durable-media promise.
- **[Cleanup deletes an asset referenced after the candidate list was shown]**
  → Serialize association creation with cleanup, re-check reference count,
  atomically mark deleting, and reject new references while deletion proceeds.
- **[Aggregate and interruption pause causes overwrite each other]** → Keep
  separate typed plans with priority rules, opt-outs, and epoch tests.
- **[Desktop native dependencies add license/packaging obligations]** → Produce
  a transitive license inventory before selecting/shipping media_kit native
  libraries.
- **[Foreground lifecycle policy surprises users]** → Checkpoint and avoid
  unprompted auto-resume; make background behavior a separately reviewed change.
- **[Initial change is broad]** → Implement in ordered, independently
  verifiable milestones; do not start later milestones while a primary-platform
  foundation gate is unresolved.

## Migration Plan

There is no existing application or user data to migrate. Apply after approval
in this order:

1. Create the Flutter scaffold and strict quality configuration.
2. Resolve/pin dependencies and record lockfile/license results.
3. Prove player and persistence backends on available targets.
4. Add domain/application behavior with fakes and unit tests.
5. Add Drift/import infrastructure and recovery tests.
6. Add playback/session adapters and controller tests.
7. Add responsive presentation.
8. Run primary-platform integration/performance gates.

Rollback before first release consists of reverting the change because there is
no production schema. Once schema v1 ships, future changes must use forward
Drift migrations and must not delete user media during rollback.

## Resolved Product Decisions

- Names and ids: `叠声`, `Layered Audio`, `layered_audio`,
  `io.github.hlgsdx.layeredaudio`.
- Media lifetime: `ProjectTrack` removal retains `MediaAsset`; only explicit
  confirmed orphan cleanup may delete managed media after revalidation.
- Audio policy: application-internal multi-track mixing, no intentional
  ducking mode, no automatic interruption resume, and no cross-application
  mixing guarantee.
- Interruptions: capture a distinct plan, pause, never auto-resume, and require
  user aggregate play.
- Completion: remain completed at the end; later play seeks to zero first.
- Project UI: one default/current project with rename and latest-project
  restore; multi-project storage/API stays extensible; browser is a later
  change.
- Web: core/basic UI/tests only as a guaranteed baseline; local file playback
  may be session-only experimental and has no durable/restart promise.
- Windows: Windows 10/11 x64 acceptance; ARM64 is deferred and unclaimed.
- Git: local repository and Flutter-oriented ignore rules, with no remote,
  commit, push, or global configuration change.

No unresolved product decision from the original list blocks artifact review.
Backend selection and platform-fidelity findings remain implementation evidence
gates rather than product questions.
