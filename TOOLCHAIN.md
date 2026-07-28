# Layered Audio 工具链与平台门禁

本项目固定使用 Flutter 3.38.10 stable 及其 bundled Dart 3.10.9。Dart
SDK 约束保持在 `>=3.10.9 <3.11.0`，以避免解析到未验证的 SDK。

发布门禁：

- iOS 与 macOS：release-gating target；已在 iPhone 13 mini（iOS 17.2 模拟器）完成 iOS simulator 构建，macOS 主机也已完成应用构建，真实播放器矩阵仍待验证。
- Windows 10/11 x64：release-gating target；需记录操作系统、架构和后端。
- Windows ARM64：本 MVP 明确 deferred/unverified，不宣称支持。
- Android、Linux：按声明的能力和本地可用环境验证，不反向改变主架构。
- Web：保证 core/basic UI/tests 可编译；本地媒体只允许 capability-gated 的
  session-only 实验行为，不承诺持久化媒体或浏览器重启恢复。

## CI matrix

| Target | Required gate | Current evidence |
| --- | --- | --- |
| iOS | release-gating | `flutter build ios --simulator` 已在 iPhone 13 mini / iOS 17.2 simulator 通过；真实 1/4/8 播放器矩阵待验证 |
| macOS | release-gating | 已执行 `flutter build macos`；真实 1/4/8 播放器矩阵待验证 |
| Windows 10/11 x64 | release-gating | 待 Windows x64 主机记录 |
| Android | capability-gated | 按本地 SDK 可用性记录 |
| Linux | capability-gated | 按原生依赖与后端结果记录 |
| Web | core/basic UI/test only | 不作为 native audio 证据 |
| Windows ARM64 | deferred | MVP 不验证、不宣称 |
