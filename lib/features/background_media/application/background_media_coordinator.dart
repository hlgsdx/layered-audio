import 'dart:async';

import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/features/background_media/domain/system_media_models.dart';
import 'package:layered_audio/features/background_media/domain/system_media_session.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';

/// 一次系统远程聚合命令的结果，同时表达确定性的 generation 拒绝原因。
/// 插件中立适配器只接收 [SystemMediaSessionBinding] 中的 void 回调；应用调用
/// 方则可以读取此结果判断命令是否真正生效。
enum BackgroundMediaCommandStatus {
  applied,
  rejectedStaleGeneration,
  rejectedUnbound,
  rejectedInactive,
  staleCompletion,
}

final class BackgroundMediaCommandResult {
  const BackgroundMediaCommandResult({
    required this.status,
    this.sessionResult,
  });

  const BackgroundMediaCommandResult.applied(SessionCommandResult result)
    : this(status: BackgroundMediaCommandStatus.applied, sessionResult: result);

  const BackgroundMediaCommandResult.rejected(
    BackgroundMediaCommandStatus status,
  ) : this(status: status);

  /// 命令是否在当前 generation 上被会话协调器接受。
  final BackgroundMediaCommandStatus status;

  /// 被接受时的逐轨命令结果；被拒绝时为空。
  final SessionCommandResult? sessionResult;

  /// 是否已进入当前绑定的会话命令执行阶段。
  bool get accepted => status == BackgroundMediaCommandStatus.applied;

  /// 被接受的聚合命令是否至少有一条轨道失败。
  bool get hasFailure => sessionResult?.hasFailure ?? false;

  /// 被接受的聚合命令是否只部分成功。
  bool get isPartialSuccess => sessionResult?.isPartialSuccess ?? false;
}

/// 拥有一个按 generation 绑定的项目/会话投影及其系统远程回调。
///
/// [MixSessionController] 仍负责命令串行化和类型化恢复计划。本协调器只串行
/// 化系统媒体会话的生命周期与发布工作，在调用会话控制器前后检查绑定
/// generation，绝不直接调用单轨控制器。
final class BackgroundMediaCoordinator {
  BackgroundMediaCoordinator({required SystemMediaSession mediaSession})
    : _mediaSession = mediaSession;

  /// 平台系统媒体会话适配器。
  final SystemMediaSession _mediaSession;

  /// 系统媒体生命周期与远程命令共用的串行队列。
  Future<void> _commandTail = Future<void>.value();

  /// 已失效但仍需按顺序解除的旧绑定。
  final List<_BackgroundMediaBinding> _retiringBindings =
      <_BackgroundMediaBinding>[];

  /// 当前唯一有效的项目绑定。
  _BackgroundMediaBinding? _activeBinding;

  /// 发放给绑定的单调 generation。
  int _nextGeneration = 0;

  /// 绑定请求版本，用于让尚未完成的旧 bind 自我失效。
  int _bindingRequest = 0;

  /// 关闭后拒绝新绑定和远程命令。
  bool _disposed = false;

  int? get activeGeneration => _activeBinding?.generation;

  bool get isBound => _activeBinding != null;

  /// 只绑定一个项目/会话。新请求会立即使旧 generation 的回调失效，即使旧
  /// 后端命令仍在排队收尾。
  Future<void> bindProject({
    required MixProject project,
    required MixSessionController session,
  }) async {
    _ensureActive();
    if (session.state.projectId != project.id) {
      throw ArgumentError.value(
        session.state.projectId,
        'session',
        'Session project does not match project metadata',
      );
    }

    final request = ++_bindingRequest;
    final generation = ++_nextGeneration;
    _retireActiveBinding();

    await _serialize(() async {
      await _detachRetiringBindings();
      if (_disposed || request != _bindingRequest) {
        return;
      }

      final binding = _BackgroundMediaBinding(
        generation: generation,
        project: project,
        session: session,
        coordinator: this,
      );
      _activeBinding = binding;
      try {
        await _mediaSession.bind(binding.publicBinding);
        binding.isBound = true;
        if (!_isCurrent(binding)) {
          _retireBinding(binding);
          await _detachRetiringBindings();
          return;
        }

        binding.subscription = session.states.listen(
          (state) => _handleState(binding, state),
        );
        binding.latestState = session.state;
        await _publishState(binding, session.state);
      } catch (_) {
        if (identical(_activeBinding, binding)) {
          _activeBinding = null;
        }
        rethrow;
      }
    });
  }

  /// 处理来自指定系统媒体绑定的远程播放回调。
  Future<BackgroundMediaCommandResult> remotePlay({required int generation}) {
    return _remoteCommand(generation: generation, play: true);
  }

  /// 处理来自指定系统媒体绑定的远程暂停回调。
  Future<BackgroundMediaCommandResult> remotePause({required int generation}) {
    return _remoteCommand(generation: generation, play: false);
  }

