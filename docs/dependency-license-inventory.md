# OpenSpec 2.3 依赖与许可证清单

审核日期：2026-07-28

本清单对应 `bootstrap-local-multitrack-player` 的任务 2.3，只记录当前
`pubspec.yaml`、`pubspec.lock`、Flutter 插件包的 `pubspec.yaml`/README 和本机
Pub 缓存中的许可证文件。它不是最终发布包的 NOTICE 文件；原生二进制、操作
系统组件和后续新增依赖仍需在对应平台发布审计中补证。

## 结论与门禁

当前锁定的 Dart/Flutter 包未发现 GPL、LGPL、AGPL 或未知的包级许可证。包级
许可证主要是 MIT、BSD-3-Clause、Apache-2.0 和 Unlicense，原则上符合本项目
的再分发目标。

但包级许可证不能替代原生媒体库和构建时下载制品的审计。以下项目在证据补齐
前视为阻断项，不得据此宣称 Windows/Linux 或 native 数据库发布门禁已通过：

| 项目 | 当前判定 | 阻断原因 |
| --- | --- | --- |
| `just_audio_media_kit` 2.1.0 | 阻断，暂不作为已选后端 | README 要求额外加入 `media_kit_libs_linux` 与 `media_kit_libs_windows_audio`；二者均不在当前 `pubspec.lock`，本机缓存也没有对应包，故没有版本、哈希、原生库许可证和架构证据。Linux 还可能使用发行版提供的 `libmpv`/`mpv`，其发布边界未确认。 |
| `sqlite3_flutter_libs` 0.5.42 的 native 制品 | 原生发布证据待补，暂不视为清关 | 包本身带 MIT `LICENSE`，但 README 明确会打包 native SQLite。当前包通过 Android Maven artifact 和 CMake 下载/编译 SQLite；Pub 缓存没有最终 `.so`/`.dll`/`.dylib`，也没有随包提供完整的上游 SQLite/构建制品归档证据。 |
| Windows ARM64 | 未声明、未验证 | OpenSpec 只接受 Windows 10/11 x64；当前没有 ARM64 后端、包体或许可证证据。 |

因此，本次清单完成的是“解析依赖和包内许可证可见性”审计，不会把上述缺失
的 native 证据当作通过，也没有修改依赖版本或选择后端。

`flutter pub deps --style=compact` 已在 Flutter 3.38.10 / Dart 3.10.9 下成功
执行，输出与本清单的 lockfile 版本统计一致。

## 解析输入与统计

| 项目 | 结果 |
| --- | --- |
| SDK 约束 | `>=3.10.9 <3.11.0` |
| 预期工具链 | Flutter 3.38.10 stable / bundled Dart 3.10.9 |
| `pubspec.lock` hosted 条目 | 133 |
| `pubspec.lock` Flutter SDK 条目 | 4：`flutter`、`flutter_test`、`flutter_web_plugins`、`sky_engine` |
| hosted 直接依赖 | 14 |
| hosted 传递依赖 | 119 |
| lockfile 是否保留 | 是；每个 hosted 条目含 Pub hosted URL 和 SHA-256 |

直接依赖版本以 `pubspec.lock` 为准；其中 `*` 表示 hosted 直接依赖：

