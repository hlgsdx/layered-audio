# 依赖、许可证与后端门禁

本文件记录 `bootstrap-local-multitrack-player` 的依赖解析结果。版本约束
按 Flutter 3.38.10 / Dart 3.10.9 选择，最终解析版本以 `pubspec.lock` 为准。

## 直接依赖决策

| Package | Requested version | Scope | License / platform note | Gate |
| --- | ---: | --- | --- | --- |
| `flutter_riverpod` | 3.3.2 | application/presentation | MIT；无代码生成 | resolver + tests |
| `just_audio` | 0.10.6 | infrastructure adapter | MIT；移动端/Web API | iOS/macOS/Android player matrix |
| `just_audio_windows` | 0.2.3 | Windows MVP adapter | MIT；WinRT MediaPlayer，由 Flutter 原生插件注册 | Windows 10/11 x64 codec/lifecycle matrix |
| `just_audio_media_kit` | 2.1.0 | Linux adapter | Unlicense wrapper；native media libraries需单独审计，Linux 启动时显式注册 | native binary/license/soak gate |
| `drift` | 2.28.0 | persistence | MIT | generation + migration tests |
| `drift_flutter` | 0.2.7 | Web-only conditional opener | MIT；Web 需要 sqlite3.wasm/worker assets；原生使用 Drift 的 `NativeDatabase` 以避开该版本与 Drift 2.28 的 API 不匹配 | Web capability gate |
| `drift_dev` | 2.28.0 | dev-only generation | MIT | Dart 3.10 generation gate |
| `build_runner` | 2.4.14 | dev-only generation | BSD-3-Clause | deterministic generation gate |
| `path_provider` | 2.1.6 | native managed storage | BSD-3-Clause | native directory gate |
| `path` | 1.9.1 | managed locator and filename handling | BSD-3-Clause | bounded path allocation |
| `file_selector` | 1.1.0 | local file picker | BSD-3-Clause | cancellation/multi-select gate |
| `audio_session` | 0.2.4 | native audio policy adapter | MIT | policy-fidelity gate |

设计表记录的 Drift 2.34.x 在 Flutter SDK 锁定的 `test_api` 版本下无法与
Dart 3.10.9 的严格测试解析同时满足；当前先采用对齐的 `2.28.0`。此外，
`drift_flutter 0.2.7` 的原生实现调用了 Drift 2.28 尚未提供的参数，因此原生
连接采用条件实现，Web 仍保留 `drift_flutter` 的实验性 WASM 入口；后续升级
必须重新运行生成和迁移验证。

所有具体音频包都必须停留在 `infrastructure`，应用契约只依赖
`TrackPlayer`、`PlayableSource` 与 `TrackPlaybackSnapshot`。没有把插件类型
暴露给领域层，也没有加入 `audio_service`、网络播放或视频依赖。

## 许可证与平台证据状态

- `pubspec.lock` 是本项目的可复现解析输入。
- 直接依赖的许可证和平台信息来自设计阶段的 2026-07-28 review；发布前
  仍需对每个传递依赖和 native binary 生成机器可读清单。
- Windows 代码路径选择 `just_audio_windows`，不在启动时注册 media_kit；Linux 代码路径
  通过基础设施条件文件调用 `JustAudioMediaKit.ensureInitialized`。
- `just_audio_media_kit` 的 native FFmpeg/媒体库许可、分发方式、架构和包体积仍是
  Linux gate，不能仅依据 pub.dev badge 通过。
- Windows 10/11 x64 是唯一 Windows MVP gate；Windows ARM64 明确 deferred、
  unverified。当前 macOS 主机不能替代 Windows x64 证据。

## 平台证据矩阵

| Platform | Dependency resolution | Real-player evidence | Current status |
| --- | --- | --- | --- |
| iOS | resolved locally | iPhone 13 mini / iOS 17.2 simulator build passed; real player matrix not executed | release gate pending |
| macOS | resolved locally | no 1/4/8-player matrix yet | release gate pending |
| Windows 10/11 x64 | resolved locally | no Windows host | release gate pending |
| Linux | resolved locally | no native soak | capability-gated/pending |
| Android | resolved locally | no device matrix | capability-gated/pending |
| Web | resolved locally | no durable media claim | experimental/session-only only |

未执行的设备、操作系统、编解码器或 native allocator 验证保持为 pending，
不会被单元测试或 `flutter analyze` 结果替代。