  /// 使当前项目绑定失效，并撤销其系统媒体项目发布。
  Future<void> unbind({int? generation}) async {
    _ensureActive();
    final active = _activeBinding;
    if (active == null ||
        (generation != null && generation != active.generation)) {
      return;
    }
    ++_bindingRequest;
    _retireActiveBinding();
    await _serialize(_detachRetiringBindings);
  }

  /// 在适配器释放前解除系统媒体状态绑定。
  Future<void> shutdown() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    ++_bindingRequest;
    _retireActiveBinding();
    await _serialize(() async {
      await _detachRetiringBindings();
      await _mediaSession.dispose();
    });
  }

  Future<void> dispose() => shutdown();

  /// 等待测试或应用关闭时已经排队的状态投影/生命周期操作完成，但不暴露
  /// 内部命令尾部 Future。
  Future<void> flush() => _commandTail;

  Future<BackgroundMediaCommandResult> _remoteCommand({
    required int generation,
    required bool play,
  }) {
    final active = _activeBinding;
    if (_disposed || active == null) {
      return Future<BackgroundMediaCommandResult>.value(
        const BackgroundMediaCommandResult.rejected(
          BackgroundMediaCommandStatus.rejectedUnbound,
        ),
      );
    }
    if (active.generation != generation) {
      return Future<BackgroundMediaCommandResult>.value(
        const BackgroundMediaCommandResult.rejected(
          BackgroundMediaCommandStatus.rejectedStaleGeneration,
        ),
      );
    }

    return _serialize(() async {
      if (!_isCurrent(active)) {
        return const BackgroundMediaCommandResult.rejected(
          BackgroundMediaCommandStatus.rejectedStaleGeneration,
        );
      }

      final state = active.session.state;
      if (!active.mediaItemActive || !_canAcceptRemoteCommand(state)) {
        active.mediaItemActive = false;
        await _publishState(active, state);
        return const BackgroundMediaCommandResult.rejected(
          BackgroundMediaCommandStatus.rejectedInactive,
        );
      }

      final result = play
          ? await active.session.playAll()
          : await active.session.pauseAll();
      if (!_isCurrent(active)) {
        return const BackgroundMediaCommandResult.rejected(
          BackgroundMediaCommandStatus.staleCompletion,
        );
      }
      active.latestState = active.session.state;
      await _publishState(active, active.latestState!);
      return BackgroundMediaCommandResult.applied(result);
    });
  }

  /// 适配器回调有意保持 void。陈旧或非活动系统回调会被安全忽略；需要结构化
  /// 拒绝结果时，应用测试可以直接调用 remotePlay/remotePause。
  Future<void> _remoteCallback({
    required int generation,
    required bool play,
  }) async {
    await (play
        ? remotePlay(generation: generation)
        : remotePause(generation: generation));
  }

  void _handleState(_BackgroundMediaBinding binding, MixSessionState state) {
    if (!_isCurrent(binding)) {
      return;
    }
    binding.latestState = state;
    if (_shouldClear(state)) {
      binding.mediaItemActive = false;
    } else if (!binding.mediaItemActive && state.playingCount > 0) {
      // 单轨界面播放或聚合界面播放的成功结果只会通过此状态流体现，因此
      // 状态流是媒体项目激活状态的唯一事实来源。
      binding.mediaItemActive = true;
    }
    unawaited(
      _serialize(() async {
        if (!_isCurrent(binding)) {
          return;
        }
        final latest = binding.latestState ?? binding.session.state;
        await _publishState(binding, latest);
      }),
    );
  }

  Future<void> _publishState(
    _BackgroundMediaBinding binding,
    MixSessionState state,
  ) async {
    if (!_isCurrent(binding)) {
      return;
    }
    final snapshot = _snapshotFor(binding, state);
    // 相同快照不重复触发系统媒体更新，减少平台通道和后台通知抖动。
    if (snapshot == binding.lastSnapshot) {
      return;
    }
    await _mediaSession.publish(snapshot);
    if (_isCurrent(binding)) {
      binding.lastSnapshot = snapshot;
    }
  }

  ProjectMediaSessionSnapshot _snapshotFor(
    _BackgroundMediaBinding binding,
    MixSessionState state,
  ) {
    final hasFailure = state.trackStates.values.any(
      (track) => track.snapshot.phase == TrackPlaybackPhase.failed,
    );
    final audibleTrackCount = state.playingCount;
    final inactive = !binding.mediaItemActive || _shouldClear(state);
    final status = inactive
        ? SystemMediaPlaybackStatus.idle
        : audibleTrackCount > 0
        ? SystemMediaPlaybackStatus.playing
        : SystemMediaPlaybackStatus.paused;
    final controls = inactive
        ? const <SystemMediaControl>{}
        : <SystemMediaControl>{
            if (audibleTrackCount > 0)
              SystemMediaControl.pause
            else
              SystemMediaControl.play,
          };
    return ProjectMediaSessionSnapshot(
      metadata: ProjectMediaMetadata(
        projectId: binding.project.id,
        title: binding.project.title,
        subtitle: audibleTrackCount > 0 ? '$audibleTrackCount 条音轨' : null,
        audibleTrackCount: audibleTrackCount,
      ),
      playbackState: SystemMediaPlaybackState(
        status: status,
        controls: controls,
        degraded: hasFailure && audibleTrackCount > 0,
        bindingGeneration: binding.generation,
      ),
      bindingGeneration: binding.generation,
    );
  }

  bool _canAcceptRemoteCommand(MixSessionState state) {
    return !_shouldClear(state) && _hasPlayableTrack(state);
  }

  bool _shouldClear(MixSessionState state) {
    return state.transportMode == AggregateTransportMode.stopped ||
        !_hasPlayableTrack(state);
  }

  bool _hasPlayableTrack(MixSessionState state) {
    return state.trackStates.values.any(
      (track) =>
          track.snapshot.phase != TrackPlaybackPhase.failed &&
          track.snapshot.phase != TrackPlaybackPhase.disposed,
    );
  }

  bool _isCurrent(_BackgroundMediaBinding binding) {
    return !_disposed && identical(_activeBinding, binding);
  }

  void _retireActiveBinding() {
    final active = _activeBinding;
    _activeBinding = null;
    if (active != null) {
      _retireBinding(active);
    }
  }

  void _retireBinding(_BackgroundMediaBinding binding) {
    if (!_retiringBindings.contains(binding)) {
      _retiringBindings.add(binding);
    }
  }

  Future<void> _detachRetiringBindings() async {
    while (_retiringBindings.isNotEmpty) {
      final binding = _retiringBindings.removeAt(0);
      // 先取消状态订阅，再发布 idle 并按 generation 解绑定，防止旧状态复活。
      await binding.subscription?.cancel();
      if (!binding.isBound) {
        continue;
      }
      await _mediaSession.publish(
        ProjectMediaSessionSnapshot(
          metadata: ProjectMediaMetadata(
            projectId: binding.project.id,
            title: binding.project.title,
          ),
          playbackState: SystemMediaPlaybackState.idle(
            bindingGeneration: binding.generation,
          ),
          bindingGeneration: binding.generation,
        ),
      );
      await _mediaSession.unbind(generation: binding.generation);
    }
  }

  Future<T> _serialize<T>(Future<T> Function() action) {
    final next = _commandTail.then((_) => action());
    _commandTail = next.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    return next;
  }

  void _ensureActive() {
    if (_disposed) {
      throw ResourceDisposedFailure();
    }
  }
}

