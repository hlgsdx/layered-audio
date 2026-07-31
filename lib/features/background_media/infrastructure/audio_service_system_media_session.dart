import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/features/background_media/domain/system_media_models.dart';
import 'package:layered_audio/features/background_media/domain/system_media_session.dart';

/// 移动端系统媒体会话的具体适配器；应用其余部分只接触 [SystemMediaSession]
/// 和项目级值对象，不依赖 audio_service 类型。
final class AudioServiceSystemMediaSession implements SystemMediaSession {
  AudioServiceSystemMediaSession({required this.platform});

  /// 用于结构化后台媒体诊断的平台名称。
  final String platform;

  /// audio_service 进程级 handler；未初始化或释放后为空。
  _LayeredAudioHandler? _handler;

  /// 当前 generation 对应的应用状态订阅。
  StreamSubscription<SystemMediaPlaybackState>? _stateSubscription;

  /// 当前绑定的系统媒体 generation。
  int? _generation;

  /// 是否已成功完成 audio_service 初始化。
  bool _initialized = false;

  /// 释放后拒绝新的初始化、绑定和发布。
  bool _disposed = false;

  @override
  Future<void> initialize() async {
    _ensureNotDisposed();
    if (_initialized) {
      return;
    }
    try {
      final handler = await AudioService.init<_LayeredAudioHandler>(
        builder: () => _LayeredAudioHandler(platform: platform),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'layered_audio.media',
          androidNotificationChannelName: '叠声播放',
          androidNotificationChannelDescription: '叠声项目的后台播放控制',
          androidNotificationOngoing: false,
          androidStopForegroundOnPause: false,
          androidNotificationClickStartsActivity: true,
          androidShowNotificationBadge: false,
        ),
      );
      _handler = handler;
      _initialized = true;
    } catch (error, stackTrace) {
      throw BackgroundMediaFailureMapper.initialization(
        error: error,
        stackTrace: stackTrace,
        platform: platform,
      );
    }
  }

  @override
  Future<void> bind(SystemMediaSessionBinding binding) async {
    _ensureInitialized();
    if (_generation == binding.generation) {
      await unbind(generation: binding.generation);
    } else {
      await unbind();
    }

    final handler = _handler!;
    handler.bindCommands(
      onPlay: binding.onPlay,
      onPause: binding.onPause,
      generation: binding.generation,
    );
    _generation = binding.generation;
    _stateSubscription = binding.playbackStates.listen((state) {
      if (_generation == binding.generation) {
        handler.publishState(state);
      }
    });
  }

  @override
  Future<void> unbind({int? generation}) async {
    if (_disposed) {
      return;
    }
    if (generation != null && generation != _generation) {
      return;
    }
    final subscription = _stateSubscription;
    _stateSubscription = null;
    await subscription?.cancel();
    _handler?.clearCommands(generation: _generation);
    _generation = null;
    try {
      _handler?.mediaItem.add(null);
      _handler?.publishState(SystemMediaPlaybackState.idle());
    } catch (error, stackTrace) {
      throw BackgroundMediaFailureMapper.command(
        error: error,
        stackTrace: stackTrace,
        platform: platform,
        command: 'unbind',
      );
    }
  }

  @override
  Future<void> publish(ProjectMediaSessionSnapshot snapshot) async {
    _ensureInitialized();
    if (_generation == null ||
        (snapshot.bindingGeneration != null &&
            snapshot.bindingGeneration != _generation)) {
      return;
    }
    try {
      final handler = _handler!;
      if (snapshot.playbackState.status == SystemMediaPlaybackStatus.idle ||
          snapshot.playbackState.status == SystemMediaPlaybackStatus.stopped) {
        handler.mediaItem.add(null);
      } else {
        handler.mediaItem.add(
          MediaItem(
            id: snapshot.metadata.mediaId,
            title: snapshot.metadata.title,
            album: snapshot.metadata.album,
            displaySubtitle: snapshot.metadata.subtitle,
            duration: null,
            playable: true,
          ),
        );
      }
      handler.publishState(snapshot.playbackState);
    } catch (error, stackTrace) {
      throw BackgroundMediaFailureMapper.command(
        error: error,
        stackTrace: stackTrace,
        platform: platform,
        command: 'publish',
      );
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _stateSubscription?.cancel();
    _stateSubscription = null;
    _handler?.clearCommands(generation: _generation);
    _generation = null;
    // audio_service 持有进程级 handler，且有意不提供公开的销毁 API。清空回调
    // 可以避免进程收尾期间仍有回调修改已经释放的播放器状态。
    _handler = null;
  }

  void _ensureInitialized() {
    _ensureNotDisposed();
    if (!_initialized || _handler == null) {
      throw BackgroundMediaSessionUnavailable(
        platform: platform,
        operation: 'bind',
      );
    }
  }

  void _ensureNotDisposed() {
    if (_disposed) {
      throw ResourceDisposedFailure(
        diagnosticMetadata: <String, String>{
          'operation': 'background_media_session',
        },
      );
    }
  }
}

final class _LayeredAudioHandler extends BaseAudioHandler {
  _LayeredAudioHandler({required this.platform});

  /// 用于将系统命令失败映射为平台诊断字段。
  final String platform;

  /// 当前 generation 的播放回调。
  Future<void> Function()? _onPlay;

  /// 当前 generation 的暂停回调。
  Future<void> Function()? _onPause;

  /// 防止旧 generation 的回调继续生效。
  int? _generation;

  void bindCommands({
    required Future<void> Function() onPlay,
    required Future<void> Function() onPause,
    required int generation,
  }) {
    _onPlay = onPlay;
    _onPause = onPause;
    _generation = generation;
  }

  void clearCommands({int? generation}) {
    if (generation != null && generation != _generation) {
      return;
    }
    _onPlay = null;
    _onPause = null;
    _generation = null;
  }

  void publishState(SystemMediaPlaybackState state) {
    // 只把领域层允许的 play/pause 控件映射到平台控制面板。
    final controls = <MediaControl>[];
    if (state.controls.contains(SystemMediaControl.pause)) {
      controls.add(MediaControl.pause);
    }
    if (state.controls.contains(SystemMediaControl.play)) {
      controls.add(MediaControl.play);
    }
    playbackState.add(
      playbackState.value.copyWith(
        processingState: switch (state.status) {
          SystemMediaPlaybackStatus.idle ||
          SystemMediaPlaybackStatus.stopped => AudioProcessingState.idle,
          SystemMediaPlaybackStatus.playing ||
          SystemMediaPlaybackStatus.paused => AudioProcessingState.ready,
        },
        playing: state.isPlaying,
        controls: controls,
        systemActions: const <MediaAction>{},
        androidCompactActionIndices: controls.isEmpty ? null : const <int>[0],
        updatePosition: Duration.zero,
        bufferedPosition: Duration.zero,
        speed: 1.0,
      ),
    );
  }

  @override
  Future<void> play() async {
    final callback = _onPlay;
    if (callback == null) {
      return;
    }
    try {
      await callback();
    } catch (error, stackTrace) {
      throw BackgroundMediaFailureMapper.command(
        error: error,
        stackTrace: stackTrace,
        platform: platform,
        command: 'play',
      );
    }
  }

  @override
  Future<void> pause() async {
    final callback = _onPause;
    if (callback == null) {
      return;
    }
    try {
      await callback();
    } catch (error, stackTrace) {
      throw BackgroundMediaFailureMapper.command(
        error: error,
        stackTrace: stackTrace,
        platform: platform,
        command: 'pause',
      );
    }
  }
}
