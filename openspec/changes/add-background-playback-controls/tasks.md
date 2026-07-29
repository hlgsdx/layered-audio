## 1. Dependency and Multi-Player Feasibility Gates

- [x] 1.1 With Flutter 3.38.10/Dart 3.10.9, resolve `audio_service 0.18.19` without changing other pinned dependencies unexpectedly; inventory its direct/transitive packages, SDK constraints, native platform support, licenses, binary/build impact, known target-SDK requirements, and any deviation from `design.md`.
- [ ] 1.2 Before production integration, build a disposable iOS `audio_service` plus existing `just_audio` harness that owns one, four, and eight independent local-file players while publishing one project media item; verify background/lock continuity, aggregate remote play/pause, one player per track, and exactly-once disposal on an available physical iPhone.
- [ ] 1.3 Run the analogous locally available Android harness/build or emulator spike for one, four, and eight players, foreground service/notification startup, remote play/pause, Activity detachment, and disposal; record Android physical-device behavior as unverified when no hardware is available.
- [ ] 1.4 Record the dependency/spike decision and observed device, OS, architecture, Flutter, Dart, plugin, fixture, codec, command, CPU, memory, and lifecycle evidence; if a gate fails, update and obtain approval for the proposal/design/spec/tasks before selecting a different package/version or implementing the feature.
- [ ] 1.5 Run `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, targeted harness tests, `flutter test`, locally available affected platform builds, and `openspec validate --all --strict --no-interactive`; record only commands that actually pass.

## 2. Plugin-Neutral Contracts, Capabilities, and Fakes

- [x] 2.1 Add immutable project-level media metadata/state values and a plugin-neutral `SystemMediaSession` boundary for initialize, bind/unbind, publish, and dispose without importing media-session or player plugin types into domain/application contracts.
- [x] 2.2 Extend platform capability reporting with background-playback and system-media-control availability/fidelity, including foreground-only desktop/Web values and implemented-but-unverified Android evidence status.
- [x] 2.3 Add structured `BackgroundMediaSessionUnavailable`, `BackgroundMediaSessionInitializationFailed`, and `BackgroundMediaCommandFailed` failures with non-sensitive platform/operation diagnostics and isolated fallback behavior.
- [x] 2.4 Implement deterministic fake system-media-session adapters that record bindings, generations, metadata, controls, state publications, remote commands, injected failures, subscriptions, and disposal counts.
- [x] 2.5 Add unit tests for contracts, capability defaults, failure translation, metadata privacy, unsupported control omission, and fake lifecycle, then run the required format, analyze, targeted tests, full `flutter test`, and strict OpenSpec validation checks.

## 3. Aggregate Remote Command and Projection Logic

- [x] 3.1 Implement an application coordinator that generation-binds exactly one active project/session, activates its media item only after first successful user playback, derives truthful aggregate playing/paused/degraded state, and clears it on explicit stop, project close/switch, no playable tracks, or shutdown.
- [x] 3.2 Map remote pause to serialized `pauseAll` and remote play to serialized `playAll`, preserving exact aggregate capture, interruption-plan priority, individually paused/opted-out tracks, completed-track replay rules, and deterministic partial-success results.
- [x] 3.3 Serialize remote commands with UI commands, interruption events, stop, and project switching; reject stale binding generations before dispatch and publication so project-A completions cannot mutate or represent project B.
- [x] 3.4 Publish one project-level item using stable project identity/title and optional audible-track count, with no managed locator, queue, per-track item, aggregate duration/position, previous/next, seek, skip, rewind, fast-forward, rating, or browse actions.
- [x] 3.5 Add controller tests for mixed-track remote pause/resume, no-plan play after prior activation, interruption-first user resume, per-track opt-out, partial player failure, stale async completion, stop/switch races, completed tracks, and one/four/eight-track projection.
- [x] 3.6 Run the required format, analyze, controller/unit tests, full `flutter test`, and strict OpenSpec validation checks for this milestone.

## 4. Audio Policy, Interruption Ownership, and Checkpoints

- [x] 4.1 Make `AudioSessionCoordinator` apply the final platform audio policy after background-media initialization; use iOS's non-mixable playback configuration for reliable Now Playing controls, preserve concurrent mixing among the app's own tracks, and do not require mixing with other applications.
- [x] 4.2 Configure or adapt each `just_audio` player so platform interruption and route events have exactly one application coordinator, and prove players/media handler cannot independently auto-resume or erase the captured audible set.
- [x] 4.3 Keep interruption begin/end separate from remote pause/play, ensure interruption end remains silent, and treat a later remote play as explicit user action using the existing typed-plan priority.
- [x] 4.4 Trigger one lifecycle checkpoint when leaving interactive foreground without pausing eligible audio; reuse existing coarse periodic and semantic hooks for remote pause/resume, interruption, completion, stop, switch, and disposal without adding per-position or per-media-publication writes.
- [ ] 4.5 Add audio-policy, duplicate-interruption prevention, no-auto-resume, route-loss, background checkpoint, failed-checkpoint retry, and database write-count tests, then run the required format, analyze, targeted/full tests, and strict OpenSpec validation checks.

## 5. Background Media Adapter and Runtime Ownership

- [x] 5.1 Implement the mobile `audio_service` adapter behind `SystemMediaSession`, initialize one handler at application bootstrap, expose play/pause only, broadcast project media/playback state, and translate plugin failures at the infrastructure boundary.
- [x] 5.2 Bind the handler to the existing `BootstrappedProject`/`MixSessionController` graph so background or Activity/Widget visibility never creates or disposes track players and no concrete player is created from a Widget.
- [ ] 5.3 Implement project-switch and shutdown ordering: block old remote commands, checkpoint, detach/unpublish, cancel subscriptions, dispose old players exactly once, bind a new generation, and clear system state before final database disposal.
- [ ] 5.4 Handle partial initialization and adapter loss by disposing partial handler resources, reporting unavailable/degraded capability, and preserving safe foreground playback with healthy per-track players.
- [x] 5.5 Add adapter/bootstrap tests for initialization order, single handler/player graphs, background retention, bind/unbind, project switch, stop, partial failure, app shutdown, repeated disposal, and no post-disposal mutations.
- [x] 5.6 Run the required format, analyze, adapter/bootstrap tests, full `flutter test`, locally available mobile builds, and strict OpenSpec validation checks.

## 6. iOS and Android Platform Configuration

- [x] 6.1 Add only `UIBackgroundModes/audio` to the iOS target, confirm the final bundle configuration and audio-session category/options, and add no background fetch, processing, location, or silent keep-alive behavior.
- [x] 6.2 Add Android wake-lock and applicable foreground-service media-playback permissions, the `audio_service` playback service, media-button receiver, exported/service-type attributes, and compatible Activity/Flutter-engine integration using the project application id and play/pause-only notification behavior.
- [ ] 6.3 Validate Android 12+ foreground-service start/restart and paused-service configuration without requesting a battery-optimization exemption, and document force-stop, reboot, task-removal, and long-idle boundaries without claiming unexecuted behavior.
- [x] 6.4 Run every locally available affected build: at minimum a no-codesign iOS build and Android build/merged-manifest inspection when those toolchains are available, plus desktop/Web regression builds affected by dependency registration; record unavailable builds as explicit gates.
- [x] 6.5 Run the required format, analyze, platform/configuration tests, full `flutter test`, and strict OpenSpec validation checks.

## 7. Automated Acceptance and Regression Coverage

- [ ] 7.1 Add integration coverage with redistributable local fixtures for one, four, and eight simultaneous players across foreground/background simulation, remote pause/resume, mixed individual pause, interruption priority, route loss, partial failure, completion, explicit stop, project switch, and disposal.
- [x] 7.2 Assert system projections contain project metadata only, advertise only play/pause, never publish aggregate progress/queue/file paths, and stay consistent with the actual aggregate state after partial commands.
- [ ] 7.3 Measure player creation/disposal/subscription counts, UI rebuild isolation, checkpoint/database write counts, and background command latency so the new service does not duplicate players, write position ticks, or broaden high-frequency rebuilds.
- [x] 7.4 Re-run existing foreground playback, import, persistence, aggregate/interruption, compact UI, and Web capability tests to prove unsupported platforms retain their current behavior.
- [x] 7.5 Run `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, all targeted tests, `flutter test`, every locally available affected platform build/integration test, and `openspec validate --all --strict --no-interactive`.

