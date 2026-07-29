## Context

The current player is implemented primarily in
`lib/features/mix_session/presentation/current_project_player_page.dart`.
`CurrentProjectPlayerPage` uses a default Material `AppBar`, `Card`, `Slider`,
`PopupMenuButton`, and a light `ColorScheme.fromSeed(Colors.indigo)`. At
`840` logical pixels it replaces the mobile layout with a `220`-pixel desktop
sidebar. The aggregate controls live in `bottomNavigationBar` and include
play/pause, stop, master volume, and state text.

The current state boundaries are already useful:

- `_CurrentProjectRuntimeView` owns the current project and ordered track list.
- `MixSessionController.states` exposes session state and
  `trackStates(trackId)` exposes independent track state.
- each existing track card samples only its own state at `250 ms`;
- `MediaAsset.originalName` stores the exact imported filename on native and
  experimental Web import paths;
- `MixSessionController` owns aggregate commands, typed aggregate and
  interruption resume plans, effective-volume fan-out, player disposal, and
  error isolation.

The installed `flutter_riverpod` dependency is not currently used by the
Widget tree. This design may use it only as a Presentation-layer binding tool;
it does not make Riverpod the owner of player or session lifecycle.

The primary visual reference is the approved Dark Compact Audio Console image.
The phone shell, status bar, home indicator, simulator border, and surrounding
background in that image are not application UI.

The change is constrained to Flutter stable `3.38.10` and bundled Dart
`3.10.9`. It covers iOS, macOS, Windows, Linux, Android, and Web. iOS, macOS,
and Windows 10/11 x64 remain release-gating targets; Windows ARM64 remains a
future validation target.

## Change Dependency

`redesign-compact-player-ui` depends on
`bootstrap-local-multitrack-player`. It consumes the bootstrap change's
already-defined domain models, independent player/controller ownership,
project and managed-media persistence, import flow, `MixSessionState`,
per-track state streams, aggregate commands, and separate aggregate/system
interruption resume plans.

The redesign specializes only the bootstrap player's layout-neutral
Presentation capability into a concrete visual and layout strategy. It does
not supersede Domain, Application, playback, persistence, import, media
lifecycle, or the bootstrap requirements for state preservation, keyboard,
focus, reorder, overflow, semantic accessibility, and local rebuild
boundaries.

Implementation may begin before bootstrap is archived because the contracts
consumed by this Presentation change are already implemented. Before the first
redesign implementation task, the repository SHALL confirm that the current
Domain, Application, persistence, import, playback, session-state, and
controller contracts pass their automated checks and SHALL treat those
contracts as frozen. A required semantic change discovered during redesign
stops Presentation work and is first captured in the owning OpenSpec change;
it is not smuggled through a Widget patch.

Bootstrap remains active during redesign implementation. Its unfinished
platform matrix, long-duration playback, integration, performance, and release
evidence remain bootstrap gates. Redesign completion does not waive them.

Bootstrap tasks `9.2`–`9.6` overlap with this change's concrete shared
stretched layout, keyboard/focus, filename overflow, semantic accessibility,
rebuild isolation, and platform-facing Presentation verification. This change
owns that implementation and its focused widget/golden evidence. The same
verified evidence may later support the matching bootstrap acceptance criteria,
but task state remains independent and no checkbox is checked by delegation
alone.

Before redesign archival, bootstrap must be completed, verified, and merged
into baseline specs. The redesign's `MODIFIED` and `RENAMED` delta must then be
checked against that baseline requirement; merely archiving changes in a
convenient order is not an acceptable substitute.

Required coordination order:

1. verify and freeze the implemented bootstrap contracts consumed by the
   redesign;
2. implement and verify `redesign-compact-player-ui` while bootstrap remains
   active;
3. resume and complete bootstrap's remaining platform and release gates;
4. archive bootstrap and merge its capabilities into baseline specs;
5. apply the redesign's `MODIFIED` and `RENAMED` Presentation delta to that
   layout-neutral baseline requirement;
6. re-run strict validation and archive `redesign-compact-player-ui`.

## Goals / Non-Goals

**Goals:**

- establish one dark, warm-gold design language with centralized color,
  spacing, radius, typography, and player-control tokens;
- use the same header, project status/import row, no-cover track card, numeric
  badge, slider treatment, and bottom dock on every supported platform;
- keep the same vertical information hierarchy on narrow and wide screens,
  allowing regions to stretch without a phone-width maximum;
