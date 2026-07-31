import 'dart:async';

import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/track_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';

/// 一条聚合命令对每个轨道的结果，不因单轨失败而中断其他轨道。
final class SessionCommandResult {
  const SessionCommandResult(this.outcomes);

  /// 每条参与轨道对应的失败；值为 null 表示该轨道命令成功完成。
  final Map<ProjectTrackId, ApplicationFailure?> outcomes;

  /// 是否至少有一条轨道失败。
  bool get hasFailure => outcomes.values.any((failure) => failure != null);

  /// 是否同时存在成功轨道和失败轨道。
  bool get isPartialSuccess =>
      hasFailure && outcomes.values.any((failure) => failure == null);
}

/// 当前项目的运行时会话快照，界面只订阅聚合字段或单轨字段。
final class MixSessionState {
  const MixSessionState({
    required this.projectId,
    required this.masterVolume,
    required this.trackStates,
    required this.transportMode,
    required this.aggregateResumePlan,
    required this.interruptionResumePlan,
    required this.capabilities,
  });

  /// 当前项目身份。
  final ProjectId projectId;

  /// 当前项目级主音量。
  final Volume masterVolume;

  /// 按轨道身份索引的不可变运行时状态。
  final Map<ProjectTrackId, TrackControllerState> trackStates;

  /// 当前聚合传输语义，例如主控暂停或系统中断暂停。
  final AggregateTransportMode transportMode;

  /// 用户主控暂停产生的待恢复计划。
  final AggregateResumePlan? aggregateResumePlan;

  /// 系统中断产生的独立待恢复计划。
  final InterruptionResumePlan? interruptionResumePlan;

  /// 当前平台可安全声明的能力集合。
  final PlatformCapabilities capabilities;

  /// 聚合状态由纯函数根据轨道快照和显式传输模式推导。
  MasterPlaybackState get masterPlaybackState => deriveMasterPlaybackState(
    snapshots: trackStates.values.map((state) => state.snapshot),
    transportMode: transportMode,
  );

  /// 正在播放以及“请求播放的缓冲中”轨道数量，不是共同时间轴。
  int get playingCount => playingCountFromSnapshots(
    trackStates.values.map((state) => state.snapshot),
  );
}

/// 会话层拥有当前项目的全部 TrackController，并串行化聚合命令。
final class MixSessionController {
  MixSessionController({
    required MixProject project,
    required Iterable<ProjectTrack> tracks,
    required TrackPlayerFactory playerFactory,
    PlatformCapabilities capabilities = PlatformCapabilities.native,
    this.masterVolumeUpdateWindow = const Duration(milliseconds: 75),
    this.onMasterVolumeChanged,
  }) : _projectId = project.id,
       _masterVolume = project.masterVolume,
       _playerFactory = playerFactory,
       _capabilities = capabilities {
    for (final track in tracks) {
      _addController(track);
    }
    _publish();
  }

  final ProjectId _projectId;

  /// 用于创建每条轨道独立播放器的工厂。
  final TrackPlayerFactory _playerFactory;

  /// 启动时冻结的平台能力快照。
  final PlatformCapabilities _capabilities;

  /// 主音量拖动的合并窗口，避免每个指针事件都调用所有播放器。
  final Duration masterVolumeUpdateWindow;

  /// 主音量应用成功后写入持久化检查点的回调。
  final Future<void> Function(Volume volume)? onMasterVolumeChanged;

  /// 当前项目的轨道控制器；每个轨道恰好对应一个播放器控制边界。
  final Map<ProjectTrackId, TrackController> _controllers =
      <ProjectTrackId, TrackController>{};

  /// 各轨道状态订阅，随轨道增删同步建立和取消。
  final Map<ProjectTrackId, StreamSubscription<TrackControllerState>>
  _subscriptions = <ProjectTrackId, StreamSubscription<TrackControllerState>>{};

  /// 聚合状态流；只发布会影响主控或轨道列表的低频变化。
  final StreamController<MixSessionState> _stateController =
      StreamController<MixSessionState>.broadcast(sync: true);

  /// 最近一次发布给调用方的聚合快照。
  MixSessionState? _state;

