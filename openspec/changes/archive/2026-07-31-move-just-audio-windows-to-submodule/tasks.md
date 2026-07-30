## 1. Prepare and verify the owned fork

- [x] 1.1 Compare the current flattened `third_party/just_audio_windows`
  package with the fork's nested `just_audio_windows/` package, record the
  upstream base commit, and confirm the fork's MIT license/attribution is
  retained.
- [x] 1.2 Port the existing Windows duration, source-lifecycle, and
  platform-thread FIFO patch into the fork's nested Windows package without
  modifying the fork's unrelated sibling packages; retain the focused native
  tests and CMake test target.
- [x] 1.3 Run the fork's available Flutter/CMake/native checks, confirm the
  package remains compatible with `just_audio` 0.10.6, and record the full fork
  commit SHA that will be used by the parent gitlink.

## 2. Convert the parent repository to the submodule source

- [x] 2.1 Confirm the target third-party directory is clean, preserve the
  current unrelated worktree changes, and move project-specific patch notes to
  a parent documentation path before removing the tracked flattened copy.
- [x] 2.2 Add `.gitmodules` for
  `https://github.com/hlgsdx/just_audio_windows.git`, add the submodule at
  `third_party/just_audio_windows`, and check out the recorded fork commit;
  verify that the parent tracks a gitlink rather than individual plugin source
  files.
- [x] 2.3 Change only the `just_audio_windows` override path to
  `third_party/just_audio_windows/just_audio_windows`; keep the direct
  `just_audio: 0.10.6` dependency and all non-Windows package sources
  unchanged.
- [x] 2.4 Run `flutter pub get`, inspect `pubspec.lock`, and regenerate or
  inspect the generated Windows plugin files so the resolved package is the
  nested `just_audio_windows` package and no sibling fork package is selected.
- [x] 2.5 Exclude the fork monorepo from parent Dart analysis and format checks,
  while retaining the nested Windows package in Flutter/CMake resolution; run
  the scoped analyzer/formatter checks.

## 3. Document checkout and update operations

- [x] 3.1 Add parent-repository documentation containing the submodule URL,
  selected commit SHA, nested package path, MIT attribution, initialization
  commands, fork update procedure, verification commands, and rollback
  procedure.
- [x] 3.2 Inspect available contributor and CI bootstrap flows; update them to
  initialize submodules before `flutter pub get`, or record the explicit
  unavailable automation gate when no such flow exists.
- [x] 3.3 Add a dependency-graph or bootstrap check that fails clearly when the
  submodule is absent and confirms `just_audio` remains hosted at 0.10.6.

## 4. Verify and hand off

- [x] 4.1 Verify from a fresh checkout with
  `git submodule update --init --recursive`, `flutter pub get`, and dependency
  inspection that the recorded gitlink and nested package path resolve
  reproducibly.
- [x] 4.2 Run the required project checks with the application-owned formatter
  scope (`dart format --output=none --set-exit-if-changed lib test tool`),
  `flutter analyze`, `flutter test`, and
  `openspec validate --all --strict --no-interactive`; record that the broad
  root formatter command traverses the external fork monorepo and is therefore
  not the CI formatter scope.
- [x] 4.3 On an available Windows 10/11 x64 environment, run
  `flutter build windows` and the fork's native test target with
  `-Dinclude_just_audio_windows_tests=ON`; run the existing one/four/eight-track
  compatibility gates when the required Windows environment is available.
  Windows verification was confirmed successful after implementation, and the
  fork workflow passed the Windows build and native CTest target on commit
  `32a265a5078ce8d1023ec2dc73488db2437996f4`.
- [x] 4.4 Record every verification result, including unavailable release-gate
  platforms, the final fork SHA, and the rollback evidence; mark completed task
  checkboxes only after the corresponding checks pass.