- show exact source filenames and offer controlled, accessible overflow
  inspection;
- make every track's transport, seek, mute, and volume independently usable;
- retain aggregate play/pause and master volume in a fixed bottom dock;
- isolate high-frequency progress and filename animation rebuilds;
- preserve all current Application, domain, persistence, import, media
  lifecycle, and audio-backend behavior.

**Non-Goals:**

- artwork of any kind, filename cleanup, a separate format label, waveform,
  EQ, Solo, fades, export, recording, network/YouTube/video playback, or a
  light theme;
- a desktop sidebar, tablet split view, multi-column track grid, desktop menu
  bar, Web-specific navigation, maximum content width, or centered phone-width
  canvas;
- a global playback timeline, sample-accurate synchronization, new stop
  semantics, a new resume-set algorithm, or direct player access from Widgets;
- database or domain-model changes, generated Riverpod/domain-model code, a
  new marquee package, a large animation framework, or real-time blur;
- implementing a settings screen, project browser, or dedicated wide-screen
  layout in this change.

## Decisions

### 1. Presentation boundary and preserved behavior

This is a Presentation-layer redesign. Widgets continue to send commands to
the existing `MixSessionController`; they do not create `TrackPlayer`
instances, calculate effective volume, persist playback ticks, or infer resume
sets from icons.

| Concern | Preserved owner and behavior |
| --- | --- |
| player lifecycle | one `TrackController` owns one independent `TrackPlayer`; session removal/disposal cancels subscriptions and disposes it once |
| per-track commands | existing play, pause, seek, mute, and volume controller methods |
| aggregate pause/play | existing `pauseAll()` captures `AggregateResumePlan`; `playAll()` consumes the eligible typed plan |
| system interruption | existing separate `InterruptionResumePlan`; interruption never auto-resumes |
| effective volume | Application/domain calculation remains `masterVolume × trackVolume × muteFactor` and fans out to players |
| persistence cadence | existing checkpoint/debounce policy; position events never become per-tick database writes |
| error isolation | an affected track renders its structured failure while sibling tracks and aggregate controls remain usable |
| completion | existing completed position and replay-from-zero behavior |
| import and media lifecycle | existing import callback and `MediaAsset`/`ProjectTrack` separation; removing a track does not delete managed media |

No Application-layer addition is currently required: total track count comes
from the current track collection, playing count and master volume already
come from `MixSessionState`, and filenames come from
`MediaAsset.originalName`.

The repository-confirmed source field is exactly
`MediaAsset.originalName`. This change SHALL use that existing field and SHALL
NOT invent a differently named filename property or add an Application-layer
read-only projection.

**Alternative considered:** redesigning controller APIs or introducing a
screen-specific session controller. Rejected because the required state and
commands already exist and a second controller would risk diverging playback
semantics.

### 2. Shared cross-platform page hierarchy

Every supported platform uses:

```text
Scaffold
└── SafeArea
    └── Column
        ├── PlayerHeader
        ├── ProjectStatusBar
        ├── Expanded
        │   └── TrackList
        └── MasterControlDock
```

`TrackList` is the only primary vertical scroll region.
`MasterControlDock` participates in the outer `Column`, so it remains fixed
without overlaying the list. The list still reserves bottom padding for visual
separation and for any implementation that uses a stacked elevation/shadow.

There is no platform or `840`-pixel switch to a sidebar. Header, status bar,
cards, and dock use the full available width. A `LayoutBuilder` may adjust
internal gaps, flexible factors, and text truncation at narrow constraints, but
it must not change navigation structure, introduce columns, or cap the content
at a phone width. At large text scales, the dock and card may grow vertically
or wrap a control group within the same component rather than overflow.

The existing Web experimental/session-only capability message remains visible
as a separate conditional notice near the import area using the new visual
language; it is not a project-title or count field inside
`ProjectStatusBar`. This redesign does not upgrade Web media capabilities.

**Alternative considered:** retain the desktop sidebar from the bootstrap
change. Rejected because the approved current-stage policy intentionally
prioritizes one component system over a dedicated wide-screen layout. A future
OpenSpec change may add purpose-designed tablet/desktop regions.

### 3. Header and secondary actions

`PlayerHeader` is a custom padded row rather than a visually default
`AppBar`. It blends into the page background and contains:

- a semantically labeled menu button;
- a flexible title block with primary title `叠声` and the current
  `project.title` as its subdued subtitle;
