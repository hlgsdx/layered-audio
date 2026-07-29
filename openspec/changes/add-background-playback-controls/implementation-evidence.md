# Feasibility gate evidence

Date: 2026-07-29 (Asia/Shanghai)

Change: `add-background-playback-controls`

This record began as the executable/static evidence for tasks 1.1–1.4 and
6.1–6.3. It now also records the subsequent Dart implementation, local
regression/build results, and a user-reported iOS audio-session A/B result.
No complete physical-device acceptance matrix is implied.

## OpenSpec state

- `openspec status --change "add-background-playback-controls" --json`
  reported schema `spec-driven`, all proposal/design/spec/tasks artifacts
  present, and `isComplete: true` for planning artifacts.
- `openspec instructions apply --change "add-background-playback-controls" --json`
  reports 42 total tasks, 27 complete, and 15 remaining at the time of this
  update.
- The remaining physical-device, Android-gate, performance, metrics, and
  broader integration task lines remain unchecked.
- `openspec validate --all --strict --no-interactive` passed all 3 local
  changes.

## Toolchain and device availability

- Flutter: 3.38.10 stable, framework revision `c6f67dede3`.
- Dart: 3.10.9 stable, `macos_arm64`.
- Host: macOS 13.6.1, Darwin arm64.
- Xcode: 15.2 (build 15C500b); iOS SDK 17.2.
- CocoaPods: 1.16.2.
- Flutter's pinned Android constants: compile SDK 36, target SDK 36, min SDK
  24 (`/opt/flutter/packages/flutter_tools/lib/src/android/gradle_utils.dart`).
- Android SDK was not installed/configured; `adb` was not present.
- `flutter devices` found only an iPhone 13 mini iOS 17.2 Simulator and the
  macOS desktop target. No physical iPhone or Android device was available.
- The local environment had no physical iPhone or Android device, so the
  complete iOS/Android acceptance matrices were not executed here. The user
  separately reported a successful iOS A/B test with the non-mixable policy;
  device model, OS version, build number, and one/four/eight-track matrix were
  not recorded in this workspace. That report is recorded below as policy
  compatibility evidence, not as the complete release-gate result.

## Dependency resolution: `audio_service 0.18.19`

`pubspec.yaml` now contains the exact direct dependency:

```yaml
audio_service: 0.18.19
```

`flutter pub get` completed with exit 0 and reported `Changed 9
dependencies!`. It resolved `audio_service 0.18.19` without changing any
previously pinned package version. The newly added lockfile entries are:

| Package | Lock version | Role | Lock SHA-256 |
| --- | ---: | --- | --- |
| `audio_service` | 0.18.19 | direct main | `95f3267f3449eb5cf71c8fcf1d556f57af1e898e2dc5815fb168d1843653edb7` |
| `audio_service_platform_interface` | 0.1.3 | transitive | `6283782851f6c8b501b60904a32fc7199dc631172da0629d7301e66f672ab777` |
| `audio_service_web` | 0.1.4 | transitive | `b8ea9243201ee53383157fbccf13d5d2a866b5dda922ec19d866d1d5d70424df` |
| `flutter_cache_manager` | 3.4.2 | transitive | `1de7849213b4c73c85aca7e0ac687a9a5d82ccdb594366b9dcc26cb6a2189cd2` |
| `sqflite` | 2.4.2+1 | transitive | `564cfed0746fe53140c23b70b308e045c3b31f17778f2f326ccb7d804ea0250a` |
| `sqflite_android` | 2.4.2+3 | transitive | `881e28efdcc9950fd8e9bb42713dcf1103e62a2e7168f23c9338d82db13dec40` |
| `sqflite_common` | 2.5.8 | transitive | `1581ffbf7a0e333b380d6a30737d78516b826cb35beb7fb0bf8a3ea0c678b465` |
| `sqflite_darwin` | 2.4.2 | transitive | `279832e5cde3fe99e8571879498c9211f3ca6391b0d818df4e17d9fff5c6ccb3` |
| `sqflite_platform_interface` | 2.4.0 | transitive | `8dd4515c7bdcae0a785b0062859336de775e8c65db81ae33dd5445f35be61920` |

The direct dependency edges declared by `audio_service` are:

- `audio_service_platform_interface ^0.1.3`
- `audio_service_web ^0.1.4`
- `audio_session >=0.1.25 <0.3.0` (resolved to the existing direct
  `audio_session 0.2.4`)
- `rxdart >=0.26.0 <0.29.0` (resolved to the existing `0.28.0`)
- `flutter_cache_manager ^3.3.1` (resolved to new `3.4.2`)
- `clock ^1.1.0`, `js >=0.6.3 <0.8.0`, and Flutter SDK
  `flutter_web_plugins` SDK dependencies (all compatible with the existing
  graph).