## 8. Physical Device Acceptance and Release Evidence

- [ ] 8.1 On a signed physical iPhone, execute and record one-, four-, and eight-track background/lock playback, Control Center and lock-screen play/pause, available wired/Bluetooth media buttons, reproducible interruption and silent end, route loss, internal one/four/eight-track mixing with the final iOS audio-session configuration, foreground return, explicit stop, project switch, and failure isolation.
- [ ] 8.2 Run the four-long-track iOS performance baseline for the approved duration and record device/OS/architecture, Flutter/Dart/plugin/backend/fixture versions, CPU, memory trend, battery/thermal observations, audible glitches, command latency, scroll/rebuild behavior, and database write counts.
- [ ] 8.3 When physical Android hardware is available, execute the corresponding one/four/eight-track, lock/background, notification, media-button, interruption, route-loss, internal multi-track mixing, task-lifecycle, service-restart, and long-run matrix with device/OEM/OS evidence; until then keep Android explicitly implemented but unverified and release-gated.
- [ ] 8.4 Update user/developer support documentation and platform capability evidence with only observed results, explicit unsupported/unverified boundaries, media metadata/privacy behavior, interruption no-auto-resume behavior, and Android/iOS operational differences.
- [ ] 8.5 Run the final required format, analyze, full test, strict OpenSpec validation, and all locally available affected platform build/integration commands; confirm every acceptance scenario and owned resource lifecycle passes before marking the change complete or requesting archival.