- an optional settings action when `onSettingsPressed` is non-null.

`叠声` is the only fixed product title. The subtitle always reads the real
current `project.title`; `多音轨播放器` is permitted only as a default project
name or test fixture and is not a fixed product subtitle.

The project title stays on one line, uses ellipsis when constrained, does not
change Header height, and consumes additional title space on wide screens. A
tooltip, semantics value, or later project-action entry exposes the complete
title when it is truncated. The title never auto-scrolls and does not share
active state, controllers, or animation policy with
`OverflowFilenameText`. A stable trailing action region prevents the title
block from visibly jumping when the optional settings action appears or
disappears.

When `onSettingsPressed` is non-null, the Header renders an enabled,
semantically labeled settings button and delegates activation to that
callback. When it is null, the button is not built and contributes no
Semantics node; the Header does not show a disabled or enabled-no-op settings
control. A reserved trailing layout slot may remain non-interactive.

Rename and unused-media cleanup are not persistent header icons. Existing
secondary actions remain reachable through the menu or an injected
presentation callback. Aggregate stop may also remain a secondary menu action,
but it is not a same-level persistent dock button. This change does not invent
settings or project-browser behavior.

**Alternative considered:** use `AppBar` with themed defaults. Rejected because
it retains too much platform/default-Material visual weight and makes the
approved title placement harder to control.

### 4. Project status and import row

`ProjectStatusBar` displays a small audio-state glyph, the real total track
count, the real playing count, and a right-aligned `导入音频` capsule button.
Only the playing count segment uses the warm-gold emphasis. Counts are never
fixture literals in production. It does not display or repeat
`project.title`; project identity belongs only to the Header subtitle.

The import button invokes the existing import callback and capability checks.
It uses a warm-gold outline or muted-gold fill with an import/add-file icon.
The row stretches on wide screens, allowing the text and button to separate
naturally. It does not become a desktop toolbar and has no maximum width.

The header/status area contains no aggregate play or `全部暂停` button.
Aggregate play/pause has exactly one primary entry in the bottom dock.

### 5. Design tokens and theme composition

Implementation centralizes values under:

```text
lib/app/theme/
  app_colors.dart
  app_spacing.dart
  app_radii.dart
  app_typography.dart
  app_theme.dart
  player_theme_extension.dart
```

Baseline tokens are:

| Token | Baseline |
| --- | --- |
| background | `#080A0C` |
| surface | `#111417` |
| surface elevated | `#171A1E` |
| surface border | low-opacity white |
| primary | `#F1C46F` warm gold |
| primary muted | `#B89559` |
| text primary | `#F5F4F0` |
| text secondary | `#A7A9AE` |
| text muted | `#73767C` |
| danger | `#E47777` |

Token tuning before implementation is allowed when contrast and golden
evidence justify it, but the direction remains black/charcoal surfaces,
warm-gold emphasis, white/gray text hierarchy, and dark theme only. Existing
blue/indigo is no longer the primary visual color.

Spacing tokens cover approximately `4/8/12/16/20/24` logical pixels. Player
cards use roughly `14–18` logical-pixel radii, `8–12` vertical spacing, and
`14–18` page horizontal padding. Badge, control, slider, status, and disabled
colors belong in `PlayerThemeExtension`, not repeated literals.

Typography uses the platform's existing sans-serif stack; this change adds no
font dependency. Time and percentage labels use tabular figures
(`FontFeature.tabularFigures`) and fixed layout slots. Themes retain Material
semantics, focus, ink, and accessibility behavior while custom decoration and
`SliderTheme` remove the visually default component styling.

**Alternative considered:** hard-code values within every Widget for exact
mockup matching. Rejected because it makes cross-platform tuning inconsistent
and encourages screenshot-specific positioning.

### 6. Compact no-cover track card

Each card uses:

```text
TrackCard
├── TrackHeader
│   ├── TrackNumberBadge
│   ├── OverflowFilenameText
│   └── MoreButton
├── TrackProgressControl
├── TrackTransportControls
└── TrackVolumeControl
```

The card is a decorated `Surface`-style container, not a default Material
`Card`: dark surface, subtle border, little or no high shadow, compact internal
spacing, and a mobile target height of about `140–155` logical pixels on
iPhone 13 mini at the default text scale. Height is not hard-coded when content
or accessibility text scale needs more room.

