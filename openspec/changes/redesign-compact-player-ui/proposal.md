## Why

The current player is a light, visibly default-Material interface whose desktop
breakpoint diverges into a sidebar layout. The approved Dark Compact Audio
Console direction needs one coherent, compact presentation contract across
mobile, tablet, desktop, and Web while preserving the existing independent
track and mix-session behavior.

## What Changes

- Replace the player surface with a dark, immersive visual system using warm
  gold as the primary accent, white/gray text hierarchy, compact spacing,
  restrained borders, and reusable design tokens.
- Use one shared vertical page structure on iOS, macOS, Windows, Linux,
  Android, and Web: custom header, project status/import row, independently
  scrolling track list, and fixed bottom `MasterControlDock`.
- Fix the Header primary title to `叠声`, bind its single-line ellipsized
  subtitle to the real current `project.title`, keep the project title out of
  `ProjectStatusBar`, and show the settings action only when a functional
  callback is provided. `多音轨播放器` remains valid as a default/test project
  name but is not a fixed product subtitle.
- Replace cover-oriented or default card identity with a numbered badge and the
  exact `MediaAsset.originalName`, including its extension and punctuation.
- Add an overflow filename interaction that is static when it fits, limits
  automatic motion to an active track, honors Reduce Motion, and always offers
  a non-animated way to inspect the full name.
- Restructure each compact track card around independent progress, seek,
  transport, mute, volume, loading, and error controls without changing their
  application commands or state semantics.
- Align the visible replay/forward icons, labels, semantics, and clamped
  current-track seek delta at ten seconds.
- Make the bottom dock the only primary aggregate play/pause entry, retain
  direct master-volume access, and remove the top-level aggregate pause action.
- **Presentation strategy (layout only):** specialize bootstrap's
  layout-neutral wide-screen usability requirement as horizontal stretching of
  the same vertical player structure; this change does not alter playback,
  persistence, import, media-lifecycle, or interaction-state contracts.
- Plan widget, overflow, accessibility, rebuild-boundary, responsive golden,
  and supported-platform verification before implementation.

### Non-goals

- No track artwork, generated artwork, placeholder artwork, cleaned display
  names, duplicated format labels, waveform, EQ, Solo, fades, export,
  recording, YouTube, network playback, video, or light theme.
- No dedicated desktop, tablet, or Web navigation; no sidebar, split view,
  multi-column cards, desktop toolbar, maximum content-width constraint, or
  phone-width centered column.
- No new playback semantics, resume-set algorithm, player lifecycle,
  persistence behavior, managed-media behavior, database schema, project model,
  Web media capability, dependency, or animation framework.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `responsive-player-ui`: Redefine the cross-platform visual system, shared
  page hierarchy, track-card contents, filename overflow behavior, local
  rebuild boundaries, accessibility, and wide-screen adaptation policy.

`track-playback` and `mix-session-control` remain behaviorally unchanged. Their
existing commands and state machines are consumed by the redesigned
presentation rather than re-specified.

## Change Dependency

`redesign-compact-player-ui` depends on
`bootstrap-local-multitrack-player`. The redesign relies on the bootstrap
change's established domain models, independent players, persistence, media
import, session state, aggregate/interruption resume plans, and controller
commands. It supersedes only the bootstrap change's player-Presentation layout
strategy and does not replace its Domain, Application, playback, persistence,
or media-lifecycle requirements.

This dependency has separate implementation and archival gates:

- **Implementation gate:** bootstrap may remain active while the redesign is
  implemented, provided the consumed Domain, Application, persistence, import,
  playback, session-state, and controller contracts are already implemented,
  their current automated checks pass, and those contracts are frozen for the
  redesign. Bootstrap's unfinished platform, long-duration, integration, and
  release-evidence tasks remain explicit bootstrap gates and are not treated as
  complete.
- **Archival gate:** bootstrap SHALL be completed, verified, and archived into
  baseline specs before this redesign is archived. The redesign's `MODIFIED`
  and `RENAMED` delta SHALL then be reconciled against bootstrap's merged
  layout-neutral requirement and strict validation rerun.

Bootstrap tasks `9.2`–`9.6` and this change intentionally overlap in
wide-screen usability, keyboard/focus, overflow, accessibility, rebuild
isolation, and affected platform evidence. This redesign owns the concrete
shared stretched Presentation implementation and its focused widget/golden
evidence. That evidence MAY later satisfy the corresponding bootstrap
acceptance criteria, but no checkbox in either change becomes complete merely
because the work is assigned or evidence is shared.

The intended sequence is:

1. verify and freeze the implemented bootstrap contracts consumed here;
2. implement and verify `redesign-compact-player-ui` while bootstrap remains
   active;
3. resume and complete bootstrap's remaining platform and release gates;
4. archive bootstrap and merge its capabilities into baseline specs;
5. reconcile this change's Presentation delta with that baseline, rerun strict
   validation, and only then archive `redesign-compact-player-ui`.

## Impact

- Primary impact is limited to the Flutter Presentation layer and app theme
  composition, especially the current player page and its presentation-only
  components.
- The existing `MediaAsset.originalName`, per-track controller state, and
  `MixSessionState` already expose the required source data. No Application,
  domain, persistence, database, media-import, or audio-backend change is
  currently required.
- No Application-layer read-only projection is part of this change: the
  existing track collection provides total count, `MixSessionState` provides
  playing count, and `MediaAsset.originalName` provides the exact Track Card
  filename.
- No dependency or `pubspec.yaml` change is proposed. Marquee implementation
  alternatives are evaluated in `design.md`, but this change does not approve a
  new package.
- Platform scope is iOS, macOS, Windows, Linux, Android, and Web. All use the
  same new components and visual language; wide screens only stretch the shared
  structure in this change.
