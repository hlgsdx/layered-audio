import 'dart:io';

import 'package:just_audio_media_kit/just_audio_media_kit.dart';

/// 仅在 Linux 上注册 media_kit；Windows 使用自动注册的 WinRT 插件。
void initializeJustAudioBackend() {
  if (Platform.isLinux) {
    JustAudioMediaKit.ensureInitialized(linux: true, windows: false);
  }
}
