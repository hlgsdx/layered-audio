// 定义与具体音频插件无关的播放器边界，供应用层和基础设施层共同使用。

import 'dart:async';

import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';

/// 已解析、可交给后端加载的媒体来源。
final class PlayableSource {
  /// 创建一个不暴露文件句柄或插件对象的可播放来源。
  const PlayableSource({required this.locator, this.mediaAssetId});

  /// 后端可解析的来源定位信息。
  final String locator;

  /// 可选的持久化媒体资产标识。
  final MediaAssetId? mediaAssetId;
}

/// 本地托管文件的可播放来源，保留资产身份供诊断和持久化映射使用。
final class LocalPlayableSource extends PlayableSource {
  /// 创建一个不携带临时文件句柄的本地可播放来源。
  const LocalPlayableSource({required this.assetId, required super.locator})
    : super(mediaAssetId: assetId);

  /// 对应的持久化媒体资产。
  final MediaAssetId assetId;
}

/// 单轨播放器在应用层可观察到的生命周期阶段。
enum TrackPlaybackPhase {
  idle,
  loading,
  ready,
  buffering,
  playing,
  paused,
  completed,
  stopped,
  failed,
  disposed,
}

/// 单轨播放器的不可变运行时快照。
final class TrackPlaybackSnapshot {
  /// 创建并校验一份播放器快照。
  TrackPlaybackSnapshot({
    required this.trackId,
    required this.phase,
    this.playRequested = false,
    this.position = Duration.zero,
    this.duration,
    this.bufferedPosition,
    this.effectiveVolume = 1.0,
    this.failure,
  }) {
    validatePlaybackPosition(position, duration: duration);
    if (bufferedPosition != null) {
      validatePlaybackPosition(bufferedPosition!, duration: duration);
    }
    Volume.requireFinite(effectiveVolume);
    if (phase == TrackPlaybackPhase.failed && failure == null) {
      throw ArgumentError.value(failure, 'failure', 'failed 阶段必须带有结构化失败');
    }
    if (phase != TrackPlaybackPhase.failed && failure != null) {
      throw ArgumentError.value(failure, 'failure', '非 failed 阶段不能带有结构化失败');
    }
  }

  /// 创建没有媒体来源的初始快照。
  factory TrackPlaybackSnapshot.idle(ProjectTrackId trackId) {
    return TrackPlaybackSnapshot(
      trackId: trackId,
      phase: TrackPlaybackPhase.idle,
    );
  }

  /// 对应的项目轨道标识。
  final ProjectTrackId trackId;

  /// 当前播放阶段。
  final TrackPlaybackPhase phase;

  /// 是否仍有播放意图，尤其用于“缓冲中”状态的聚合计数。
  final bool playRequested;

  /// 当前独立播放位置。
  final Duration position;

  /// 后端已知的独立媒体时长。
  final Duration? duration;

  /// 后端可选提供的缓冲位置。
  final Duration? bufferedPosition;

  /// 主音量、轨道音量与静音状态合成后的实际输出音量。
  final double effectiveVolume;

  /// 当前轨道的结构化失败。
  final ApplicationFailure? failure;

  /// 判断快照是否计入当前播放数量。
  bool get countsAsPlaying =>
      phase == TrackPlaybackPhase.playing ||
      (phase == TrackPlaybackPhase.buffering && playRequested);

  /// 以局部字段创建一份新的快照。
  TrackPlaybackSnapshot copyWith({
    TrackPlaybackPhase? phase,
    bool? playRequested,
    Duration? position,
    Duration? duration,
    Duration? bufferedPosition,
    double? effectiveVolume,
    ApplicationFailure? failure,
    bool clearFailure = false,
  }) => TrackPlaybackSnapshot(
    trackId: trackId,
    phase: phase ?? this.phase,
    playRequested: playRequested ?? this.playRequested,
    position: position ?? this.position,
    duration: duration ?? this.duration,
    bufferedPosition: bufferedPosition ?? this.bufferedPosition,
    effectiveVolume: effectiveVolume ?? this.effectiveVolume,
    failure: clearFailure ? null : (failure ?? this.failure),
  );
}

/// 单个项目轨道的插件中立播放器契约。
abstract interface class TrackPlayer {
  /// 加载来源并恢复到不自动播放的初始位置。
  Future<void> load(
    PlayableSource source, {
    Duration initialPosition = Duration.zero,
  });

  /// 请求此轨道开始播放。
  Future<void> play();

  /// 暂停此轨道并保留当前位置。
  Future<void> pause();

  /// 停止此轨道并采用零位置语义。
  Future<void> stop();

  /// 将此轨道定位到指定位置。
  Future<void> seek(Duration position);

  /// 设置此轨道的合成有效音量。
  Future<void> setVolume(double value);

  /// 订阅此轨道的高频运行时快照。
  Stream<TrackPlaybackSnapshot> get snapshots;

  /// 释放此播放器及其所有底层资源，必须可幂等调用。
  Future<void> dispose();
}

/// 为项目轨道创建独立播放器实例的插件中立工厂。
abstract interface class TrackPlayerFactory {
  /// 创建指定项目轨道专属的播放器实例。
  TrackPlayer create(ProjectTrackId trackId);
}