The new transitive native/storage branch is
`flutter_cache_manager -> sqflite -> sqflite_android/sqflite_darwin`, plus
`sqflite_common` and `sqflite_platform_interface`. `flutter pub deps
--style=compact` was used to inspect the complete resolved graph. The resolver
also reported 40 packages with newer versions incompatible with the existing
constraints; no upgrade was requested.

## SDK, platform, license, and build inventory

### `audio_service 0.18.19`

- Published constraints from the cached package: Dart `^3.6.0`, Flutter
  `>=3.27.0`; compatible with Dart 3.10.9 and Flutter 3.38.10.
- Declared Flutter plugin platforms: Android, iOS, macOS, and Web. Its README
  describes Linux support only through the separate `audio_service_mpris`
  package; no Linux plugin is declared by this package.
- Android native module: compile SDK 35, min SDK 19, Java 17; dependencies
  `androidx.media:media:1.7.0` and `androidx.core:core:1.13.1`.
- Darwin podspec: iOS deployment target 12.0 and macOS deployment target
  10.14. The app's iOS deployment target is 13.0, so the iOS floor is
  compatible.
- Native/build impact: adds the Android media service, MediaSession,
  notification, media-button receiver, and Flutter-engine lifecycle code; the
  package does not add an audio codec library. Its cache-manager dependency
  adds `sqflite` Android/Darwin native SQLite plugin code, which is an
  additional native database surface alongside the app's existing SQLite
  dependencies.
- License: MIT (`audio_service`, `audio_service_platform_interface`, and
  `audio_service_web`).

### Added transitive packages

- `flutter_cache_manager 3.4.2`: MIT; supports Android, iOS, Linux, macOS,
  Web, and Windows; uses `path_provider`, HTTP/cache files, and `sqflite`.
- `sqflite 2.4.2+1`: BSD 2-Clause; Android/iOS/macOS facade.
- `sqflite_android 2.4.2+3`: BSD 2-Clause; Android plugin; requires Flutter
  `>=3.38.0` and Dart `^3.10.0`, satisfied by this toolchain.
- `sqflite_darwin 2.4.2`: BSD 2-Clause; iOS/macOS plugin.
- `sqflite_common 2.5.8`, `sqflite_platform_interface 2.4.0`: BSD 2-Clause;
  Dart/common and Flutter interface layers.

The license inventory above covers every newly introduced lockfile entry; the
other packages in those edges were already present in the project lockfile.

### Target-SDK implications

The `audio_service 0.18.19` README requires `WAKE_LOCK` and
`FOREGROUND_SERVICE`, and explicitly calls for `FOREGROUND_SERVICE_MEDIA_PLAYBACK`
when targeting SDK 34. This project resolves Flutter's target SDK to 36, so
the media-playback permission is included. The dependency's Android library
itself compiles at SDK 35/min SDK 19; the app remains at Flutter's target 36,
min 24.

No design deviation was found in the selected package/version. The extra
sqflite/cache-manager native graph is a recorded build impact, not a change to
the approved application architecture.

## Platform configuration and static evidence

### iOS

- `ios/Runner/Info.plist` adds only:

  ```xml
  <key>UIBackgroundModes</key>
  <array>
    <string>audio</string>
  </array>
  ```

- `plutil -lint ios/Runner/Info.plist` passed.
- `plutil -extract UIBackgroundModes json -o - ios/Runner/Info.plist` returned
  `["audio"]`.
- `flutter build ios --no-codesign` initially hit a CocoaPods/Ruby locale
  normalization error. The retry with `LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8`
  passed and produced `build/ios/iphoneos/Runner.app`.
- The built bundle's Info.plist passed `plutil -lint`, retained bundle id
  `io.github.hlgsdx.layeredaudio`, and returned `UIBackgroundModes=["audio"]`.
  `otool -L` showed the linked `audio_service.framework`.
- The application-owned audio policy now configures
  `AudioSessionConfiguration.music()` without iOS `mixWithOthers`, allowing
  reliable Now Playing controls while the independent project players mix
  within the application. Android retains
  `androidWillPauseWhenDucked: false`. Track players disable just_audio's
  independent interruption listener so the aggregate coordinator is the sole
  interruption owner.
- The local build is static/no-codesign evidence only. The user-reported
  result covers background playback and Control Center/lock-screen play/pause;
  media-button, interruption, internal one/four/eight-track, and performance
  acceptance remain incomplete in the recorded matrix.

### User-reported iOS A/B result

- The user tested the signed iOS build on a physical device after removing
  `mixWithOthers` from the iOS audio-session configuration.
- The Control Center/lock-screen Now Playing surface appeared normally and
  exposed play/pause while audio continued in the background.
- This confirms the selected non-mixable iOS configuration is required for the
  tested system-control path. It does not record device/OS/build metadata or
  complete the one/four/eight-track, media-button, interruption, route-loss, or
  four-long-track acceptance matrix.

### Android

`android/app/src/main/AndroidManifest.xml` now contains the package-documented
configuration using the existing application id `io.github.hlgsdx.layeredaudio`:

