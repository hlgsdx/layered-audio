## 1. Pre-implementation gates and focused spikes

- [x] 1.1 Confirm the implemented bootstrap Domain, Application, persistence, import, playback, session-state, and controller contracts consumed by this change pass their current automated checks and are frozen for redesign implementation; keep bootstrap active and its unfinished platform/release gates unchecked, record that redesign evidence may support but does not automatically complete bootstrap tasks `9.2`–`9.6`, and reserve baseline `MODIFIED`/`RENAMED` reconciliation for task `10.4`.
- [x] 1.2 Reconfirm Flutter `3.38.10`, bundled Dart `3.10.9`, the existing `flutter_riverpod 3.3.2` compatibility/license record, and that this change adds no dependency or `pubspec.yaml` edit.
- [x] 1.3 Build a focused Presentation-only spike for `OverflowFilenameText` measurement, one-active coordination, Reduce Motion, list-scroll suspension, constant-speed motion, and controller disposal; update `design.md` before continuing if the self-implemented approach cannot satisfy the acceptance criteria.
- [x] 1.4 Build a focused layout/test-harness spike at `320` logical pixels, iPhone 13 mini width, iPad width, and a wide desktop width to prove that flexible progress/volume rows and `MasterControlDock` can use one stretched component hierarchy without a maximum content width.
- [x] 1.5 Verify the repository-confirmed inputs remain sufficient—track collection for total count, `MixSessionState.playingCount` for playing count, and `MediaAsset.originalName` for filenames—and do not introduce an Application-layer read-only projection or a fabricated filename field.
- [x] 1.6 Run `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, `flutter test`, and `openspec validate --all --strict --no-interactive`; record actual results and do not continue on unexplained regressions.

## 2. Dark theme and shared player shell

- [x] 2.1 Add centralized app color, spacing, radius, typography, dark-theme, and player-theme-extension tokens using the approved black/charcoal, warm-gold, white/gray, and danger baselines.
- [x] 2.2 Apply the dark-only root theme and custom slider/button/component styling while retaining Material semantics, focus, and accessible hit testing.
- [x] 2.3 Replace the default `AppBar`/desktop-sidebar shell with `Scaffold → SafeArea → Column → PlayerHeader + ProjectStatusBar + Expanded TrackList + MasterControlDock`.
- [x] 2.4 Keep `TrackList` independently scrollable, reserve final-card bottom space, remove the `840`-pixel sidebar switch, and prevent any phone-width maximum or screenshot-specific absolute positioning.
- [x] 2.5 Add shell layout tests for narrow, mobile, tablet, desktop, and wide-Web constraints, including enlarged text, and verify that playback/session objects survive resize without recreation.
- [x] 2.6 Run `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, the affected shell/widget tests, `flutter test`, and `openspec validate --all --strict --no-interactive`; record actual results.

## 3. Header, project status, import, and secondary actions

- [x] 3.1 Implement `PlayerHeader` with fixed `叠声` and the real `project.title` as a one-line ellipsized subtitle that uses wide-screen space, preserves Header height/trailing actions, exposes the full title through tooltip/semantics/project action, and owns no auto-scroll or filename-marquee state.
- [x] 3.2 Add optional `onSettingsPressed`: render and enable the semantic settings action only when the callback exists, invoke it on activation, hide it from both layout content and Semantics when absent, and use a non-interactive trailing slot if needed for stable title geometry.
- [x] 3.3 Implement `ProjectStatusBar` with only the audio/status icon, real total track count, `MixSessionState.playingCount`, warm-gold playing-count emphasis, and capsule `导入音频` action; do not repeat `project.title`, and keep any required Web capability notice outside this bar.
- [x] 3.4 Remove top-level aggregate play/pause and persistent rename/delete icons; preserve rename, unused-media cleanup, aggregate stop, and other applicable secondary behaviors through contextual/injected actions without changing their business logic.
- [x] 3.5 Add widget and semantics tests proving fixed `叠声`, dynamic `深夜耳语`, optional fixture title `多音轨播放器`, long-title one-line ellipsis/stable Header height/no trailing-action overlap, no title duplication in `ProjectStatusBar`, `导入音频`, live counts, Web capability disclosure, and absence of top `全部暂停`.
- [x] 3.6 Add settings tests for callback-present visible/enabled/delegated behavior and callback-absent hidden/no-Semantics/stable-title-layout behavior.
- [x] 3.7 Run `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, the affected header/status tests, `flutter test`, and `openspec validate --all --strict --no-interactive`; record actual results.

## 4. No-cover track identity and card composition

- [x] 4.1 Split the track card into `TrackHeader`, `TrackNumberBadge`, `TrackProgressControl`, `TrackTransportControls`, and `TrackVolumeControl` using the compact custom dark surface instead of a default Material card appearance.
- [x] 4.2 Implement the `36–40` logical-pixel rounded numeric badge with cyclic warm-gold/magenta/cyan-blue/teal identities and distinct normal, playing, failed, and disabled treatment; keep it separate from the play control and position rebuilds.
- [x] 4.3 Display `MediaAsset.originalName` verbatim as the single filename source, including extension and punctuation, and remove cover/placeholder/generated-cover and standalone format-label presentation.
- [x] 4.4 Preserve applicable reload, remove, interruption keep-paused, diagnostic, and accessible reorder actions in the bounded `MoreButton` region.
- [x] 4.5 Add widget tests proving numeric badge identity, exact filenames (including underscores, brackets, parentheses, and extensions), absence of covers/placeholders and duplicated format labels, stable wide filename space, and current secondary-action reachability.
- [x] 4.6 Run `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, the affected track-card tests, `flutter test`, and `openspec validate --all --strict --no-interactive`; record actual results.

