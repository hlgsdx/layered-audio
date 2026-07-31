import 'dart:async';

import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart'
    show TrackPlaybackIntent;
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';

/// 单轨控制状态，将持久化控制字段与运行时播放器快照分开保存。
final class TrackControllerState {
  const TrackControllerState({
    required this.snapshot,
    required this.trackVolume,
    required this.muted,
    required this.intent,
  });

  /// 后端产生的高频播放快照。
  final TrackPlaybackSnapshot snapshot;

  /// 用户保存的轨道音量，不因静音改变。
  final Volume trackVolume;

  /// 用户保存的静音状态。
  final bool muted;

  /// 最近一次明确的用户或恢复意图。
  final TrackPlaybackIntent intent;
}

/// 单个 ProjectTrack 的播放器生命周期、命令以及后端订阅所有权。
final class TrackController {
  TrackController({
    required this.track,
    required TrackPlayerFactory playerFactory,
    Volume masterVolume = Volume.full,
  }) : _playerFactory = playerFactory,
       _masterVolume = masterVolume,
       _state = TrackControllerState(
         snapshot: TrackPlaybackSnapshot.idle(track.id),
         trackVolume: track.volume,
         muted: track.muted,
         intent: TrackPlaybackIntent.none,
       ) {
    _attachPlayer(playerFactory.create(track.id));
  }

  /// 对应的持久化轨道身份和控制字段初始值。
  final ProjectTrack track;

  /// 失败重载时用于创建替代播放器的工厂。
  final TrackPlayerFactory _playerFactory;

  /// 向轨道界面发布快照和控制字段变化。
  final StreamController<TrackControllerState> _stateController =
      StreamController<TrackControllerState>.broadcast(sync: true);

  /// 当前唯一拥有的播放器实例。
  late TrackPlayer _player;

  /// 当前播放器的唯一快照订阅。
  late StreamSubscription<TrackPlaybackSnapshot> _playerSubscription;

  /// 单轨运行时状态；所有修改都通过新的不可变状态替换。
  TrackControllerState _state;

  /// 当前用于计算有效音量的项目主音量。
  Volume _masterVolume;

  /// 最近一次成功加载的来源；为空时播放命令会转为加载失败。
  PlayableSource? _source;

  /// 释放后阻止迟到的播放器事件回写状态。
  bool _disposed = false;

  /// 当前单轨快照与控制字段。
  TrackControllerState get state => _state;

  /// 界面可按单轨订阅，不会让整个轨道列表随位置 tick 重建。
  Stream<TrackControllerState> get states => _stateController.stream;

  /// 设置新的主音量，并立即向播放器应用合成后的有效音量。
  Future<void> setMasterVolume(Volume volume) async {
    _ensureActive();
    _masterVolume = volume;
    await _applyEffectiveVolume();
  }

  /// 设置轨道音量；保存值不会因静音状态被覆盖。
  Future<void> setTrackVolume(Volume volume) async {
    _ensureActive();
    _state = TrackControllerState(
      snapshot: _state.snapshot,
      trackVolume: volume,
      muted: _state.muted,
      intent: _state.intent,
    );
    _emitState();
    await _applyEffectiveVolume();
  }

  /// 切换静音状态，并重新计算播放器的有效音量。
  Future<void> setMuted(bool muted) async {
    _ensureActive();
    _state = TrackControllerState(
      snapshot: _state.snapshot,
      trackVolume: _state.trackVolume,
      muted: muted,
      intent: _state.intent,
    );
    _emitState();
    await _applyEffectiveVolume();
  }

  /// 加载托管来源并恢复检查点位置，但不自动播放。
  Future<void> load(PlayableSource source) async {
    _ensureActive();
    _source = source;
    try {
      await _player.load(source);
      final duration = _state.snapshot.duration;
      final restored = clampRestoredPosition(
        track.savedPosition,
        duration: duration,
      );
      // 先恢复检查点位置但不播放；播放意图必须由用户或聚合命令显式产生。
      if (restored > Duration.zero) {
        await _player.seek(restored);
      }
      if (track.completed && duration != null && restored == duration) {
        _setSnapshot(
          _state.snapshot.copyWith(
            phase: TrackPlaybackPhase.completed,
            playRequested: false,
            position: restored,
          ),
        );
      }
      await _applyEffectiveVolume();
    } catch (error, stackTrace) {
      _setFailure(
        error is ApplicationFailure
            ? error
            : AudioLoadFailed(cause: error, stackTrace: stackTrace),
      );
    }
  }

  /// 失败重载会先释放旧播放器和订阅，再创建恰好一个新播放器。
  Future<void> reload(PlayableSource source) async {
    _ensureActive();
    await _replacePlayer();
    await load(source);
  }

  /// 播放完成轨道时先定位到零；定位失败则绝不发出播放命令。
  Future<void> play() async {
    _ensureActive();
    if (_source == null) {
      _setFailure(
        AudioLoadFailed(userMessage: 'Track source has not been loaded'),
      );
      return;
    }
    try {
      if (_state.snapshot.phase == TrackPlaybackPhase.completed) {
        await _player.seek(Duration.zero);
        _setSnapshot(
          _state.snapshot.copyWith(
            phase: TrackPlaybackPhase.ready,
            position: Duration.zero,
            playRequested: false,
            clearFailure: true,
          ),
        );
      }
      await _player.play();
      _setIntent(TrackPlaybackIntent.userPlaying);
    } catch (error, stackTrace) {
      final ApplicationFailure failure;
      if (error is ApplicationFailure) {
        failure = error;
      } else if (_state.snapshot.phase == TrackPlaybackPhase.completed) {
        failure = AudioSeekFailed(cause: error, stackTrace: stackTrace);
      } else {
        failure = AudioPlaybackFailed(cause: error, stackTrace: stackTrace);
      }
      _setFailure(failure);
    }
  }