  /// 当前项目级主音量的内存值。
  Volume _masterVolume;

  /// 聚合控制的显式运输模式。
  AggregateTransportMode _transportMode = AggregateTransportMode.idle;

  /// 主控暂停捕获的恢复集合。
  AggregateResumePlan? _aggregateResumePlan;

  /// 系统中断捕获的恢复集合。
  InterruptionResumePlan? _interruptionResumePlan;

  /// 用于标识恢复计划生命周期的单调版本。
  int _epoch = 0;

  /// 所有聚合命令共享的串行尾部，保证异步操作按提交顺序执行。
  Future<void> _commandTail = Future<void>.value();

  /// 正在等待防抖窗口结束的主音量批次。
  _MasterVolumeBatch? _masterVolumeBatch;

  /// 释放后拒绝新命令并停止状态发布。
  bool _disposed = false;

  /// 当前会话的不可变聚合状态。
  MixSessionState get state => _state!;

  /// 聚合界面订阅，不把高频单轨位置字段扩散到整个轨道列表。
  Stream<MixSessionState> get states => _stateController.stream;

  /// 提供单轨高频状态流，轨道卡片不需要订阅整个会话快照。
  Stream<TrackControllerState> trackStates(ProjectTrackId trackId) =>
      _requireController(trackId).states;

  /// 提供轨道卡片第一次构建所需的同步状态。
  TrackControllerState trackState(ProjectTrackId trackId) =>
      _requireController(trackId).state;

  /// 为一个轨道加载已解析来源。
  Future<void> loadTrack(ProjectTrackId trackId, PlayableSource source) async {
    await _serialize(() async {
      _ensureActive();
      final controller = _requireController(trackId);
      await controller.load(source);
      _publish();
    });
  }

  /// 替换指定轨道的播放器实例并重新加载来源，保留项目轨道身份。
  Future<void> reloadTrack(
    ProjectTrackId trackId,
    PlayableSource source,
  ) async {
    await _serialize(() async {
      _ensureActive();
      await _requireController(trackId).reload(source);
      _publish();
    });
  }

  /// 立即播放单轨，并从所有恢复计划中移除该轨道。
  Future<void> playTrack(ProjectTrackId trackId) async {
    await _serialize(() async {
      _ensureActive();
      _removeFromPlans(trackId);
      await _requireController(trackId).play();
      _transportMode = AggregateTransportMode.playing;
      _publish();
    });
  }

  /// 显式暂停单轨并移除后续聚合恢复资格。
  Future<void> pauseTrack(ProjectTrackId trackId) async {
    await _serialize(() async {
      _ensureActive();
      _removeFromPlans(trackId);
      await _requireController(trackId).pause();
      _publish();
    });
  }

  /// 显式停止单轨并清理其恢复资格。
  Future<void> stopTrack(ProjectTrackId trackId) async {
    await _serialize(() async {
      _ensureActive();
      _removeFromPlans(trackId);
      await _requireController(trackId).stop();
      _publish();
    });
  }

  /// 向指定轨道转发经过领域校验的定位命令。
  Future<void> seekTrack(ProjectTrackId trackId, Duration position) async {
    await _serialize(() async {
      _ensureActive();
      await _requireController(trackId).seek(position);
      _publish();
    });
  }

  /// 只修改轨道保存音量，不改变其他轨道或项目主音量。
  Future<void> setTrackVolume(ProjectTrackId trackId, Volume volume) async {
    await _serialize(() async {
      _ensureActive();
      await _requireController(trackId).setTrackVolume(volume);
      _publish();
    });
  }

  /// 只切换指定轨道静音状态，并保持其保存音量。
  Future<void> setTrackMuted(ProjectTrackId trackId, bool muted) async {
    await _serialize(() async {
      _ensureActive();
      await _requireController(trackId).setMuted(muted);
      _publish();
    });
  }

  /// 记录单轨保持暂停意图，不要求后端再次暂停。
  Future<void> keepTrackPaused(ProjectTrackId trackId) async {
    await _serialize(() async {
      _ensureActive();
      _aggregateResumePlan = _aggregateResumePlan?.without(trackId);
      _interruptionResumePlan = _interruptionResumePlan?.keepPaused(trackId);
      _requireController(trackId).keepPaused();
      _publish();
    });
  }