## 5. Controlled `OverflowFilenameText`

- [x] 5.1 Implement constraint-aware filename measurement so fitting text remains static and overflowing text uses a clipped single-line horizontal viewport.
- [x] 5.2 Implement one page-local active filename identity with explicit selection/activation priority, an approximately `1000 ms` start delay, approximately `32` logical-pixels-per-second motion, end pause, and no aggregate-play fan-out to every filename.
- [x] 5.3 Pause or suppress filename motion during `TrackList` scrolling and disable automatic motion for Reduce Motion/accessibility navigation while retaining tap, long-press, tooltip, dialog, or bottom-sheet full-name inspection.
- [x] 5.4 Dispose animation controllers, scroll controllers, timers, listeners, and active-id references safely on Widget disposal, track removal, filename change, and constraint/accessibility changes.
- [x] 5.5 Add `OverflowFilenameText` tests using `track_01_low_pulse.wav`, `RJ123456_本編_耳かき_右耳_高音質版.wav`, `【バイノーラル】雨音と囁きによる長時間睡眠導入トラック_01.flac`, and `voice_track_(final)_v2_48kHz_24bit.wav`.
- [x] 5.6 Cover short static text, long overflow, inactive non-motion, active delayed motion, one-active-only behavior, list-scroll pause, Reduce Motion fallback, full-name inspection, and dispose-without-ticker-leak scenarios.
- [x] 5.7 Run `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, the focused filename tests, `flutter test`, and `openspec validate --all --strict --no-interactive`; record actual results.

## 6. Per-track progress, transport, volume, and state treatment

- [x] 6.1 Implement current-time + flexible custom progress slider + total-time layout with tabular fixed-width labels, approximately `2`-pixel visual track, small visible thumb, and accessible interaction bounds.
- [x] 6.2 Keep seek preview local during dragging, commit only on drag end through the existing seek command, and disable determinate seek/skip when duration is unavailable.
- [x] 6.3 Implement centered back-10/play-pause-replay/forward-10 controls with a `48–56` logical-pixel warm-gold primary button, accessible secondary targets, clamped current-track seeking, and existing completed-track replay behavior.
- [x] 6.4 Implement mute icon + flexible custom track-volume slider + fixed tabular percentage using actual track state and existing mute/volume commands; do not recompute effective volume in Presentation.
- [x] 6.5 Implement accessible loading/buffering progress and retry/error treatment for missing file, unsupported format, and playback failure; remove normal `就绪` text from ready/paused cards and keep healthy sibling controls usable.
- [x] 6.6 Add widget/controller-delegation tests for play/pause/replay state, back/forward clamping and disabled behavior, local seek drag, unknown duration, actual track volume/mute percentage, loading, buffering, error, no `就绪`, and sibling isolation.
- [x] 6.7 Run `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, the affected per-track tests, `flutter test`, and `openspec validate --all --strict --no-interactive`; record actual results.

## 7. Fixed `MasterControlDock`