No cover, cover placeholder, generated image, or duplicated format label is
rendered. The header reads `MediaAsset.originalName` verbatim, including case,
numbers, underscores, brackets, parentheses, and extension. It does not create
or derive `displayName`; `ProjectTrack.title` is not substituted when an asset
is available. A missing asset is handled as structured failure/context rather
than silently fabricating a cleaned name.

`TrackNumberBadge` is a `36–40` logical-pixel rounded square and is never a
play control. Track order drives the visible number. The palette cycles warm
gold, magenta, cyan-blue, and teal. Normal lowers luminance, playing raises it,
failure uses danger plus an icon/semantic state, and disabled lowers opacity.
The badge is built outside the high-frequency position region.

The fixed-space `MoreButton` retains access to existing reload, remove,
interruption keep-paused, diagnostics, and accessible reorder actions as
applicable. It does not show a persistent drag handle. Reordering begins only
after a roughly three-second long press on a card's non-interactive surface;
buttons, sliders, popup menus, and filename inspection never start it. Pending
and dragging feedback is visible and a lightweight haptic is used where the
platform supports it. Pointer cancellation, release, disposal, and track
removal clear the pending gesture. Keyboard and assistive users retain
equivalent move-up/move-down actions.

### 7. Controlled filename overflow

The selected implementation is a reusable, self-owned
`OverflowFilenameText`, not a new package.

Measurement uses the actual constraints and typography (for example
`LayoutBuilder` plus `TextPainter`). A fitting name renders as a normal static
single line. An overflowing name uses a clipped horizontal viewport while its
inner `Text` is laid out at its complete intrinsic width, never pre-ellipsized
to viewport width. At most
one `ProjectTrackId` is the page's ephemeral active filename:

1. an explicitly clicked/selected track has priority;
2. otherwise the most recently individually transport-activated track may be
   active;
3. aggregate play does not start all filename animations.

After activation the component waits `800–1200 ms` (baseline `1000 ms`), moves
linearly at `28–36` logical pixels per second (baseline `32 px/s`), pauses at
the end, and returns or resets only while it remains active. Scroll
notifications from `TrackList` pause the motion; resumption waits for scrolling
to settle. Filename movement updates only the clipped filename region, ideally
inside a `RepaintBoundary`.

When `MediaQuery.disableAnimations`, accessible-navigation/reduce-motion state,
or equivalent platform accessibility state requests reduced motion, automatic
movement is disabled. Users can still tap/long-press for full-name inspection
through a tooltip, dialog, or bottom sheet, and desktop pointer users receive
an equivalent tooltip/focus path. An inactive overflowing name can be
activated by user interaction but never joins a page-wide continuous marquee.

The Widget owns and disposes its `AnimationController`, `ScrollController` (if
used), timers, and listeners in `dispose`, and responds safely to filename,
text scale, constraint, active-id, and accessibility changes.

| Option | Benefits | Costs / decision |
| --- | --- | --- |
| self-implemented measurement and controller | exact single-active policy, list-scroll coordination, Reduce Motion behavior, lifecycle tests, no dependency | more focused code and test responsibility; **selected** |
| lightweight marquee package | less initial animation code | package/version/license/platform review, often continuous looping, uncertain single-active and scroll-pause hooks, and less explicit disposal control; rejected for this change |

No package is selected or added. If self-implementation cannot meet
accessibility/performance acceptance, dependency adoption requires a separate
spec/design update and user approval before `pubspec.yaml` changes.

### 8. Per-track progress and seek

`TrackProgressControl` is one row:

```text
current time | flexible progress slider | total duration
```

Both time slots have predictable width and tabular figures so a wide slider
does not push labels apart or cover them. The active track is warm gold; the
inactive track is low-contrast gray; visual track height is about `2` logical
pixels and thumb radius about `5–7`. The interactive region remains at least
the platform's basic accessible target size even though the visual is thin.

Dragging stores a local preview value and does not fight incoming sampled
positions. Only `onChangeEnd` commits the existing validated
`session.seekTrack(trackId, position)`. Unknown or invalid duration disables
seek and presents an honest unknown/loading treatment instead of a determinate
fraction. Wide screens lengthen only the flexible slider.

### 9. Per-track transport

The centered transport row contains back `10` seconds, the primary
play/pause/replay control, and forward `10` seconds. It uses Flutter's
available `replay_10` and `forward_10` icons. The central control is a
warm-gold filled circle of roughly `48–56` logical pixels with a dark icon.
Loading/buffering uses an accessible progress treatment; failure uses an
explicit retry/error entry. Back/forward controls remain visually secondary
but have at least approximately `44` logical-pixel activation targets.