| Package | 版本 | 作用/平台元数据 | 许可证与当前门禁 |
| --- | ---: | --- | --- |
| `audio_session`* | 0.2.4 | Android、iOS、macOS、Web 插件 | MIT；包级清晰，平台行为仍需目标平台验证 |
| `build_runner`* | 2.4.14 | 仅开发期生成工具 | BSD-3-Clause；不进入运行时发布包 |
| `drift`* | 2.28.0 | Dart/Flutter 持久化核心 | MIT；包级清晰 |
| `drift_dev`* | 2.28.0 | 仅开发期 Drift 生成器 | MIT；不进入运行时发布包 |
| `drift_flutter`* | 0.2.7 | Flutter 数据库打开器，Web 条件入口 | MIT；native SQLite 制品另见阻断项 |
| `file_selector`* | 1.1.0 | Android、iOS、Linux、macOS、Web、Windows 文件选择器聚合包 | BSD-3-Clause；各平台实现均为 Flutter Authors 许可 |
| `flutter_lints`* | 6.0.0 | 仅开发期 lint 规则 | BSD-3-Clause；不进入运行时发布包 |
| `flutter_riverpod`* | 3.3.2 | Android、iOS、Linux、macOS、Windows 状态管理 | MIT；无 native 媒体制品 |
| `just_audio`* | 0.10.6 | Android、iOS、macOS、Web 核心插件；Linux/Windows 需 federated 实现 | MIT；缓存 `LICENSE` 是包级主证据。现有 `docs/dependency-review.md` 中的 Apache-2.0 标注与该文件不一致，发布审计应以缓存 `LICENSE` 为准。 |
| `just_audio_media_kit`* | 2.1.0 | Linux/Windows `media_kit` 绑定候选 | Unlicense；包装器本身清晰，但 `media_kit` 和其 native `libmpv` 制品尚未清关，当前阻断 |
| `just_audio_windows`* | 0.2.3 | Windows WinRT `MediaPlayer` 实现 | MIT；使用 Windows 系统 MediaPlayer，不等同于已完成 Windows x64 功能/分发验证 |
| `path`* | 1.9.1 | 路径和文件名处理 | BSD-3-Clause；包级清晰 |
| `path_provider`* | 2.1.6 | Android、iOS、Linux、macOS、Windows 应用目录 | BSD-3-Clause；各平台实现均为 Flutter Authors 许可 |
| `test`* | 1.26.3 | 仅开发期测试框架 | BSD-3-Clause；不进入运行时发布包 |

Flutter SDK 条目不是 hosted package，按本机 SDK 文件核对：

| Lock 条目 | 版本 | 许可证证据 |
| --- | ---: | --- |
| `flutter` | 0.0.0 | `/opt/flutter/LICENSE`，BSD-3-Clause 风格条款 |
| `flutter_test` | 0.0.0 | 随 Flutter SDK 分发，使用 `/opt/flutter/LICENSE` |
| `flutter_web_plugins` | 0.0.0 | 随 Flutter SDK 分发，使用 `/opt/flutter/LICENSE` |
| `sky_engine` | 0.0.0 | `/opt/flutter/bin/cache/dart-sdk/LICENSE`，BSD-3-Clause 风格条款 |

## 完整 hosted 传递清单

以下列表覆盖 `pubspec.lock` 中的 133 个 hosted 条目。每个条目均在本机
`/Users/asahi/.pub-cache/hosted/pub.dev/<package>-<version>/LICENSE` 找到顶层
许可证文件；`*` 表示直接依赖。包名和版本保持 lockfile 原样。

### BSD-3-Clause：101 个

