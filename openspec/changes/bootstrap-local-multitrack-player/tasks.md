## 1. Approval, identifiers, and Flutter foundation

- [x] 1.1 Record explicit user approval of proposal, design, tasks, and all six spec deltas before changing application code.
- [x] 1.2 Initialize the local Git repository and add Flutter-oriented ignore rules for build/IDE output, signing credentials, private environment data, runtime databases, and private imported/managed media; do not add a remote, commit, push, or modify global Git configuration.
- [x] 1.3 Create the Flutter 3.38.10 scaffold for iOS, macOS, Windows, Linux, Android, and Web with Dart package `layered_audio`, bundle/application id `io.github.hlgsdx.layeredaudio`, Chinese display name `叠声`, and English display name `Layered Audio`; remove sample counter behavior and add the approved feature-first directories.
- [x] 1.4 Configure the Dart SDK constraint for bundled Dart 3.10.x, strict null-safe analyzer modes, justified lints, and test/integration-test folders without relaxing SDK diagnostics.
- [x] 1.5 Add a small toolchain/version document and CI matrix that treats iOS, macOS, and Windows 10/11 x64 as release-gating targets, explicitly defers Windows ARM64, and treats other platforms according to their declared capabilities.
- [x] 1.6 Run `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, `flutter test`, and `openspec validate --all --strict --no-interactive`.
- [x] 1.7 Acceptance: a clean generated app with the approved localized identities and no sample business feature builds and tests on the locally available host target, strict analysis has zero warnings, and no audio/database business implementation exists yet.

## 2. Dependency resolution, licenses, and backend gates

- [x] 2.1 Use the Flutter 3.38.10 resolver to pin compatible stable versions of `flutter_riverpod`, `just_audio`, Drift packages, `path_provider`, `file_selector`, `audio_session`, and only the minimum supporting packages; retain the lockfile in project changes and record deviations from `design.md`.
- [x] 2.2 Pin a Dart-3.10-compatible `build_runner` and aligned `drift`/`drift_dev` versions; prove deterministic Drift generation on a minimal schema fixture.
- [x] 2.3 Produce a transitive dependency and license inventory, including native Windows/Linux media libraries, and block any dependency whose redistribution obligations are unacceptable or unclear.
- [x] 2.4 Build a disposable `TrackPlayer` compatibility harness using local licensed MP3, M4A/AAC, WAV, and FLAC fixtures for one, four, and eight players; do not leak plugin types into the application contracts.
- [ ] 2.5 On iOS and macOS, verify one, four, and eight `just_audio` players can load, play, pause, seek, change volume, stop, and dispose independently; use four long tracks for the primary performance baseline and record device/simulator, OS, plugin, and fixture results.
- [ ] 2.6 On Windows 10 and Windows 11 x64 target hardware, evaluate `just_audio_windows` first against the same one/four/eight-player functional matrix and four-long-track run; select it only if codec, architecture, and lifecycle gates pass.
- [ ] 2.7 If the WinRT candidate fails, evaluate `just_audio_media_kit` on Windows x64, including native architecture support, packaging, memory, binary size, and license gates; document the selected Windows backend, rejected alternative, and unverified ARM64 status.
- [ ] 2.8 On Linux, evaluate `just_audio_media_kit`, native packaging dependencies, allocator guidance, four-player behavior, and long-run memory; capability-gate Linux if the result is not supportable.
- [ ] 2.9 Prove Drift native opening/migration on available native targets and Web core/basic-UI compilation with required database assets; prove native `file_selector` cancellation/multi-select and explicitly record any session-only experimental Web behavior without a durable-media promise.
- [x] 2.10 Run `flutter pub deps --style=compact`, generation, format, analyze, unit tests, strict OpenSpec validation, and every available affected platform build.
- [ ] 2.11 Acceptance: primary backend choices are evidence-backed, all selected constraints resolve under Dart 3.10.9, licenses are recorded, and unavailable primary-platform evidence remains an explicit blocking gate rather than an assumed pass.

## 3. Domain contracts and deterministic fakes

- [x] 3.1 Implement validated `ProjectId`, `ProjectTrackId`, `MediaAssetId`, finite volume value handling, and duration/position invariants with unit tests.
- [x] 3.2 Implement separate immutable `MixProject`, `MediaAsset`, `ProjectTrack`, `TrackSource`, and `LocalFileSource` persistent domain models without runtime or UI fields; allow one asset to serve multiple project tracks.
- [x] 3.3 Implement plugin-neutral `PlayableSource`, `TrackPlaybackPhase`, `TrackPlaybackSnapshot`, `TrackPlayer`, and `TrackPlayerFactory` contracts with necessary public API documentation.
- [x] 3.4 Implement structured application failure types and boundary-safe diagnostic metadata for every error named in the specs.
- [x] 3.5 Implement separate `AggregateResumePlan` and `InterruptionResumePlan`, per-track explicit user intent, plan priority/opt-out rules, aggregate transport mode, `MasterPlaybackState`, and pure aggregate-state/playing-count derivation without a shared `wasPlaying` flag.
- [x] 3.6 Implement explicit platform capability and audio-policy values, including durable/session-only media features, policy fidelity for application-internal mixing, future exclusive extensibility, and no MVP intentional-duck mode.
- [x] 3.7 Implement `FakeTrackPlayer`, configurable fake factory, fake clock, and deterministic command/event recording for controller tests.
- [x] 3.8 Test volume composition, mute preservation, seek bounds, typed-plan derivation/priority, completion markers, capability values, media-asset/project-track separation, persistent/runtime separation, and failure value mapping.
- [x] 3.9 Run format, analyze, unit tests, and strict OpenSpec validation.
- [x] 3.10 Acceptance: domain/application tests run with no real audio device, contain no concrete plugin imports, support one through eight tracks without an eight-track cap, and cover all pure state invariants.

## 4. Drift project and playback persistence

- [x] 4.1 Define Drift v1 tables, foreign keys, non-cascading asset relationships, unique project ordering constraints, indices, schema metadata, cleanup markers, and typed mappings for projects, media assets, and project tracks.
- [x] 4.2 Generate and retain Drift output plus a versioned schema snapshot; configure migration verification without adding generation for Riverpod or domain models.
- [x] 4.3 Implement focused multi-project persistence operations for create, update/rename, list/open/latest, default-project bootstrap, transactional project-track add/remove, shared-asset references, and atomic reorder without exposing a project browser.
- [x] 4.4 Implement mapping validation for volume, milliseconds, duration, completion marker, managed locators, cleanup state, and missing foreign keys with structured `DatabaseFailure`.
- [x] 4.5 Implement a batched checkpoint coordinator with fake clock support, a 15-second initial cadence, semantic event flushes, debounced control writes, and latest-state retry after failure.
- [x] 4.6 Test in-memory CRUD, default/latest project selection, rename, shared-asset references, project-track removal without media deletion, ordering rollback, completion mapping, missing-file records, checkpoint batching, write-count bounds, restart recovery, and schema-v1 creation.
- [x] 4.7 Test lifecycle/project-switch final checkpoint behavior and ensure persistence failure does not prevent runtime disposal.
- [x] 4.8 Run Drift generation, format, analyze, persistence/unit tests, and strict OpenSpec validation.
- [x] 4.9 Acceptance: a saved multi-project database round-trips all critical fields, no position event causes a direct database write, and the checked schema snapshot matches the declared schema.

## 5. Managed local-media import

- [x] 5.1 Implement `LocalFilePicker`, import candidate/result contracts, and the `file_selector` adapter with cancellation and multi-file behavior.
- [x] 5.2 Implement native `ManagedMediaStore` path allocation, sanitized extension preservation, bounded stream copy, temporary files, same-directory finalization, and cleanup.
- [x] 5.3 Implement `MediaImportService` orchestration across selection, preflight, managed copy, `MediaAsset`/initial-`ProjectTrack` transaction, compensation, progress, and cancellation.
- [x] 5.4 Implement startup cleanup only for incomplete import temporaries/orphans created by failed transactions; do not automatically delete valid unreferenced media assets.
- [x] 5.5 Implement format hints and backend-load error translation for MP3, M4A/AAC, WAV, FLAC, corrupt content, unknown duration, missing file, permission, and storage exhaustion.
- [x] 5.6 Implement the approved duplicate-import warning/allow policy without a UI-isolate full-file hash.
- [x] 5.7 Implement manual “clean unused media” candidate reporting across every stored project and user confirmation, then serialize cleanup with project-track creation, re-check global reference count, mark deleting, delete the file/row, and preserve retry diagnostics on partial failure; add no scheduler or trash.
- [x] 5.8 Implement explicit platform capability handling for Web: guarantee core/basic UI/tests, optionally expose current-session file playback as experimental, and make no durable copy or restart-permission promise.
- [ ] 5.9 Test successful imports, large bounded copies, cancellation, duplicate handling, shared assets, last-reference removal retention, confirmed cleanup, reference-added cleanup race, no automatic cleanup, temp cleanup, copy/database compensation, sandbox-style expiring source access, and missing/corrupt files.
- [x] 5.10 Run format, analyze, import/persistence tests, strict OpenSpec validation, and available platform picker tests/builds.
- [ ] 5.11 Acceptance: native imports survive loss of original-file access, project-track removal retains managed media, cleanup never deletes a freshly referenced asset, incomplete imports leave no playable record, and one failed file does not block other selected files.

## 6. Track playback controllers and adapters

- [x] 6.1 Implement the selected `just_audio`-based adapter for iOS/macOS/Android, optional capability-gated experimental Web session playback, and the approved Windows/Linux federated registration inside infrastructure only.
- [x] 6.2 Map backend processing/play intent, position, duration, buffering, natural completion-at-end, and errors into `TrackPlaybackSnapshot`.
- [x] 6.3 Implement one `TrackController` per project track for load/reload, play, pause, stop-to-zero, validated seek, volume, mute, completed replay via seek-zero-before-play, manual seek away from completed, failure state, and exactly-once disposal.
- [x] 6.4 Ensure project/session ownership keeps off-screen track controllers alive and removal/project close cancels every stream subscription before or during idempotent disposal.
- [x] 6.5 Restore saved positions and compatible completion markers after successful load with shorter-duration clamping and no automatic audible playback.
- [x] 6.6 Test every track phase and command with fakes, including natural completion staying at end, individual/aggregate replay seeking zero first, failed replay seek, manual seek leaving completed, interrupted load, stale backend events, reload replacement, runtime failures, sibling isolation, and disposal.
- [x] 6.7 Run format, analyze, controller/unit tests, strict OpenSpec validation, and available platform playback harnesses/builds.
- [ ] 6.8 Acceptance: one/four/eight fake tracks and all locally available real-backend harness tracks behave independently, no Widget owns a player, and resource-leak tests prove one live player/subscription set per active project track.

## 7. Mix session orchestration and audio session

- [x] 7.1 Implement `MixSessionController` current-project lifecycle, project-track-controller ownership, partial-result aggregation, and serialized/epoch-guarded commands.
- [x] 7.2 Implement aggregate play with no plan, aggregate pause capture, exact aggregate resume, interruption capture/no-auto-resume/user resume, typed-plan priority, aggregate stop, playing count, and mixed/master-paused/interruption-paused/degraded states.
- [x] 7.3 Implement both typed resume-plan updates for individual play/pause/stop/keep-paused, remove, add, reload failure, completion replay, and project switch.
- [x] 7.4 Implement master-volume fan-out and effective-volume recomputation with coalesced player updates and debounced persistence.
- [x] 7.5 Implement unified `AudioPolicy` mapping with application-internal mixing default, no MVP intentional-duck mode, future exclusive extensibility, platform-fidelity diagnostics, and `AudioSessionCoordinator` handling for interruption, headphone/route change, and lifecycle checkpoint/pause policy.
- [x] 7.6 Test one-track aggregate controls, the three-playing/one-individually-paused aggregate scenario, distinct interruption capture, interruption ending silently, per-track interruption opt-out, simultaneous-plan priority, add/remove during pauses, partial player failure, stale async completion, stop clearing both plans, and per-platform audio-policy mapping.
- [ ] 7.7 Run format, analyze, controller/unit tests, strict OpenSpec validation, and available primary-platform audio-session checks.
- [ ] 7.8 Acceptance: resume behavior is determined only by distinct typed aggregate/interruption plans plus explicit per-track intent, one player failure never automatically stops siblings, and every aggregate command has deterministic partial-success reporting.

## 8. Mobile presentation

- [x] 8.1 Implement the mobile current-project player hierarchy from the responsive spec without pixel-copying the reference image; create/show the default or latest project and allow rename without a project browser.
- [x] 8.2 Implement track cards for all phases including completed/replay, independent time/progress, local seek drag state, volume/mute, play/pause, reload, project-track removal without media deletion, and diagnostic error access.
- [x] 8.3 Implement reorderable tracks and current-project/import navigation using application controllers only, without full project browsing.
- [x] 8.4 Implement a persistent aggregate surface with directly accessible labeled master volume, playing count, aggregate play/pause, stop, system-interruption status, and per-track keep-paused opt-out; omit misleading previous/next actions.
- [x] 8.5 Implement per-track sampled presentation providers at a default 250-millisecond cadence and `select`-based aggregate subscriptions.
- [x] 8.6 Add current-project rename, confirmed unused-media cleanup UI, explicit Web experimental/unavailable capability labels, semantic labels, focus/touch targets, unknown-duration treatment, mixed/degraded/interruption-paused state, and user-readable structured errors.
- [x] 8.7 Add widget tests for one/eight-track lists, every track phase including completed, current-project-only scope/rename, cleanup confirmation, interruption status/opt-out, Web capabilities, master controls, mixed state, imports/errors, reorder, slider sampling, semantics, and rebuild-count isolation.
- [x] 8.8 Run format, analyze, widget/unit tests, strict OpenSpec validation, and iOS simulator plus available mobile builds.
- [x] 8.9 Acceptance: one track's position tick does not rebuild unrelated cards or the page, master volume is reachable on the primary screen, and no global progress is shown.

## 9. Cross-platform wide-screen capability

- [x] 9.1 Implement desktop breakpoints and a desktop-specific shell with current-project/import/settings navigation, flexible main track content, and persistent aggregate controls without a full project browser.
- [ ] 9.2 Implement layout-neutral wide-screen track presentation that preserves all current-player capabilities while supporting pointer, keyboard, focus, window resizing, accessible reordering, filename overflow inspection, semantic accessibility, and local rebuild boundaries; do not require a sidebar, multi-region shell, dense desktop rows, or another final visual-layout strategy.
- [x] 9.3 Keep layout switching presentation-only so resizing does not recreate players, reset tracks, or lose slider/session state.
- [ ] 9.4 Add resize, narrow/wide usability, keyboard/focus, reorder, overflow, semantic-accessibility, and rebuild-isolation widget tests without prescribing a desktop breakpoint structure or visual layout policy.
- [ ] 9.5 Run format, analyze, widget/unit tests, strict OpenSpec validation, `flutter build macos`, and the corresponding Windows build/test commands on Windows.
- [ ] 9.6 Acceptance: narrow/wide resizing preserves runtime state and all required interaction/accessibility capabilities, essential controls remain usable without overlap, and macOS plus Windows build/interaction gates have recorded evidence; this bootstrap acceptance does not prescribe a sidebar, multi-region desktop layout, or a shared stretched visual strategy.

## 10. Integration, performance, and release evidence

- [ ] 10.1 Add redistributable short audio fixtures and integration tests for one, four, and eight simultaneous players, independent seek/volume, typed pause-plan resume, interruption silence/opt-out, completed replay, failure isolation, shared assets, and project-track removal while playing.
- [ ] 10.2 Add restart integration coverage proving default/latest current project, rename, order, controls, media-asset/project-track references, completion-at-end, file metadata, and checkpointed positions restore without auto-play.
- [ ] 10.3 Run the four-track, one-hour-plus compressed-audio performance scenario on iOS, macOS, and Windows 10/11 x64, recording CPU, memory trend, audible interruption, scroll behavior, rebuild counts, and database write counts.
- [ ] 10.4 Verify MP3, M4A/AAC, WAV, and FLAC result matrices per primary backend without claiming universal codec support.
- [ ] 10.5 Verify import, shared-media cleanup, application-internal multi-track playback, system interruption, and sandbox behavior on physical iOS/macOS and corresponding file/audio behavior on Windows 10/11 x64; record hardware architecture, OS, Flutter, plugin, backend, and actual policy differences.
- [ ] 10.6 Run `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, `flutter test`, `flutter test integration_test`, and `openspec validate --all --strict --no-interactive`.
- [ ] 10.7 Run `flutter build ios --simulator`, `flutter build macos`, and the Windows x64 build on Windows 10/11 hosts; run Linux and Android where available, and require Web core/basic-UI/test compilation without claiming durable media or ARM64 support.
- [ ] 10.8 Audit generated code, dependency locks, licenses, public API docs, analyzer ignores, resource disposal, structured error diagnostics, and spec/implementation consistency.
- [ ] 10.9 Acceptance: all automated checks pass, iOS/macOS/Windows evidence satisfies the agreed release gates, secondary-platform limitations are explicit, and no non-goal feature entered the MVP.
- [ ] 10.10 Present the completed change for user review and archive it only after explicit approval.