- [x] 7.1 Implement the bottom fixed elevated dock with one aggregate play/pause primary button, actual `{playingCount} / {trackCount}` and state text, master-volume icon, flexible slider, and fixed percentage.
- [x] 7.2 Delegate play/pause exclusively to existing `MixSessionController.playAll()`/`pauseAll()` and master volume to `setMasterVolume`; do not access players or create another aggregate/interruption resume-plan algorithm.
- [x] 7.3 Remove persistent co-equal stop, previous/next, and any global time/progress presentation while keeping an existing stop action secondary if retained.
- [x] 7.4 Handle outer `SafeArea`, `320`-pixel width, wide stretching, keyboard interaction, and large text without overlap; allow same-component height growth/reflow instead of introducing a platform-specific dock.
- [x] 7.5 Add widget and semantics tests for mixed, all-playing, all-paused, interruption-paused, degraded, and empty/one-track states; verify actual counts, master percentage, sole primary aggregate entry, controller delegation, and absence of global progress.
- [x] 7.6 Run `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, the affected dock/session tests, `flutter test`, and `openspec validate --all --strict --no-interactive`; record actual results.

## 8. Rebuild boundaries, lifecycle, and accessibility

- [ ] 8.1 Add per-track sampled Presentation bindings at a configurable `200–500 ms` cadence (baseline `250 ms`) with region-level equality/select behavior for progress, transport, volume, badge, and filename activation; use no code generation.
- [ ] 8.2 Ensure `PlayerHeader` ignores progress and never shares project-title state with filename animation, playing-count changes rebuild only status/dock regions, position changes rebuild only the matching progress region, filename animation repaints only its own clipped region, and master-volume presentation updates do not rebuild every card.
- [ ] 8.3 Add rebuild-count instrumentation and tests for one-track position updates, master-volume updates, active filename ticks, sibling isolation, and removal/disposal of every presentation subscription and animation resource.
- [ ] 8.4 Add semantic labels and current values for menu, conditional settings, import, full truncated project title, per-track play/pause/replay, back/forward 10 seconds, track mute/volume, aggregate play/pause, master mute/volume, retry/error, and more actions; prove absent settings has no Semantics node.
- [ ] 8.5 Add focus/keyboard, approximately `44 × 44` logical-pixel touch-target, non-color error, Reduce Motion, and text-scaling tests on representative mobile and desktop configurations.
- [ ] 8.6 Run `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, the affected rebuild/accessibility tests, `flutter test`, and `openspec validate --all --strict --no-interactive`; record actual results.

## 9. Cross-platform structure and golden coverage

- [ ] 9.1 Add shared-structure widget tests that render iOS, macOS, Windows, Linux, Android, and Web configurations and prove all use the same header, status/import row, no-cover card, badge, per-track controls, slider language, and master dock.
- [ ] 9.2 Add deterministic goldens for iPhone 13 mini, a regular iPhone, and a `320` logical-pixel narrow viewport.
- [ ] 9.3 Add deterministic stretched goldens for iPad, macOS, Windows, and wide Web without sidebar, split view, multi-column cards, maximum content width, or centered phone-width content.
- [ ] 9.4 Add four-track, extra-long-project-title, Chinese/Japanese/English/mixed extra-long-filename, loading, error, mixed-playback, and all-paused golden states with fixed animation/time/font/locale/device-size/DPR controls that minimize false diffs.
- [ ] 9.5 Review every golden for overlap, clipping, last-card/dock separation, full-width slider behavior, filename expansion, time-label stability, and consistent dark tokens; do not use mass baseline updates to hide unexplained differences.
- [ ] 9.6 Run `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, all widget/golden tests, `flutter test`, and `openspec validate --all --strict --no-interactive`; record actual results.

## 10. Platform verification and final acceptance

- [ ] 10.1 Run all locally available affected iOS, macOS, Windows x64, Linux, Android, and Web build/test gates, recording exact host/platform results and leaving unavailable release gates explicitly unverified.
- [ ] 10.2 Verify on available pointer/keyboard and touch targets that the shared vertically stretched layout remains usable, controls do not overlap, and resizing does not recreate players or lose slider/session state.
- [ ] 10.3 Verify that database schema, persistence cadence, media import, managed-media lifecycle, Web capability definitions, player ownership, effective-volume calculation, aggregate resume plan, and interruption resume plan have no semantic diff.
- [ ] 10.4 After `bootstrap-local-multitrack-player` is completed, verified, and archived into baseline specs, reconcile this implementation, widget/golden evidence, design decisions, and the `responsive-player-ui` `MODIFIED`/`RENAMED` delta against that baseline, rerun strict validation, and leave every checkbox unchecked until its code and proportional verification actually pass.
- [ ] 10.5 Run the final required commands exactly: `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, `flutter test`, and `openspec validate --all --strict --no-interactive`; record actual output, warnings, errors, and unavailable platform gates.
