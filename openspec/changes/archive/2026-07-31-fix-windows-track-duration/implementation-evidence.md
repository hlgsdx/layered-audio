## Implementation summary

- Pinned upstream package: `just_audio_windows` 0.2.3.
- Resolution: `pubspec.yaml` uses a dependency override to
  `third_party/just_audio_windows`; `pubspec.lock` records the relative path.
- Patch scope:
  - subscribe to and revoke WinRT `NaturalDurationChanged`;
  - normalize positive WinRT ticks to protocol microseconds;
  - return a nullable decoder-known duration from `load`;
  - preserve a known duration across zero/unknown native updates;
  - serialize playback, data, error, and duration sink delivery through the
    Flutter runner's top-level Windows message boundary;
  - preserve per-player ownership and invalidate queued deliveries on dispose;
  - reset and preserve duration correctly in `JustAudioTrackPlayer`;
  - assert manifest duration metadata in the 1/4/8 compatibility runner.
- Upstream MIT attribution is retained in
  `third_party/just_audio_windows/LICENSE`. Fork-specific details are in
  `third_party/just_audio_windows/PATCHES.md`.

## Verification environment

- Date: 2026-07-30.
- Host: Windows 11 Enterprise LTSC 24H2, build 26100, x64.
- Flutter: stable 3.38.10.
- Dart: bundled 3.10.9.
- Visual Studio: Community 2022 17.14.18.
- Windows SDK: 10.0.26100.0.

## Build and automated checks

The following commands completed successfully:

```powershell
flutter pub get
flutter build windows --debug
cmake -S windows -B build/windows/x64 `
  -Dinclude_just_audio_windows_tests=ON
cmake --build build/windows/x64 --config Debug `
  --target just_audio_windows_test
ctest --test-dir build/windows/x64/plugins/just_audio_windows `
  -C Debug --output-on-failure
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
openspec.cmd validate --all --strict --no-interactive
```

Results:

- The local dependency resolves as `just_audio_windows` 0.2.3 without changing
  the application-facing audio API.
- Windows Debug and Release compatibility targets build successfully.
- Native tests: 12/12 passed.
- Dart/Flutter tests: 194/194 passed on the final full-suite run.
- Analyzer: no issues.
- Formatter: 103 files checked, zero changes.
- OpenSpec strict validation: 4/4 changes passed.

One earlier parallel full-suite run hit the repository's intermittent
`project_store_test.dart` ordering failure. The same test passed in isolation,
and the final serial full-suite run passed 194/194. No persistence code was
changed by this change.

## Windows compatibility evidence

Debug runner:

```powershell
flutter run -d windows --debug `
  -t tool/track_player_compatibility_runner.dart `
  "--dart-define=COMPAT_OUTPUT_PATH=<absolute-debug-report-path>"
```

Release runner:

```powershell
flutter build windows --release `
  -t tool/track_player_compatibility_runner.dart `
  "--dart-define=COMPAT_OUTPUT_PATH=<absolute-release-report-path>"
Start-Process `
  build/windows/x64/runner/Release/layered_audio.exe `
  -WorkingDirectory build/windows/x64/runner/Release `
  -WindowStyle Hidden -Wait
```

The release executable was launched directly because `flutter run --release`
kept its CLI connection alive after the runner had written a complete report
and the application process had exited.

Final Debug and Release results:

- scenarios 1, 4, and 8: all `success`;
- players created and cleaned up: 13/13;
- initial loads: 13/13 `success`;
- reloads: 13/13 `success`;
- WAV, M4A/AAC, MP3, and FLAC observed durations: 45000-45035 ms;
- tolerance: 250 ms against `duration_seconds`;
- failed operations: zero;
- debug native calls observed: 26 load calls, 13 play calls, 13 pause calls,
  and 13 seek calls;
- debug log matches for non-platform-thread channel errors: zero;
- debug log matches for platform-task post failures: zero;
- debug log matches for native media errors: zero;
- no duration value crossed between sibling player reports.

Machine-readable reports and captured logs are generated under
`build/compatibility/` and remain ignored build evidence.

Two release executions started immediately after prior media-runner exits each
reported one fast WAV `AudioLoadFailed` while all sibling players remained
isolated and cleaned up. Both failure reports were retained under
`build/compatibility/`. After a five-second WinRT process/device recovery
window, the final Release run passed the full matrix with zero failures. This
observation is recorded rather than treated as evidence of a deterministic
duration regression.

## Rollback

1. Remove `dependency_overrides.just_audio_windows` from `pubspec.yaml`.
2. Run `flutter pub get` to restore the hosted 0.2.3 package resolution.
3. Remove `third_party/just_audio_windows`.
4. Revert the adapter and compatibility-harness duration changes.

No database migration or persisted-data conversion is involved.