Skip operations use a fixed ten-second delta, derive a target clamped to
`[Duration.zero, duration]` for the current track, and delegate to the
existing seek command. They are disabled when duration is unavailable or the
track cannot seek and never alter sibling tracks. Completion continues to use
the existing replay semantics; the UI does not implement its own
seek-before-play rule.

### 10. Per-track volume and status text

`TrackVolumeControl` is:

```text
mute/volume icon | flexible track-volume slider | fixed percentage
```

The icon delegates to existing mute behavior. The slider and percentage read
the actual `TrackControllerState.trackVolume`; they do not display or recompute
effective output volume. The session remains responsible for:

```text
effectiveVolume = masterVolume × trackVolume × muteFactor
```

The active visual is warm gold but quieter than the progress/primary transport
focus. The visual slider is thin, its touch target remains accessible, and a
wide card only lengthens its flexible segment.

Normal ready or paused cards do not show `就绪`. Persistent text is reserved
for actionable/transient loading, buffering, missing-file, unsupported-format,
or playback-failure treatment. Errors include icon/text/semantics, never color
alone.

### 11. Fixed `MasterControlDock`

The dock contains:

- left: one aggregate play/pause primary control;
- center: real `{playingCount} / {trackCount}` plus an aggregate status label;
- right: master mute/volume icon, flexible master slider, fixed percentage.

It uses `surfaceElevated`, a subtle border/shadow, and the outer `SafeArea`; it
does not require blur. At wide widths it stretches. At narrow widths and large
text scale, aggregate play/pause, compact count/state, master-volume icon,
flexible slider, and fixed percentage remain in one horizontal control row.
Internal `Flexible` regions, bounded label widths, compressed gaps, and—if
necessary—height growth prevent overlap without placing master volume on a
second row or switching to a different platform layout.

The aggregate button selects only `session.playAll()` or
`session.pauseAll()` from the existing `MasterPlaybackState`. It neither
constructs nor edits resume sets. The slider delegates to
`setMasterVolume`; it never accesses player instances. Stop remains an
optional secondary action rather than a co-equal persistent button.

There is no aggregate/global progress, duration, previous, or next control.

### 12. Rebuild and resource boundaries

Implementation uses stable keys and region-level subscriptions/selectors:

- `PlayerHeader` receives `project.title` and static/optional callbacks, never
  watches position, and owns no filename-animation state;
- `ProjectStatusBar` watches only total count and playing count; any conditional
  platform-capability notice is a separate region;
- each card binds only to `trackStates(trackId)`;
- progress selects sampled position/duration/seekability at `200–500 ms`
  (baseline remains `250 ms`);
- transport selects phase, play-requested/loading/error fields using
  equality/distinct filtering;
- volume selects only track volume and mute;
- badge selects only order and coarse phase/error/disabled state;
- the dock selects aggregate phase, playing count, track count, and master
  volume;
- filename animation owns local ephemeral state and repaints only its clipped
  region.

The preferred implementation can use the already pinned
`flutter_riverpod 3.3.2` (`MIT`, Dart `^3.7.0`, Flutter `>=3.0.0`) with
non-generated family providers and `select`, or equivalent
`Stream.map(...).distinct()` presentation bindings if introducing a
`ProviderScope` would widen the patch unnecessarily. The acceptance criterion
is observable rebuild isolation, not a particular state-management brand. No
Riverpod code generation is permitted.

`Consumer.child`, `RepaintBoundary`, and local `StatefulWidget` controllers
are used where they materially isolate stable children. Master volume changes
do not rebuild track cards solely because the Application layer recomputes
backend effective volume. Removing a track disposes its animation, timers,
providers/listeners, and controller subscriptions; the existing session still
owns player disposal.

**Alternative considered:** one `StreamBuilder<MixSessionState>` around the
entire page. Rejected because position updates and master-volume changes would
unnecessarily rebuild static header, badges, and sibling cards.

### 13. Accessibility

Every icon-only action has localized semantics and current-state value:

- menu, optional settings when its callback exists, and `导入音频`;
- per-track play/pause/replay, back 10 seconds, forward 10 seconds;
- per-track volume slider and mute toggle;
- aggregate play/pause;
- master volume slider and mute state;
- retry/error and track-more actions.