```text
_fe_analyzer_shared@85.0.0; analyzer@7.7.1; args@2.7.0; async@2.13.1;
boolean_selector@2.1.2; build@2.4.2; build_config@1.1.2; build_daemon@4.1.2;
build_resolvers@2.4.4; build_runner@2.4.14*; build_runner_core@8.0.0;
built_collection@5.1.1; built_value@8.12.6; characters@1.4.0; charcode@1.4.0;
checked_yaml@2.0.4; cli_config@0.2.0; cli_util@0.4.2; code_assets@1.2.1;
code_builder@4.11.1; collection@1.19.1; convert@3.1.2; coverage@1.15.1;
cross_file@0.3.5+4; crypto@3.0.7; dart_style@3.1.1; ffi@2.2.0; file@7.0.1;
file_selector@1.1.0*; file_selector_android@0.5.2+6; file_selector_ios@0.5.3+5;
file_selector_linux@0.9.4; file_selector_macos@0.9.5;
file_selector_platform_interface@2.7.0; file_selector_web@0.9.5;
file_selector_windows@0.9.3+5; fixnum@1.1.1; flutter_lints@6.0.0*;
frontend_server_client@4.0.0; glob@2.1.3; graphs@2.3.2; hooks@2.0.2;
http@1.6.0; http_multi_server@3.2.2; http_parser@4.1.2; io@1.0.5;
jni@1.0.2; jni_flutter@1.0.2; jni_util@1.0.0; js@0.7.2;
json_annotation@4.12.0; leak_tracker@11.0.2;
leak_tracker_flutter_testing@3.0.10; leak_tracker_testing@3.0.2; lints@6.1.0;
logging@1.3.0; matcher@0.12.17; meta@1.17.0; mime@2.0.0;
objective_c@9.5.0; package_config@2.2.0; path@1.9.1*; path_provider@2.1.6*;
path_provider_android@2.3.1; path_provider_foundation@2.6.0;
path_provider_linux@2.2.2; path_provider_platform_interface@2.1.3;
path_provider_windows@2.3.0; platform@3.1.6; plugin_platform_interface@2.1.8;
pool@1.5.2; pub_semver@2.2.0; pubspec_parse@1.5.0; recase@4.1.0;
record_use@0.6.0; shelf@1.4.2; shelf_packages_handler@3.0.2;
shelf_static@1.1.3; shelf_web_socket@2.0.1; source_gen@2.0.0;
source_map_stack_trace@2.1.2; source_maps@0.10.13; source_span@1.10.2;
stack_trace@1.12.1; stream_channel@2.1.4; stream_transform@2.1.1;
string_scanner@1.4.1; term_glyph@1.2.2; test@1.26.3*; test_api@0.7.7;
test_core@0.6.12; timing@1.0.2; typed_data@1.4.0; vector_math@2.2.0;
vm_service@15.2.0; watcher@1.2.1; web@1.1.1; web_socket@1.0.1;
web_socket_channel@3.0.3; webkit_inspection_protocol@1.2.1;
xdg_directories@1.1.0
```

### MIT：25 个

```text
audio_session@0.2.4*; drift@2.28.0*; drift_dev@2.28.0*; drift_flutter@0.2.7*;
flutter_riverpod@3.3.2*; just_audio@0.10.6*;
just_audio_platform_interface@4.6.0; just_audio_web@0.4.16;
just_audio_windows@0.2.3*; media_kit@1.2.6; node_preamble@2.0.2;
petitparser@7.0.2; posix@6.5.2; riverpod@3.3.2; safe_local_storage@2.0.6;
sqlite3@2.9.4; sqlite3_flutter_libs@0.5.42; sqlparser@0.41.2;
state_notifier@1.0.0; synchronized@3.4.0; universal_platform@1.1.0;
uri_parser@3.0.2; uuid@4.6.0; xml@6.6.1; yaml@3.1.3
```

### Apache-2.0：4 个

```text
clock@1.1.2; fake_async@1.3.3; material_color_utilities@0.11.1;
rxdart@0.28.0
```

### Unlicense：1 个

```text
just_audio_media_kit@2.1.0*
```

### 带额外第三方许可说明的包：2 个

这两个包的主 `LICENSE` 是 MIT，但不能只复制主许可证：

| Package | 额外证据 | 需要保留的内容 |
| --- | --- | --- |
| `archive@4.0.9` | `LICENSE` + `LICENSE-other.md` | zlib.js/JZLib、bzip2/libbzip2、Bouncy Castle 等派生代码的 MIT/BSD 风格条款与版权声明 |
| `image@4.8.0` | `LICENSE` + `LICENSE-other.md` | JPEG、WebP、TIFF、OpenEXR 等派生代码的 Apache-2.0/BSD 风格条款与版权声明 |

## Flutter 插件与平台依赖证据

