// 定义系统媒体会话的应用拥有边界，不依赖任何具体媒体插件。

import 'dart:async';

import 'package:layered_audio/core/errors/application_failure.dart';

import 'system_media_models.dart';

/// 系统媒体 play/pause 回调的插件中立签名。
typedef SystemMediaCommandCallback = Future<void> Function();

/// 一个活动项目与系统媒体会话之间的不可变绑定描述。
final class SystemMediaSessionBinding {
  /// 创建带 generation、聚合命令回调和状态流的绑定。
  const SystemMediaSessionBinding({
    required this.generation,
    required this.onPlay,
    required this.onPause,
    required this.playbackStates,
  });

  /// 绑定的单调 generation。
  final int generation;

  /// 系统 play 命令应转发到应用聚合 play。
  final SystemMediaCommandCallback onPlay;

  /// 系统 pause 命令应转发到应用聚合 pause。
  final SystemMediaCommandCallback onPause;

  /// 应用聚合状态流；状态本身不包含播放器或插件对象。
  final Stream<SystemMediaPlaybackState> playbackStates;

  /// 与简短状态命名兼容的别名。
  Stream<SystemMediaPlaybackState> get states => playbackStates;

  /// 与远程命令命名兼容的别名。
  SystemMediaCommandCallback get onRemotePlay => onPlay;

  /// 与远程命令命名兼容的别名。
  SystemMediaCommandCallback get onRemotePause => onPause;
}

/// 应用拥有的系统媒体会话边界。
///
/// 实现可以在 infrastructure 中适配任意平台媒体会话库，但 domain 和
/// application 只接触这些值对象、回调和 Stream。实现必须保持 bind 和
/// publish 的 generation 语义，并让 dispose 幂等。
abstract interface class SystemMediaSession {
  /// 初始化底层系统媒体会话。
  Future<void> initialize();

  /// 绑定当前项目的一个活动会话。
  Future<void> bind(SystemMediaSessionBinding binding);

  /// 解除当前绑定；传入 generation 时只解除匹配的绑定。
  Future<void> unbind({int? generation});

  /// 发布一个项目级媒体元数据和聚合状态快照。
  Future<void> publish(ProjectMediaSessionSnapshot snapshot);

  /// 释放底层会话资源；重复调用必须安全。
  Future<void> dispose();
}

/// 将基础设施边界异常翻译为结构化后台媒体失败。
final class BackgroundMediaFailureMapper {
  const BackgroundMediaFailureMapper._();

  /// 翻译初始化边界异常，同时保留安全的平台/操作诊断。
  static BackgroundMediaSessionInitializationFailed initialization({
    required Object error,
    required StackTrace stackTrace,
    required String platform,
    String operation = 'initialize',
    Map<String, String> diagnosticMetadata = const <String, String>{},
  }) {
    return BackgroundMediaSessionInitializationFailed(
      platform: platform,
      operation: operation,
      diagnosticMetadata: diagnosticMetadata,
      cause: error,
      stackTrace: stackTrace,
    );
  }

  /// 翻译系统命令边界异常；健康的应用会话不因单次命令失败而丢失。
  static BackgroundMediaCommandFailed command({
    required Object error,
    required StackTrace stackTrace,
    required String platform,
    required String command,
    Map<String, String> diagnosticMetadata = const <String, String>{},
  }) {
    if (error is BackgroundMediaCommandFailed) {
      return error;
    }
    return BackgroundMediaCommandFailed(
      platform: platform,
      operation: command,
      command: command,
      diagnosticMetadata: diagnosticMetadata,
      cause: error,
      stackTrace: stackTrace,
    );
  }

  /// 将没有更具体类型的系统媒体失败转换为不可用失败。
  static BackgroundMediaSessionUnavailable unavailable({
    required String platform,
    required String operation,
    Map<String, String> diagnosticMetadata = const <String, String>{},
  }) {
    return BackgroundMediaSessionUnavailable(
      platform: platform,
      operation: operation,
      diagnosticMetadata: diagnosticMetadata,
    );
  }
}