Interactive targets meet basic mobile size guidance (approximately
`44 × 44` logical pixels or larger) even where glyphs/sliders appear smaller.
Keyboard focus and activation remain available where supported. Errors use
text/icon/semantics in addition to danger color. Slider values expose
meaningful percentages/times. Text scaling may increase component height but
must not cause overflow or crashes. Reduce Motion disables automatic filename
movement without hiding the full-name inspection path.

The full current project title remains available through tooltip, Semantics,
or a project-action entry when its one-line visual subtitle is ellipsized.
When `onSettingsPressed` is absent, no settings action exists in the Semantics
tree.

### 14. Verification strategy

Widget tests will cover:

- fixed `叠声`, dynamic project titles including `深夜耳语` and the fixture
  name `多音轨播放器`, single-line ellipsis without Header height change,
  absence of the project title from `ProjectStatusBar`, `导入音频`, absence
  of top `全部暂停`, and correct live counts;
- settings callback present/enabled/delegated and callback absent/hidden/no
  Semantics node, with stable title geometry in both cases;
- no cover/placeholder, numbered badge, exact original filename, no duplicated
  standalone format label, and no normal `就绪` text;
- track play-state icon/loading/error treatment, track volume, and fixed
  `MasterControlDock`;
- equivalent component keys/semantics and hierarchy under iOS, macOS, Windows,
  Linux, Android, and Web platform configurations;
- existing import, remove/reload/reorder, keep-paused, error, and aggregate
  command delegation where affected.

`OverflowFilenameText` tests use:

- `track_01_low_pulse.wav`
- `RJ123456_本編_耳かき_右耳_高音質版.wav`
- `【バイノーラル】雨音と囁きによる長時間睡眠導入トラック_01.flac`
- `voice_track_(final)_v2_48kHz_24bit.wav`

They prove static short text, handled overflow, inactive non-motion, active
motion after delay, Reduce Motion behavior, list-scroll pause, one-active-only
coordination, full-name fallback, and no ticker after disposal.

Golden coverage includes iPhone 13 mini, a regular iPhone, `320` logical-pixel
narrow width, stretched iPad, macOS, Windows, and Web widths, plus four tracks,
very long names, loading, error, mixed playback, and all-paused states.
Wide goldens verify horizontal stretching and absence of overlap or unwanted
sidebar/grid/phone-width centering; they do not approve a dedicated desktop
layout. Animations, clocks, locale, font loading, pixel ratio, and platform
configuration are fixed for deterministic output.

Structural Widget tests remain separate from pixel goldens. Multilingual text
coverage includes Chinese, Japanese, English, and mixed-language filenames;
goldens do not replace semantic, overflow, rebuild-count, or flexible-layout
assertions.

After each approved implementation group, run:

```sh
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
openspec validate --all --strict --no-interactive
```

Run available affected platform builds/tests after theme or platform-facing
configuration work. Golden evidence is not a substitute for iOS, macOS, or
Windows release gates.

### 15. Dependencies and compatibility

No dependency changes are approved.

| Item | Constraint / license | Role and platform note |
| --- | --- | --- |
| Flutter SDK | stable `3.38.10`, BSD-style SDK license | shared UI on all six target platforms |
| Dart SDK | bundled `3.10.9`, project constraint `>=3.10.9 <3.11.0` | language/runtime constraint |
| `flutter_riverpod` | pinned `3.3.2`, MIT, Dart `^3.7.0`, Flutter `>=3.0.0` | already installed; optional non-generated Presentation selectors only |
| marquee package | none selected | rejected; would require separate version/license/platform review and approval |

Custom sliders and filename animation rely only on Flutter SDK APIs, so they do
not create native plugin or platform-channel differences.

## Risks / Trade-offs

- **[The shared mobile hierarchy looks sparse or over-wide on ultrawide desktop
  windows]** → accept this visual-density trade-off for the current stage,
  stretch consistently without a maximum content width, sidebar, split view,
  or multi-column layout; design a dedicated desktop layout through a future
  independent OpenSpec change.
- **[Very long progress and volume sliders reduce precision or make distant
  labels feel disconnected]** → preserve fixed label slots, flexible tracks,
  stable time/icon/percentage regions, bounded internal gaps, keyboard
  adjustment, and wide-screen interaction tests.