下表来自本机缓存包的 `pubspec.yaml` plugin/platform 声明和 README。它只
说明包声明了哪些平台，不代表真实设备、架构、编解码器或播放器生命周期已
通过。

| 平台 | 当前锁定的相关依赖 | 本机可确认的元数据 | 未确认/门禁 |
| --- | --- | --- | --- |
| iOS | `just_audio` 0.10.6、`audio_session` 0.2.4、`file_selector_ios` 0.5.3+5、`path_provider_foundation` 2.6.0、`sqlite3_flutter_libs` 0.5.42 | `just_audio`/`audio_session` 声明 iOS 插件；文件选择器和路径插件来自 Flutter 官方 federated 包；SQLite 包声明 shared Darwin plugin；iPhone 13 mini / iOS 17.2 simulator 构建已通过 | 尚未在模拟器或真机执行真实 1/4/8 播放器功能矩阵，SQLite 制品、许可证归档仍待核对 |
| macOS | `just_audio` 0.10.6、`audio_session` 0.2.4、`file_selector_macos` 0.9.5、`path_provider_foundation` 2.6.0、`sqlite3_flutter_libs` 0.5.42 | 包元数据声明 macOS；`just_audio` README 说明本地文件解码依赖正确扩展名；SQLite 包声明 shared Darwin plugin | 本机没有完成真实 1/4/8 播放器、原生制品许可证包和发布 NOTICE 核对 |
| Windows 10/11 x64 | `just_audio_windows` 0.2.3、`file_selector_windows` 0.9.3+5、`path_provider_windows` 2.3.0、`sqlite3_flutter_libs` 0.5.42；`just_audio_media_kit`/`media_kit` 为候选链 | `just_audio_windows` README 明确使用 Windows MediaPlayer；文件/路径/SQLite 插件声明 Windows | 没有 Windows x64 主机；WinRT 的 codec/lifecycle、SQLite DLL 归档和 media_kit fallback 的原生库/许可证均未确认 |
| Linux | `just_audio_media_kit` 2.1.0、`media_kit` 1.2.6、`file_selector_linux` 0.9.4、`path_provider_linux` 2.2.2、`sqlite3_flutter_libs` 0.5.42 | README 明确要求 `media_kit_libs_linux` 或系统 `libmpv`/`mpv`；文件/路径/SQLite 插件声明 Linux | 当前缺少 `media_kit_libs_linux`；发行版 `libmpv` 的来源、版本、codec 配置、allocator、许可证与打包方式都未确认 |
| Android | `just_audio` 0.10.6、`audio_session` 0.2.4、`file_selector_android` 0.5.2+6、`path_provider_android` 2.3.1、`sqlite3_flutter_libs` 0.5.42；`jni`/`jni_flutter`/`jni_util` 为传递桥接包 | 相关插件的 `pubspec.yaml` 均声明 Android；SQLite README 列出 arm64-v8a、armeabi-v7a、x86_64 | 未在 Android 设备/模拟器核对 native 库、Maven artifact 许可证、打包体积和播放器矩阵 |
| Web | `just_audio_web` 0.4.16、`audio_session` 0.2.4、`file_selector_web` 0.9.5、`drift_flutter` 0.2.7、`web` 1.1.1 | `just_audio`/`audio_session`/文件选择器声明 Web；Drift README 说明需要 WASM/worker 资源 | 浏览器 codec、WASM 资源和 session-only 文件播放未作本机证据；不承诺 durable media 或重启恢复 |

## Windows/Linux 媒体库与 native 制品审计

### Windows WinRT 候选

`just_audio_windows` 0.2.3 的 README 说明实现使用 Windows 的
`MediaPlayer`。在当前 lockfile 中没有 FFmpeg、mpv 或其它第三方 Windows 音频
库条目，因此 package-level 清单没有额外的媒体库许可证要列；这不等于已经
验证 Windows 10/11 x64 的 codec、架构和播放器生命周期。

