## Why

The repository needs a reviewable, testable foundation for a local-first
multi-track audio player before implementation begins. This change defines the
MVP contracts for project storage, managed-file import, independent playback,
mix-session orchestration, recovery, and responsive presentation across the
priority Flutter platforms.

## What Changes

- Bootstrap a Flutter 3.38.10 project with strict null safety and analyzer
  settings using the approved `layered_audio` and
  `io.github.hlgsdx.layeredaudio` identifiers, without coupling domain code to
  a concrete audio plugin.
- Add persistent multi-project storage while keeping the MVP UI focused on one
  automatically created/restored current project with editable name.
- Add managed local-file import with structured failures and original-file
  metadata, with `MediaAsset` lifetime independent from `ProjectTrack`.
- Add user-confirmed cleanup of unreferenced managed media without automatic
  scheduled cleanup or a recoverable trash system.
- Add one independently controlled player per track, including lifecycle,
  progress, volume, mute, seek, reload, completion replay, and failure
  isolation; support projects containing one through eight tracks without an
  architectural eight-track cap.
- Add mix-session orchestration for master volume, mixed track states, stop,
  pause-all, separately owned aggregate/interruption resume sets, and an
  application-internal multi-track mixing policy. Cross-application audio
  mixing is not a product guarantee.
- Add checkpointed playback persistence that does not write on every position
  event.
- Add cross-platform player presentation with layout-neutral narrow/wide
  usability and per-track high-frequency state subscriptions.
- Define implementation milestones and platform gates for iOS, macOS, and
  Windows 10/11 x64, while preserving best-effort paths for Linux and Android
  and an explicitly capability-gated experimental Web surface.
- Keep network media, exact synchronization, background media-center
  integration, real-time mixing, recording, and export outside this change.

## Capabilities

### New Capabilities

- `project-management`: Create the default project, edit/reorder/remove
  project-track associations, and restore the latest current project while
  retaining multi-project domain/storage support.
- `local-media-import`: Select and copy supported local audio into
  application-managed storage with durable `MediaAsset` metadata, safe
  reference counting, explicit capabilities, and user-confirmed orphan cleanup.
- `track-playback`: Load and independently control one runtime player per track
  behind plugin-neutral interfaces, including deterministic completed/replay
  behavior.
- `mix-session-control`: Orchestrate master volume and aggregate controls,
  application-internal mixing, and distinct
  user-aggregate/system-interruption pause/resume state-machine semantics.
- `playback-persistence`: Persist projects, media assets, project-track state,
  completion markers, and checkpointed positions, then restore the latest
  current project safely without auto-playing.
- `responsive-player-ui`: Present a cross-platform current-project player with
  layout-neutral wide-screen usability, isolated high-frequency track updates,
  current-project rename/manual cleanup, interruption status, explicit Web
  capabilities, and accessible aggregate controls.

### Modified Capabilities

None. The repository has no existing baseline capabilities.

## Impact

- Creates the initial Flutter application structure, feature boundaries,
  analyzer policy, database schema, platform configuration, and automated test
  suites when this change is approved and applied.
- Uses the display names `叠声` and `Layered Audio`, Dart package
  `layered_audio`, and bundle/application id
  `io.github.hlgsdx.layeredaudio`.
- The repository is locally initialized for Git with Flutter, credentials,
  runtime databases, private configuration, and imported-media exclusions; no
  remote or commit is created by this planning revision.
- Introduces reviewed candidates for Riverpod, Drift, local file selection,
  application storage, audio sessions, `just_audio`, and a Windows/Linux audio
  backend; exact dependency constraints remain gated by the implementation
  compatibility spike documented in `design.md`.
- Establishes persistent data and player abstraction contracts that future
  media sources or backends must preserve.
- Does not migrate existing application data or APIs because this repository
  contains no application implementation.