  /// 启动恢复无法解析某条资产时，只标记对应轨道，不中止其他轨道初始化。
  Future<void> markTrackFailure(
    ProjectTrackId trackId,
    ApplicationFailure failure,
  ) async {
    await _serialize(() async {
      _ensureActive();
      _requireController(trackId).markFailure(failure);
      _publish();
    });
  }

  /// 加载一个新轨道；既有恢复计划不会自动吸收新轨道。
  Future<void> addTrack(ProjectTrack track) async {
    await _serialize(() async {
      _ensureActive();
      if (_controllers.containsKey(track.id)) {
        throw DatabaseFailure(
          userMessage: 'Project track already exists',
          diagnosticMetadata: <String, String>{'trackId': track.id.value},
        );
      }
      _addController(track);
      _publish();
    });
  }

  /// 从计划和会话中移除轨道，再释放播放器和订阅。
  Future<void> removeTrack(ProjectTrackId trackId) async {
    await _serialize(() async {
      _ensureActive();
      _removeFromPlans(trackId);
      final controller = _controllers.remove(trackId);
      final subscription = _subscriptions.remove(trackId);
      await subscription?.cancel();
      await controller?.dispose();
      _publish();
    });
  }

  /// 无计划时播放全部可用轨道；有计划时优先消费中断捕获的轨道集合。
  Future<SessionCommandResult> playAll() async {
    return _serialize(() async {
      _ensureActive();
      final ids = _idsForPlay();
      _aggregateResumePlan = _interruptionResumePlan == null
          ? null
          : _aggregateResumePlan;
      if (_interruptionResumePlan != null) {
        _interruptionResumePlan = null;
      } else {
        _aggregateResumePlan = null;
      }
      _transportMode = AggregateTransportMode.playing;
      final result = await _runForTracks(
        ids,
        (controller) => controller.play(),
      );
      _publish();
      return result;
    });
  }

  /// 原子捕获正在播放或请求播放的缓冲中轨道，再暂停捕获集合。
  Future<SessionCommandResult> pauseAll() async {
    return _serialize(() async {
      _ensureActive();
      final ids = _controllers.entries
          .where((entry) => entry.value.state.snapshot.countsAsPlaying)
          .map((entry) => entry.key)
          .toSet();
      _epoch++;
      _aggregateResumePlan = AggregateResumePlan(trackIds: ids, epoch: _epoch);
      _transportMode = AggregateTransportMode.pausedByMaster;
      final result = await _runForTracks(
        ids,
        (controller) => controller.pause(),
      );
      _publish();
      return result;
    });
  }

  /// 停止所有活动播放器，清理两种恢复计划并采用零位置语义。
  Future<SessionCommandResult> stopAll() async {
    return _serialize(() async {
      _ensureActive();
      _epoch++;
      _aggregateResumePlan = null;
      _interruptionResumePlan = null;
      _transportMode = AggregateTransportMode.stopped;
      final result = await _runForTracks(
        _controllers.keys,
        (controller) => controller.stop(),
      );
      _publish();
      return result;
    });
  }

  /// 系统中断只捕获当前可听集合，不自动合并旧的聚合恢复计划。
  Future<SessionCommandResult> beginInterruption({
    required String interruptionId,
  }) async {
    return _serialize(() async {
      _ensureActive();
      final ids = _controllers.entries
          .where((entry) => entry.value.state.snapshot.countsAsPlaying)
          .map((entry) => entry.key)
          .toSet();
      _epoch++;
      _interruptionResumePlan = InterruptionResumePlan(
        trackIds: ids,
        interruptionId: interruptionId,
        epoch: _epoch,
      );
      _transportMode = AggregateTransportMode.pausedByInterruption;
      final result = await _runForTracks(
        ids,
        (controller) => controller.pause(),
      );
      _publish();
      return result;
    });
  }