- `WAKE_LOCK`
- `FOREGROUND_SERVICE`
- `FOREGROUND_SERVICE_MEDIA_PLAYBACK`
- `com.ryanheise.audioservice.AudioServiceActivity` as the existing launcher
  Activity integration
- `com.ryanheise.audioservice.AudioService`, exported, with
  `android:foregroundServiceType="mediaPlayback"` and the
  `android.media.browse.MediaBrowserService` intent filter
- `com.ryanheise.audioservice.MediaButtonReceiver`, exported, with the
  `android.intent.action.MEDIA_BUTTON` intent filter

`xmllint --noout android/app/src/main/AndroidManifest.xml` passed, and static
`rg` checks confirmed all permissions, classes, exported flags, service type,
media-button action, and application id. No battery-optimization exemption,
boot, or silent keep-alive permission is present.

`flutter build apk --debug` was executed and failed before compilation with
`No Android SDK found`; therefore no merged-manifest or Android binary result
is claimed. `adb devices -l` was unavailable because `adb` is not installed.

## Android 12+ lifecycle gate (task 6.3)

The cached `audio_service 0.18.19` README and Java source were inspected:

- playback calls `startForegroundService` and `startForeground`, acquires a
  wake lock, and builds the media notification;
- the default `androidStopForegroundOnPause` is `true`, so pause exits the
  foreground state and a later restart is subject to Android 12+ background
  foreground-service start restrictions;
- the README documents the possible `ForegroundServiceStartNotAllowedException`
  and offers either keeping the service foreground or requesting a battery
  optimization exemption;
- this change does not request a battery-optimization exemption. The adapter
  uses `androidStopForegroundOnPause: false` to avoid requiring a background
  foreground-service restart after remote pause. Runtime start/restart,
  paused-service behavior, Activity detachment, force-stop, reboot, task
  removal, OEM behavior, and long-idle behavior remain unexecuted/unverified.

This is an explicit Android release gate, not a pass claim.

## Multi-player spike decision

- Dependency resolution and native registration are feasible for the selected
  `audio_service 0.18.19`; the iOS no-codesign build, macOS build, and Web
  build completed.
- The required disposable one/four/eight-player iOS physical harness was not
  built or run in this workspace because no physical iPhone is available. The
  implemented fake coordinator/bootstrap coverage exercises one, four, and
  eight independent players, generation binding, remote aggregate commands,
  and disposal. The user-reported A/B result confirms Now Playing visibility
  with the non-mixable policy, but does not replace the complete physical
  matrix.
- The analogous Android harness/emulator spike was not run because Android
  SDK/adb are unavailable; no Android hardware result is claimed.
- The selected dependency and platform declarations match `design.md`; no
  alternate package/version was selected, so no proposal/design/spec/task
  re-approval was triggered.

## Commands executed and results

| Command | Result |
| --- | --- |
| `openspec status --change "add-background-playback-controls" --json` | pass; planning artifacts complete, 27/42 implementation tasks complete and 15 remaining |
| `openspec instructions apply --change "add-background-playback-controls" --json` | pass; 27/42 tasks complete, 15 remaining |
| `flutter --version` / `dart --version` | pass; Flutter 3.38.10 / Dart 3.10.9 |
| `flutter doctor -v` / `flutter devices` | pass with Android SDK missing; simulator only, no physical device |
| `adb devices -l` | unavailable: `adb: command not found` |
| `flutter pub get` | pass; resolved `audio_service 0.18.19`, added 9 lock entries |
| `flutter pub deps --style=compact` | pass; dependency graph recorded above |
| `plutil -lint ios/Runner/Info.plist` | pass |
| `xmllint --noout android/app/src/main/AndroidManifest.xml` | pass |
| `flutter build ios --no-codesign` | first attempt blocked by locale; UTF-8 retry and post-policy-change rerun passed |
| `LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 flutter build macos` | pass; native SQLite emitted compiler warnings only |
| `LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 flutter build web` | pass; wasm dry-run/font warnings only |
| `flutter build apk --debug` | blocked before build: Android SDK not found |
| `dart format --output=none --set-exit-if-changed .` | pass; 102 files checked |
| `flutter analyze` | pass; no issues found |
| `flutter test` | pass; all 180 tests passed |
| `openspec validate --all --strict --no-interactive` | pass; 3/3 changes validated |

Additional implementation verification:

| Command | Result |
| --- | --- |
| `LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 flutter build ios --no-codesign` | pass; `build/ios/iphoneos/Runner.app` produced |
| `LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 flutter build macos` | pass |
| `LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 flutter build web` | pass |
| `plutil -lint` and built iOS `UIBackgroundModes` inspection | pass; `audio` only |
| `xmllint --noout android/app/src/main/AndroidManifest.xml` | pass |
| `flutter build apk --debug` | blocked before compilation: Android SDK not found |
| `adb devices -l` | unavailable: `adb: command not found` |

The unavailable Android SDK/adb and physical-device acceptance are recorded as
explicit release gates; no unexecuted device behavior is claimed as passing.