  /// 暂停单轨并记录明确的用户暂停意图。
  Future<void> pause() async {
    _ensureActive();
    try {
      await _player.pause();
      _setIntent(TrackPlaybackIntent.userPaused);
    } catch (error, stackTrace) {
      _setFailure(
        error is ApplicationFailure
            ? error
            : AudioPlaybackFailed(cause: error, stackTrace: stackTrace),
      );
    }
  }

  /// 停止单轨、回到零并清除后续恢复计划中的用户意图。
  Future<void> stop() async {
    _ensureActive();
    try {
      await _player.stop();
      _setIntent(TrackPlaybackIntent.userStopped);
    } catch (error, stackTrace) {
      _setFailure(
        error is ApplicationFailure
            ? error
            : AudioPlaybackFailed(cause: error, stackTrace: stackTrace),
      );
    }
  }

  /// 手动定位遵守已知时长的越界拒绝规则，并清除已完成标记。
  Future<void> seek(Duration position) async {
    _ensureActive();
    final validated = validatePlaybackPosition(
      position,
      duration: _state.snapshot.duration,
    );
    try {
      await _player.seek(validated);
      if (_state.snapshot.phase == TrackPlaybackPhase.completed &&
          (_state.snapshot.duration == null ||
              validated != _state.snapshot.duration)) {
        _setSnapshot(
          _state.snapshot.copyWith(
            phase: TrackPlaybackPhase.paused,
            position: validated,
          ),
        );
      }
    } catch (error, stackTrace) {
      _setFailure(
        error is ApplicationFailure
            ? error
            : AudioSeekFailed(cause: error, stackTrace: stackTrace),
      );
    }
  }

  /// 明确选择在中断后保持暂停时，只改变用户意图，不伪造后端播放状态。
  void keepPaused() {
    _ensureActive();
    _setIntent(TrackPlaybackIntent.keepPaused);
  }

  /// 启动恢复遇到缺失的持久化资产时，直接记录该轨道的隔离失败。
  void markFailure(ApplicationFailure failure) {
    _ensureActive();
    _setFailure(failure);
  }

  /// 取消订阅并幂等释放播放器，后续后端事件不再改变状态。
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _playerSubscription.cancel();
    await _player.dispose();
    _setSnapshot(
      TrackPlaybackSnapshot(
        trackId: track.id,
        phase: TrackPlaybackPhase.disposed,
        position: _state.snapshot.position,
      ),
    );
    // 界面订阅可能仍在 Widget 树中；关闭状态流不能阻塞播放器资源释放。
    unawaited(_stateController.close());
  }

  void _attachPlayer(TrackPlayer player) {
    _player = player;
    _playerSubscription = player.snapshots.listen(_handleSnapshot);
  }

  Future<void> _replacePlayer() async {
    // 先取消旧订阅再释放实例，避免旧播放器的迟到事件污染新实例状态。
    await _playerSubscription.cancel();
    await _player.dispose();
    _attachPlayer(_playerFactory.create(track.id));
    _setSnapshot(TrackPlaybackSnapshot.idle(track.id));
  }

  void _handleSnapshot(TrackPlaybackSnapshot snapshot) {
    // 轨道重载和释放期间，旧播放器事件可能晚到，必须按身份和生命周期丢弃。
    if (_disposed || snapshot.trackId != track.id) {
      return;
    }
    _setSnapshot(snapshot);
  }

  Future<void> _applyEffectiveVolume() async {
    // 播放器只接收合成结果；保存值仍保留在控制器状态中供检查点写回。
    final value = effectiveVolume(
      masterVolume: _masterVolume.value,
      trackVolume: _state.trackVolume.value,
      muted: _state.muted,
    );
    try {
      await _player.setVolume(value);
      _setSnapshot(_state.snapshot.copyWith(effectiveVolume: value));
    } catch (error, stackTrace) {
      _setFailure(
        error is ApplicationFailure
            ? error
            : AudioPlaybackFailed(cause: error, stackTrace: stackTrace),
      );
    }
  }

  void _setIntent(TrackPlaybackIntent intent) {
    _state = TrackControllerState(
      snapshot: _state.snapshot,
      trackVolume: _state.trackVolume,
      muted: _state.muted,
      intent: intent,
    );
    _emitState();
  }

  void _setSnapshot(TrackPlaybackSnapshot snapshot) {
    _state = TrackControllerState(
      snapshot: snapshot,
      trackVolume: _state.trackVolume,
      muted: _state.muted,
      intent: _state.intent,
    );
    _emitState();
  }

  void _setFailure(ApplicationFailure failure) {
    _setSnapshot(
      TrackPlaybackSnapshot(
        trackId: track.id,
        phase: TrackPlaybackPhase.failed,
        playRequested: false,
        position: _state.snapshot.position,
        duration: _state.snapshot.duration,
        effectiveVolume: _state.snapshot.effectiveVolume,
        failure: failure,
      ),
    );
  }

  void _emitState() {
    if (!_stateController.isClosed) {
      _stateController.add(_state);
    }
  }

  void _ensureActive() {
    if (_disposed) {
      throw ResourceDisposedFailure();
    }
  }
}
