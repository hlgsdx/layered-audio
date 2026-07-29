# Multi-track Player Agent Guide

## Project goal

Build a local-first, cross-platform Flutter multi-track audio player for
simultaneous ASMR, ambient audio, music, and white-noise playback. The MVP
SHALL work with one through eight project tracks, uses four simultaneous long
tracks as its primary performance baseline, and SHALL NOT impose an
architectural eight-track limit.

## Required toolchain and target platforms

- Flutter SHALL remain on stable `3.38.10`.
- Dart SHALL use the SDK bundled with Flutter 3.38.10 (`3.10.9` at project
  inception).
- Null safety and strict analyzer checks SHALL remain enabled.
- Platform priority is iOS, macOS, Windows, Linux, Android, then Web.
- iOS, macOS, and Windows 10/11 x64 are release-gating targets. Windows ARM64
  is a future validation target. Secondary targets SHALL not force material
  regressions in the primary architecture or experience.

## Architecture principles

- Use feature-first modules with explicit domain, application,
  infrastructure, and presentation boundaries where those boundaries add
  meaning.
- Keep persistent domain state, transient player state, and ephemeral UI state
  separate.
- Hide concrete audio packages behind `TrackPlayer`, `TrackPlayerFactory`,
  `TrackPlaybackSnapshot`, and `PlayableSource`.
- Use one independent player and controller per project track. A session
  controller orchestrates aggregate commands and owns distinct typed aggregate
  and system-interruption resume plans.
- Default audio policy SHALL mix active project tracks within the application.
  Cross-application mixing is not guaranteed; iOS may use a non-mixable
  playback session to expose system media controls. System interruption SHALL
  pause a captured set and SHALL NOT auto-resume.
- Do not serialize player instances or expose concrete plugin types to domain
  and application code.
- Import local files through an application service into app-managed media
  storage.
- Model `MediaAsset` and `ProjectTrack` separately. Removing a project track
  SHALL NOT directly delete its managed media; user-confirmed orphan cleanup
  owns media deletion.
- Persist critical project data in Drift; use preferences only for lightweight,
  non-critical settings.
- Keep high-frequency track updates scoped to the relevant track UI. Never
  write the database for each position event.
- Prefer small, justified abstractions over generic repository/use-case/DTO
  templates.

## Required checks

Run these after every implementation task or tightly related task group:

```sh
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
openspec validate --all --strict --no-interactive
```

When generated Drift files can change, run the pinned generator command before
the checks. When platform configuration changes, also run every locally
available affected platform build or integration test. Never report a command
as passing unless it was actually executed successfully.

## Prohibited actions

- Do not implement any OpenSpec change before the user explicitly approves its
  `proposal.md`, `design.md`, `tasks.md`, and spec deltas.
- Do not add YouTube, yt-dlp, network playback, video playback, recording,
  export, real-time DSP, sample-accurate synchronization, a DAW timeline,
  background media-center integration, or `audio_service` to the MVP change.
- Do not create or manage a concrete audio player from a Widget.
- Do not keep mutable player state in a global singleton.
- Do not store a complete project in `shared_preferences`.
- Do not read entire long audio files into Dart memory, hash large files on the
  UI isolate, rebuild the whole track list for position ticks, or persist each
  position tick.
- Do not remove tests, relax analyzer rules, swallow exceptions, add
  unexplained ignores, or use deprecated APIs to make checks pass.
- Do not introduce code generation except where the approved design records a
  concrete benefit. Drift schema generation is the initial approved exception;
  Riverpod/domain-model generation is not.

## OpenSpec workflow

1. Use `openspec list` and `openspec status --change <id>` before starting.
2. For specification changes, update proposal/design/spec delta/tasks before
   implementation.
3. Wait for explicit user approval.
4. Apply one checked task or tightly related task group at a time.
5. Mark completed task checkboxes only after code and proportional verification
   succeed.
6. Keep implementation, tests, design decisions, and normative specs
   consistent. If behavior changes, update OpenSpec first.
7. Validate with `openspec validate --all --strict --no-interactive`.
8. Archive only after all tasks and acceptance criteria pass and the user
   approves archival.

## Definition of done

A task is done only when its approved behavior is implemented, relevant unit
and UI/integration coverage passes, analyzer and formatting checks pass, owned
resources are disposed, errors remain structured and isolated, documentation
and OpenSpec remain consistent, and available primary-platform verification is
recorded accurately. A change is done only when all tasks and acceptance
criteria pass; unavailable platform verification remains an explicit release
gate rather than an assumed success.
