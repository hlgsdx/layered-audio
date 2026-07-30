# `just_audio_windows` source ownership

Layered Audio uses the Windows package from the owned fork
[`hlgsdx/just_audio_windows`](https://github.com/hlgsdx/just_audio_windows),
which is a `just_audio` monorepo. The application consumes only the nested
`just_audio_windows/` package; the fork's sibling packages are not application
dependencies.

## Pinned source

- Submodule path: `third_party/just_audio_windows`
- Package path: `third_party/just_audio_windows/just_audio_windows`
- Fork URL: `https://github.com/hlgsdx/just_audio_windows.git`
- Fork branch: `layered-audio-windows`
- Selected commit: `b5f1b02c6dec5067646ca86d417eddef81cdb3b8`
- Package version: `just_audio_windows` 0.2.3
- Upstream base: `974d4cd07a30b1c1433a1a17fc36da34bafbcd1b`
- License: MIT; retain the fork's `LICENSE` and upstream attribution.

The selected fork commit owns the Windows duration and platform-threading
patch. It includes positive WinRT duration normalization, per-source duration
state, duration-change subscription cleanup, FIFO dispatch through the Flutter
Windows top-level window boundary, and focused native duration/URI tests.

## Checkout

After cloning the application, initialize the submodule before resolving Dart
dependencies:

```sh
git submodule update --init --recursive
flutter pub get
tool/verify_windows_plugin_source.sh
```

The parent `pubspec.yaml` intentionally keeps `just_audio` 0.10.6 from pub.dev
and overrides only `just_audio_windows` to the nested package path.

The fork contains an entire monorepo, so the parent analyzer and formatter
exclude `third_party/just_audio_windows/**`; the application checks only its
own `lib`, `test`, and `tool` directories.

## Updating the fork

Fork updates are explicit and must be reviewed together with Windows build and
native-test evidence:

```sh
git -C third_party/just_audio_windows fetch origin
git -C third_party/just_audio_windows checkout <reviewed-commit-sha>
git add third_party/just_audio_windows
flutter pub get
tool/verify_windows_plugin_source.sh
```

Do not update the parent gitlink to the fork's moving branch without recording
the resulting full commit SHA. Do not update or override the fork's sibling
`just_audio`, `just_audio_web`, or other package directories.

## Verification

From the application root:

```sh
flutter pub get
flutter build windows
cmake --build build/windows/x64 --config Debug --target just_audio_windows_test
ctest --test-dir build/windows/x64/plugins/just_audio_windows -C Debug
```

The native test target is enabled with
`-Dinclude_just_audio_windows_tests=ON` when configuring the Windows CMake
build. The normal application build does not download GoogleTest.

The project release gates also require the existing Windows one/four/eight
independent-player compatibility runs. A platform gate unavailable on the
current host must be recorded as unavailable rather than reported as passing.

## Migration verification evidence

The migration was checked on the current macOS host as follows:

- Fork package `flutter pub get` and `flutter analyze`: passed.
- Parent `flutter pub get`: passed; `just_audio_windows` resolves from the
  nested path and `just_audio` remains hosted at 0.10.6.
- Fresh-checkout submodule initialization and source check: passed at
  `b5f1b02c6dec5067646ca86d417eddef81cdb3b8`.
- Parent scoped formatter (`lib test tool`), `flutter analyze`, and
  `flutter test`: passed.
- `openspec validate --all --strict --no-interactive`: passed.
- `dart format --output=none --set-exit-if-changed .` is not a valid parent
  check after this monorepo submodule is initialized because it traverses
  unused sibling packages; the scoped formatter is the documented/CI check.
- Windows 10/11 x64 verification was confirmed successful after implementation.
  The fork workflow also passed `flutter build windows --debug`, the native
  `just_audio_windows_test` target, and CTest on commit
  `32a265a5078ce8d1023ec2dc73488db2437996f4`:
  [final target-branch run](https://github.com/hlgsdx/just_audio_windows/actions/runs/30629785500).

## Rollback

Revert the parent commit that adds the submodule and nested path override. The
previous tracked vendor copy and root path override can then be restored from
the parent repository history. No application data or database migration is
required.
