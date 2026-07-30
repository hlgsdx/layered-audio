## 1. Resolve and spike the Windows backend dependency

- [x] 1.1 Vendor a project-local `just_audio_windows` 0.2.3 fork under the repository's third-party area, retain its MIT license/attribution, and configure the dependency override; verify `flutter pub get` resolves the fork and does not change the application-facing player API.
- [x] 1.2 Confirm the repository's Flutter 3.38.10 Windows embedder exposes the platform-task dispatch primitive needed by the plugin and confirm the WinRT natural-duration callback is available for the supported Windows SDK; document the result in the fork and run `flutter build windows` as the spike gate.

## 2. Fix native duration and event delivery

- [x] 2.1 Add a native duration lifecycle subscription for the active WinRT media session, normalize known duration to the existing `just_audio` microsecond/event representation, and remove the subscription during player disposal; cover the callback lifecycle with the fork's native test/build target.
- [x] 2.2 Marshal playback, data, and duration event-sink calls onto Flutter's Windows platform task runner while preserving event order; verify the fork builds and the Windows log contains no platform-thread channel error during the native plugin smoke path.
- [x] 2.3 Return a decoder-known duration in the native load response when it is available, keep the response nullable when it is genuinely unavailable, and ensure unknown/zero native values do not erase a known active-source duration; run the plugin/native build tests.

## 3. Harden the Dart player adapter

- [x] 3.1 Update `JustAudioTrackPlayer` to reset duration only when a new source load begins, accept valid durations from both the load result and asynchronous `durationStream`, and retain the current source's last known duration across null/unknown updates.
- [x] 3.2 Preserve independent-player lifecycle behavior across load, reload, and dispose so stale duration events cannot update a replaced player; add unit coverage for initial duration, asynchronous duration, null-after-known, new-source reset, and disposal isolation, then run the focused Dart tests.
- [x] 3.3 Verify duration-only snapshots do not change play intent, playback phase, position validation, aggregate pause/resume accounting, or persistence cadence; run the existing controller/session unit tests.

## 4. Extend compatibility evidence

- [x] 4.1 Extend `CompatibilityFixtureManifest` to expose the existing per-file `duration_seconds` metadata without changing the generated fixture files or their provenance contract; add parser tests for known and missing duration metadata.
- [x] 4.2 Update the compatibility harness to wait for an asynchronous finite duration when fixture metadata declares one, compare observed duration within a documented codec/container tolerance, and keep `duration_ms` in the JSON report; run the harness unit tests.
- [x] 4.3 Execute the real Windows compatibility runner for the 1, 4, and 8 player scenarios across WAV, M4A/AAC, MP3, and FLAC fixtures; verify every declared duration is reported and sibling players remain isolated.

## 5. Complete platform verification and handoff

- [x] 5.1 Run `flutter analyze` and the full `flutter test` suite, including the vendored plugin integration/build checks; resolve any regressions without broadening the change.
- [x] 5.2 Run the compatibility runner in Windows debug mode and release mode, capture the machine-readable reports, and verify positive finite durations within tolerance for all generated fixtures.
- [x] 5.3 Inspect Windows logs for load, play, pause, seek, reload, and duration-update runs; confirm there are no non-platform-thread channel errors and no cross-track duration contamination.
- [x] 5.4 Record the pinned plugin version, local patch scope, verification commands/results, and rollback instructions in the change documentation before implementation is considered complete.
