## Why

The application currently tracks a flattened copy of `just_audio_windows` under
`third_party/just_audio_windows` and resolves it through a local path override.
This duplicates the fork's source history and makes future Windows-plugin fixes
hard to synchronize. The owned fork is a `just_audio` monorepo, so the change
must preserve the application’s hosted `just_audio` dependency while resolving
only its nested `just_audio_windows` package.

## What Changes

- Replace the tracked Windows-plugin copy with a Git submodule at
  `third_party/just_audio_windows` pointing to
  `https://github.com/hlgsdx/just_audio_windows.git`.
- Resolve the Flutter override from the submodule's nested
  `just_audio_windows/` package directory rather than from the monorepo root.
- Move the existing Windows duration and platform-thread patch ownership into a
  pinned commit of the owned fork before switching the application to that
  commit.
- Keep the application’s `just_audio` 0.10.6 dependency sourced from pub.dev;
  sibling packages bundled in the fork are not application dependencies.
- Move project-specific fork notes, verification commands, license/attribution
  notes, update policy, and rollback instructions into the parent repository.
- Document fresh-clone and CI submodule initialization requirements and update
  the generated dependency lock data.

### Non-goals

- No Dart-facing player API, channel name, playback lifecycle, or duration
  contract changes.
- No adoption of the fork’s potentially stale `just_audio`, `just_audio_web`, or
  other sibling packages.
- No sparse-checkout or alternate source-distribution mechanism in this change.

## Capabilities

### New Capabilities

- `windows-audio-plugin-source`: Defines reproducible ownership, checkout, and
  package-resolution rules for the Windows `just_audio_windows` implementation.

### Modified Capabilities

None. Runtime playback behavior remains governed by the existing track-playback
and Windows-duration contracts.

## Impact

- Repository metadata: add `.gitmodules` and a pinned submodule gitlink.
- Flutter dependency resolution: update `pubspec.yaml` and generated
  `pubspec.lock` path metadata.
- Third-party source ownership: migrate the existing native duration/event
  patch into the owned GitHub fork and retain its MIT attribution.
- Documentation and contributor/CI bootstrap instructions: update them for
  submodule initialization and fork commit updates.
- Verification: rerun dependency resolution, analyzer/tests, Windows build, and
  the existing native plugin test target; no application persistence migration
  is required.
