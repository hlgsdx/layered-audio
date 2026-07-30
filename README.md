# 叠声 / Layered Audio

`layered_audio` 是一个 local-first 的跨平台多轨音频播放器。

当前仓库处于脚手架阶段，后续实现会按 `lib/features` 的领域、应用、
基础设施和展示边界推进。

## 本地依赖初始化

Windows 音频插件来自固定 commit 的 Git submodule。首次克隆后先执行：

```sh
git submodule update --init --recursive
flutter pub get
tool/verify_windows_plugin_source.sh
```

主项目的格式检查范围是 `lib test tool`；submodule 中未使用的 sibling
package 不属于应用源码检查范围。

插件来源、fork 更新、验证和回滚说明见
[`docs/third-party/just_audio_windows.md`](docs/third-party/just_audio_windows.md)。