  /// 中断结束不自动发出播放命令，保留计划等待用户明确操作。
  Future<void> endInterruption() async {
    await _serialize(() async {
      _ensureActive();
      if (_interruptionResumePlan != null) {
        _transportMode = AggregateTransportMode.pausedByInterruption;
      }
      _publish();
    });
  }

  /// 主音量逐轨分发；连续滑块值在 75ms 窗口内合并为最后一次播放器更新，
  /// 持久化回调也只收到该批次的最终值。
  Future<SessionCommandResult> setMasterVolume(Volume volume) async {
    _ensureActive();
    final completer = Completer<SessionCommandResult>();
    final currentBatch = _masterVolumeBatch;
    if (currentBatch != null) {
      currentBatch.volume = volume;
      currentBatch.waiters.add(completer);
      return completer.future;
    }

    final batch = _MasterVolumeBatch(volume)..waiters.add(completer);
    _masterVolumeBatch = batch;
    unawaited(_serialize(() => _runMasterVolumeBatch(batch)));
    return completer.future;
  }

  /// 在生命周期检查点前等待当前主音量播放器批次完成。
  Future<SessionCommandResult?> flushPendingMasterVolume() async {
    final batch = _masterVolumeBatch;
    if (batch == null || batch.waiters.isEmpty) {
      return null;
    }
    return batch.waiters.first.future;
  }