- **[Multiple filename animations consume frames or create visual noise]** →
  enforce a single ephemeral active track, pause during list scroll, use a
  repaint boundary so only the filename region redraws, honor Reduce Motion,
  and add frame-performance and disposal tests.
- **[High-frequency position snapshots rebuild entire cards or the list]** →
  use region-level select/distinct and per-track sampled projections; verify
  Provider notifications or Widget rebuild counts; keep the Header, static
  badge, menus, sibling cards, and complete `TrackList` outside the position
  listener.
- **[Font metrics differ across platforms and scripts]** → measure at runtime,
  use flexible filename space and tabular time figures, fix test fonts/device
  dimensions/DPR/animation state, cover Chinese, Japanese, English, and mixed
  filenames, and maintain platform-specific goldens only where rendering truly
  differs.
- **[Golden output is unstable across engines, fonts, or animations]** → pin
  deterministic fonts, device dimensions, DPR, clocks, and animation state;
  separate structural Widget tests from pixel goldens; never use goldens as a
  substitute for semantic/layout assertions; review platform baselines
  intentionally rather than mass-updating.
- **[A `140–155`-pixel visual target conflicts with large text/accessibility]**
  → treat it as the default-scale target, not a hard height; accessibility and
  no-overflow requirements take priority.
- **[Removing the desktop sidebar hides existing secondary actions]** → move
  current rename/cleanup/reorder/keep-paused/stop access into contextual
  controls and verify reachability without creating new domain behavior.
- **[The future baseline and this delta drift apart while both changes are
  active]** → freeze the consumed bootstrap contracts before implementation,
  keep semantic changes in their owning change, then archive bootstrap first,
  verify that this change's `MODIFIED` and `RENAMED` delta targets the merged
  baseline exactly, and rerun strict validation before redesign archival.

### Ultrawide layout mitigation

- No maximum content width is introduced in this change.
- The page does not switch to a sidebar, split view, or multi-column layout.
- Sliders consume remaining width while time, icon, and percentage regions
  remain stable.
- A desktop-specific composition requires a future independent OpenSpec
  change.

### Filename animation mitigation

- At most one active filename may auto-scroll.
- Track-list scrolling pauses automatic filename movement.
- Reduce Motion disables automatic movement.
- Animation repaints only the corresponding filename region.
- Implementation tasks include frame-performance and disposal verification.

### High-frequency playback-state mitigation

- Region-level `select`/`distinct` isolates sampled values.
- Position changes do not rebuild the complete `TrackList`.
- Static badges, menus, and the Header do not rebuild for position ticks.
- Tests count Provider notifications or Widget rebuilds for the affected
  regions.

### Font and golden-test mitigation

- Tests fix the font, device size, device-pixel ratio, and animation state.
- Structural Widget tests and Golden tests remain separate.
- Golden tests do not replace semantic or layout assertions.
- Filename coverage includes Chinese, Japanese, English, and mixed-language
  strings.

### Change-conflict mitigation

The redesign change specializes only the Presentation layout strategy allowed
by bootstrap's layout-neutral requirement. During implementation, the consumed
bootstrap contracts remain frozen and authoritative. Before archival, the
redesign delta SHALL be rechecked against the merged baseline requirement.
Domain, application, persistence, playback, interaction-state preservation,
and accessibility requirements from bootstrap remain authoritative unless
explicitly changed by a separate approved proposal.

## Migration Plan

There is no data, database, player, or media migration.

Specification migration follows the two dependency gates in
`Change Dependency`: redesign implementation may proceed against the verified,
frozen bootstrap contracts while bootstrap remains active. Bootstrap is still
completed and merged to baseline first; conflicting Presentation requirements
are then reconciled, strict redesign validation is rerun, and only then may the
redesign be archived.

After explicit approval:

1. introduce tokens and dark root theme without changing controllers;
2. replace the shell with the shared vertical hierarchy and preserve all
   current secondary action callbacks;
3. replace cards and dock incrementally, maintaining stable track IDs and
   controller ownership;
4. add controlled filename overflow and resource-disposal coverage;
5. add widget, rebuild, accessibility, narrow/wide golden, and available
   platform verification;
6. remove obsolete sidebar/default presentation code only after equivalent
   behavior is covered.

Rollback is a Presentation-only revert to the previous shell/components. No
stored project or media conversion is needed.

## Open Questions

None. Header subtitle semantics, optional settings behavior, repository field
names, dependency order, and wide-layout policy are resolved by the approved
review decisions.