### `media_kit` 候选链

当前 lockfile 只有：

```text
just_audio_media_kit@2.1.0  ->  media_kit@1.2.6
```

`just_audio_media_kit` 的 README 明确要求按平台额外加入：

```text
media_kit_libs_linux
media_kit_libs_windows_audio
```

这两个包没有进入当前 `pubspec.lock`，本机 Pub 缓存也没有对应目录，所以无法
确认版本、SHA-256、libmpv/FFmpeg 原生文件、架构、NOTICE 或再分发条款。Linux
README 还允许使用发行版提供的 `libmpv`/`mpv`；这种系统依赖不属于当前锁文件，
必须由 Linux 打包方案单独声明。结论是：`just_audio_media_kit` 只能保留为
候选依赖，不能作为已清关的 Windows fallback 或 Linux 后端。

### `sqlite3_flutter_libs` 原生链

`drift_flutter@0.2.7` 的传递依赖中包含 `sqlite3@2.9.4` 和
`sqlite3_flutter_libs@0.5.42`。后者的 README 声明会在 Android、iOS、macOS、
Linux、Windows 中包含 native SQLite。缓存包中的构建元数据显示：

- Android 使用 `eu.simonbinder:sqlite3-native-library:3.52.0`；
- Linux/Windows CMake 通过 `https://sqlite.org/2026/sqlite-autoconf-3520000.tar.gz`
  获取 SQLite 源码并编译；
- package 顶层只提供 Simon Binder 的 MIT `LICENSE`，缓存中没有最终原生
  artifact 或完整上游归档。

因此 SQLite 上游的公有领域/版权声明、Maven artifact、下载源码和最终 app
内置文件的对应关系，仍需在 native 发布审计中保存证据。当前不能只凭 Pub
包的 MIT 文件宣布 native 数据库再分发已完成。

## 证据来源、限制与后续要求

本次实际核查的本地文件包括：

- `/Users/asahi/AiCoding/multi-track-player/pubspec.yaml`
- `/Users/asahi/AiCoding/multi-track-player/pubspec.lock`
- `/Users/asahi/AiCoding/multi-track-player/TOOLCHAIN.md`
- `/Users/asahi/.pub-cache/hosted/pub.dev/<package>-<version>/pubspec.yaml`
- `/Users/asahi/.pub-cache/hosted/pub.dev/<package>-<version>/LICENSE`
- 相关 Flutter 插件的 `README.md`、平台 `pubspec.yaml` 和 native 构建脚本
- `/opt/flutter/LICENSE` 与 `/opt/flutter/bin/cache/dart-sdk/LICENSE`

未能在本机确认、因此不能冒充通过的证据：

- `flutter pub deps --style=compact` 已成功执行并输出 Dart 3.10.9、Flutter 3.38.10
  及完整依赖树；本清单以该输出和 `pubspec.lock` 交叉核对。
- `media_kit_libs_linux` 与 `media_kit_libs_windows_audio` 的确切版本、锁文件
  哈希、原生媒体库、FFmpeg/mpv 许可证和架构支持。
- Windows 10/11 x64 的 WinRT、media_kit fallback、SQLite DLL 和最终安装包
  NOTICE；Windows ARM64 明确未验证。
- Linux 发行版 `libmpv`/`mpv`、allocator、codec 构建选项、打包依赖和许可证。
- Android/iOS/macOS 的最终 native SQLite artifact、Maven/CocoaPods/系统库
  归档，以及任何真实设备的音频播放器矩阵。
- Web 的 `sqlite3.wasm`、Drift worker 和浏览器 codec 的发布许可证/资源清单。

本次按用户要求没有运行耗时构建，没有修改 `lib`、`test`、
`openspec/changes/bootstrap-local-multitrack-player/tasks.md`、
`pubspec.yaml` 或 `pubspec.lock`。