  /// 释放项目内所有播放器和订阅，重复调用保持安全。
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    await _serialize(() async {
      if (_disposed) {
        return;
      }
      _disposed = true;
      for (final subscription in _subscriptions.values) {
        await subscription.cancel();
      }
      _subscriptions.clear();
      for (final controller in _controllers.values) {
        await controller.dispose();
      }
      _controllers.clear();
      // 界面订阅可能在下一帧才取消，不能让它阻塞整个项目运行时的释放。
      unawaited(_stateController.close());
    });
  }

  void _addController(ProjectTrack track) {
    final controller = TrackController(
      track: track,
      playerFactory: _playerFactory,
      masterVolume: _masterVolume,
    );
    _controllers[track.id] = controller;
    _subscriptions[track.id] = controller.states.listen((_) {
      _publish();
    });
  }

  List<ProjectTrackId> _idsForPlay() {
    if (_interruptionResumePlan != null) {
      return _interruptionResumePlan!.eligibleTrackIds
          .where(_controllers.containsKey)
          .where(_isPlayable)
          .toList(growable: false);
    }
    if (_aggregateResumePlan != null) {
      return _aggregateResumePlan!.trackIds
          .where(_controllers.containsKey)
          .where(_isPlayable)
          .toList(growable: false);
    }
    return _controllers.keys.where(_isPlayable).toList(growable: false);
  }

  bool _isPlayable(ProjectTrackId trackId) {
    final state = _controllers[trackId]!.state.snapshot;
    return state.phase != TrackPlaybackPhase.failed &&
        state.phase != TrackPlaybackPhase.disposed;
  }

  Future<SessionCommandResult> _runForTracks(
    Iterable<ProjectTrackId> ids,
    Future<void> Function(TrackController controller) action,
  ) async {
    final outcomes = <ProjectTrackId, ApplicationFailure?>{};
    for (final id in ids) {
      final controller = _controllers[id];
      if (controller == null) {
        continue;
      }
      try {
        // 逐轨 await 而非 fail-fast，确保一条坏轨不会阻止其他轨道响应聚合命令。
        await action(controller);
        outcomes[id] = controller.state.snapshot.failure;
      } catch (error, stackTrace) {
        outcomes[id] = error is ApplicationFailure
            ? error
            : UnexpectedApplicationFailure(
                cause: error,
                stackTrace: stackTrace,
              );
      }
    }
    return SessionCommandResult(
      Map<ProjectTrackId, ApplicationFailure?>.unmodifiable(outcomes),
    );
  }

  Future<void> _runMasterVolumeBatch(_MasterVolumeBatch batch) async {
    try {
      // 防抖期间只保留最后音量；旧批次完成前的新请求会共享同一组等待者。
      await Future<void>.delayed(masterVolumeUpdateWindow);
      if (!identical(_masterVolumeBatch, batch)) {
        return;
      }
      _masterVolumeBatch = null;
      final result = await _applyMasterVolume(batch.volume);
      for (final waiter in batch.waiters) {
        if (!waiter.isCompleted) {
          waiter.complete(result);
        }
      }
    } catch (error, stackTrace) {
      for (final waiter in batch.waiters) {
        if (!waiter.isCompleted) {
          waiter.completeError(error, stackTrace);
        }
      }
    }
  }

  Future<SessionCommandResult> _applyMasterVolume(Volume volume) async {
    _masterVolume = volume;
    final result = await _runForTracks(
      _controllers.keys,
      (controller) => controller.setMasterVolume(volume),
    );
    var finalResult = result;
    try {
      await onMasterVolumeChanged?.call(volume);
    } catch (error, stackTrace) {
      final failure = error is ApplicationFailure
          ? error
          : DatabaseFailure(cause: error, stackTrace: stackTrace);
      final outcomes = <ProjectTrackId, ApplicationFailure?>{
        ...result.outcomes,
      };
      for (final id in _controllers.keys) {
        outcomes[id] ??= failure;
      }
      finalResult = SessionCommandResult(
        Map<ProjectTrackId, ApplicationFailure?>.unmodifiable(outcomes),
      );
    }
    _publish();
    return finalResult;
  }

  void _removeFromPlans(ProjectTrackId trackId) {
    _aggregateResumePlan = _aggregateResumePlan?.without(trackId);
    _interruptionResumePlan = _interruptionResumePlan?.without(trackId);
  }

  TrackController _requireController(ProjectTrackId trackId) {
    final controller = _controllers[trackId];
    if (controller == null) {
      throw DatabaseFailure(
        userMessage: 'Project track does not exist',
        diagnosticMetadata: <String, String>{'trackId': trackId.value},
      );
    }
    return controller;
  }

  void _publish() {
    if (_stateController.isClosed) {
      return;
    }
    final trackStates = <ProjectTrackId, TrackControllerState>{
      for (final entry in _controllers.entries) entry.key: entry.value.state,
    };
    final nextState = MixSessionState(
      projectId: _projectId,
      masterVolume: _masterVolume,
      trackStates: Map<ProjectTrackId, TrackControllerState>.unmodifiable(
        trackStates,
      ),
      transportMode: _transportMode,
      aggregateResumePlan: _aggregateResumePlan,
      interruptionResumePlan: _interruptionResumePlan,
      capabilities: _capabilities,
    );
    final previousState = _state;
    _state = nextState;
    if (_aggregateStateChanged(previousState, nextState)) {
      _stateController.add(nextState);
    }
  }

  bool _aggregateStateChanged(MixSessionState? previous, MixSessionState next) {
    // 位置、缓冲位置和实际音量属于单轨高频状态，不应让主控区域重建。
    if (previous == null ||
        previous.masterVolume != next.masterVolume ||
        previous.transportMode != next.transportMode ||
        previous.playingCount != next.playingCount ||
        previous.trackStates.length != next.trackStates.length) {
      return true;
    }
    for (final entry in next.trackStates.entries) {
      final previousTrack = previous.trackStates[entry.key];
      if (previousTrack == null ||
          previousTrack.snapshot.phase != entry.value.snapshot.phase ||
          previousTrack.snapshot.playRequested !=
              entry.value.snapshot.playRequested ||
          previousTrack.snapshot.failure?.code !=
              entry.value.snapshot.failure?.code) {
        return true;
      }
    }
    return false;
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

final class _MasterVolumeBatch {
  _MasterVolumeBatch(this.volume);

  /// 防抖窗口结束时最终要应用的音量。
  Volume volume;

  /// 调用方等待本批次结果的 Future；最终结果广播给所有等待者。
  final List<Completer<SessionCommandResult>> waiters =
      <Completer<SessionCommandResult>>[];
}

/// 避免与纯值对象中的同名函数冲突，同时保持会话 API 的语义自解释。
int playingCountFromSnapshots(Iterable<TrackPlaybackSnapshot> snapshots) {
  return snapshots.where((snapshot) => snapshot.countsAsPlaying).length;
}