final class _BackgroundMediaBinding {
  _BackgroundMediaBinding({
    required this.generation,
    required this.project,
    required this.session,
    required this.coordinator,
  });

  /// 绑定创建时分配且不会复用的 generation。
  final int generation;

  /// 被投影到系统媒体控制面的项目元数据。
  final MixProject project;

  /// 接收系统 play/pause 聚合命令的会话控制器。
  final MixSessionController session;

  /// 回调需要回到外层协调器进行 generation 校验。
  final BackgroundMediaCoordinator coordinator;
  late final SystemMediaSessionBinding publicBinding =
      SystemMediaSessionBinding(
        generation: generation,
        onPlay: () =>
            coordinator._remoteCallback(generation: generation, play: true),
        onPause: () =>
            coordinator._remoteCallback(generation: generation, play: false),
        playbackStates: session.states.map(
          (state) => _stateForBinding(state, generation),
        ),
      );

  /// 当前项目的状态订阅。
  StreamSubscription<MixSessionState>? subscription;

  /// 最近收到的会话快照，作为排队发布时的最新值。
  MixSessionState? latestState;

  /// 最近一次成功发布的系统媒体快照，用于去重。
  ProjectMediaSessionSnapshot? lastSnapshot;

  /// 是否已经有可听轨道，决定是否展示系统远程控制。
  bool mediaItemActive = false;

  /// 底层适配器是否完成了这次绑定。
  bool isBound = false;

  static SystemMediaPlaybackState _stateForBinding(
    MixSessionState state,
    int generation,
  ) {
    final count = state.playingCount;
    final hasFailure = state.trackStates.values.any(
      (track) => track.snapshot.phase == TrackPlaybackPhase.failed,
    );
    return SystemMediaPlaybackState(
      status: count > 0
          ? SystemMediaPlaybackStatus.playing
          : SystemMediaPlaybackStatus.paused,
      controls: count > 0
          ? const <SystemMediaControl>{SystemMediaControl.pause}
          : const <SystemMediaControl>{SystemMediaControl.play},
      degraded: hasFailure && count > 0,
      bindingGeneration: generation,
    );
  }
}
