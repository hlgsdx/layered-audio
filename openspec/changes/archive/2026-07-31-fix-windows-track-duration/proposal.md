## Why

On Windows, locally loaded audio tracks can reach the application with an unknown duration even when the decoder has duration metadata. The current player therefore cannot reliably render timelines, validate track lengths, or expose a usable duration to the compatibility harness. The issue is now blocking verification of the Windows playback path and needs an explicit duration contract across the native backend and player adapter.

## What Changes

- Add a Windows track-duration capability covering duration discovery during local-file loading.
- Ensure a successfully loaded track exposes a finite duration whenever the Windows decoder provides one, including durations delivered asynchronously after loading.
- Preserve an already known duration when a transient native event carries no duration instead of replacing it with `null`.
- Keep duration updates aligned with the player lifecycle so consumers receive a stable value before playback validation depends on it.
- Add focused Windows/native-backend and adapter coverage, plus compatibility-harness assertions for the reported duration.
- Document the native event/threading boundary needed for reliable duration delivery.

## Capabilities

### New Capabilities

- `windows-track-duration`: Defines the contract for discovering, propagating, and preserving local-track duration on Windows.

### Modified Capabilities

None.

## Impact

- Affected application code: the Just Audio track-player adapter and its duration state/update path.
- Affected platform integration: the Windows `just_audio` backend or project-local plugin patch/fork used to surface native duration events on Flutter's platform thread.
- Affected verification: Windows playback tests and the track-player compatibility harness.
- No new application playback architecture or `audio_service` dependency is introduced. iOS and macOS behavior remains unchanged except for shared adapter tests that confirm existing duration semantics.

### Non-goals

- This change does not redesign queueing, background playback, seeking, or the multi-track project model.
- This change does not make duration non-null for media formats whose decoder genuinely cannot determine it.
- This change does not add arbitrary timing delays as the primary duration mechanism.
