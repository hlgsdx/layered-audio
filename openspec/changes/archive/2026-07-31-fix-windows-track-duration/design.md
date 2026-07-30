## Context

The proposal and `windows-track-duration` specification define the observable contract. The current implementation uses `just_audio` 0.10.6 with `just_audio_windows` 0.2.3 on Windows, while `just_audio_media_kit` is initialized only for Linux. `JustAudioTrackPlayer` listens to `durationStream`, but its load path unconditionally assigns the `setFilePath` result, which is `null` in the failing Windows case.

The installed Windows plugin returns an empty load response and derives playback-event duration from WinRT `NaturalDuration`. Its WinRT callbacks can call Flutter event sinks from a non-platform thread, matching the observed channel error. The application already has one independent player per `ProjectTrack`, so the fix must preserve that lifecycle and must not introduce a global playback timeline.

## Goals / Non-Goals

**Goals:**

- Make decoder-provided Windows duration available through the existing `TrackPlayer` snapshot stream.
- Preserve a known duration across transient empty native updates while resetting it for a new source.
- Keep native duration events ordered and delivered through Flutter's supported Windows platform boundary.
- Make the one/four/eight-track compatibility runner assert duration availability using the existing fixture metadata.
- Keep failures isolated to the affected player and keep unknown duration a valid outcome when the decoder cannot determine it.

**Non-Goals:**

- Replacing the Windows backend, redesigning independent-track playback, or adding background playback architecture.
- Adding `audio_service`, media probing executables, or a second duration-extraction dependency.
- Persisting every asynchronous duration event or changing the existing checkpoint/persistence cadence.
- Using fixed sleeps as the primary synchronization mechanism.

## Decisions

### 1. Patch the Windows plugin boundary and keep the application abstraction

Use a project-local fork/vendor of `just_audio_windows` 0.2.3, selected through a dependency override and retaining the upstream MIT license and notices. Keep the application dependent on `just_audio`'s existing platform protocol and on `TrackPlayer`, rather than exposing plugin objects above the infrastructure adapter.

The native patch will:

- include a duration value in the load response when WinRT has already made it available;
- subscribe to the WinRT natural-duration change signal and normalize it to the existing playback-event duration field;
- post event-sink delivery onto the Flutter Windows platform task runner, including playback and data events originating from WinRT callbacks;
- preserve the existing processing-state and position semantics; and
- avoid sending an unknown/zero native duration as a destructive replacement for a value already associated with the active source.

This addresses the event-loss/threading failure at its source. A fixed delay in Dart is rejected because it cannot guarantee event delivery and would make load latency dependent on machine scheduling. Replacing the backend with media-kit is rejected because the current project intentionally uses the WinRT plugin on Windows and a backend replacement would broaden the change beyond duration reporting.

### 2. Treat duration as a monotonic-known value within one source load

In `JustAudioTrackPlayer`, reset duration when a new source starts, then accept only a valid decoder duration from the load result or `durationStream`. A later `null` or otherwise unknown update leaves the current source's last known duration intact. A new load still starts unknown, preventing duration leakage from the previous source.

The adapter remains event-driven: it does not block indefinitely waiting for a duration event. If the native plugin reports duration asynchronously after the load future completes, the existing snapshot subscription propagates the update through `TrackController` to UI consumers. Duration-only updates do not alter play intent, phase, position semantics, aggregate pause/resume state, or persistence cadence.

Use source/load sequencing already provided by the single-player lifecycle to prevent stale events from a replaced source from being accepted. If a load is replaced or the player is disposed, subsequent duration events must be ignored by the inactive player instance.

### 3. Verify against fixture metadata at the application boundary

Extend the compatibility manifest reader to expose each fixture's existing `duration_seconds`. After load, the compatibility harness will wait for a ready/paused snapshot and, when metadata declares a known duration, wait for a finite duration before proceeding. It will record `duration_ms` in the existing JSON report and compare the observed value to fixture metadata within a documented codec/container tolerance.

The verification matrix remains the existing 1, 4, and 8 independent players and the WAV, M4A/AAC, MP3, and FLAC fixtures. Unit coverage will separately exercise the adapter's duration acceptance/preservation rules without requiring a Windows device.

### 4. Keep lifecycle and error isolation unchanged

Loading transitions the active player to loading and clears only the previous source's duration; a valid duration event updates the current snapshot; dispose cancels subscriptions before releasing the native player. A native duration-event failure is diagnostic for that player and must not terminate sibling players or change aggregate pause/resume accounting. No new persistence write is triggered by a duration-only event; existing persistence remains responsible for its established cadence and fields.

## Risks / Trade-offs

- **[Risk]** The plugin fork can diverge from future `just_audio_windows` releases. **Mitigation:** pin the fork to 0.2.3, keep the patch minimal, retain upstream license/attribution, and add a release-upgrade verification task.
- **[Risk]** Some codecs report duration with container/encoder rounding differences. **Mitigation:** compare integration results against manifest metadata with a small documented tolerance while requiring a positive finite duration.
- **[Risk]** Marshaling native callbacks can reorder playback and duration events. **Mitigation:** use one platform-task dispatch path and make the Dart adapter idempotent for repeated duration values.
- **[Risk]** A codec may genuinely have no discoverable duration. **Mitigation:** preserve nullable duration semantics and do not synthesize a fallback from file size, elapsed playback, or a fixed constant.
- **[Risk]** A stale duration event could arrive during reload. **Mitigation:** invalidate the active source/player generation before accepting events and verify reload isolation in tests.

## Migration Plan

1. Vendor the exact `just_audio_windows` 0.2.3 source and configure the dependency override without changing the public application API.
2. Apply the native duration/event-thread patch and verify the Windows plugin builds with the repository's Flutter 3.38.10 / Dart 3.10.9 toolchain.
3. Apply the adapter and compatibility-harness changes, then run unit tests and the Windows 1/4/8 compatibility runner.
4. Confirm release-mode Windows playback has finite durations for all four generated formats and no platform-thread channel errors.

Rollback is a dependency-override removal plus reverting the adapter/harness changes. No database migration or persisted-data conversion is required; rollback restores the prior nullable-duration behavior.

## Verification Gates

- `flutter analyze` passes for the application and vendored plugin integration.
- `flutter test` passes, including duration reducer/adapter and compatibility-harness tests.
- Windows debug and release compatibility runs pass for 1, 4, and 8 tracks.
- The Windows run reports non-null positive durations for the generated WAV, M4A/AAC, MP3, and FLAC fixtures within tolerance.
- Windows logs contain no `sent a message from native to Flutter on a non-platform thread` error during load, play, pause, seek, or duration updates.
