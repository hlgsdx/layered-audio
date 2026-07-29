import 'dart:async';

import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/core/lifecycle/clock.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';

/// 可手动推进的确定性 fake 时钟。
final class FakeClock implements Clock {
  FakeClock([DateTime? initial]) : _now = initial ?? DateTime.utc(2026, 1, 1);

  DateTime _now;

  @override
  DateTime get now => _now;

  /// 推进 fake 时间而不等待真实时钟。
  void advance(Duration amount) {
    if (amount.isNegative) {
      throw ArgumentError.value(
        amount,
        'amount',
        'Clock cannot move backwards',
      );
    }
    _now = _now.add(amount);
  }
}

/// fake 记录的命令类型，测试可验证顺序和 sibling 隔离。
enum FakePlayerCommandKind { load, play, pause, stop, seek, setVolume, dispose }

/// 一条不可变 fake 命令记录。
final class FakePlayerCommand {
  const FakePlayerCommand(this.kind, {this.position, this.volume});

  final FakePlayerCommandKind kind;
  final Duration? position;
  final double? volume;
}

/// 按命令配置一次或持续失败，模拟真实后端边界错误。
final class FakePlayerFailurePlan {
  const FakePlayerFailurePlan({
    this.failures = const <FakePlayerCommandKind, ApplicationFailure>{},
  });

  final Map<FakePlayerCommandKind, ApplicationFailure> failures;

  ApplicationFailure? forCommand(FakePlayerCommandKind kind) => failures[kind];
}

/// 不需要真实音频设备的单轨播放器 fake，实现与真实契约相同的快照流。
final class FakeTrackPlayer implements TrackPlayer {
  FakeTrackPlayer({
    required this.trackId,
    this.failurePlan = const FakePlayerFailurePlan(),
    this.knownDuration,
    this.commandDelays = const <FakePlayerCommandKind, Duration>{},
  }) : _snapshot = TrackPlaybackSnapshot.idle(trackId);

  final ProjectTrackId trackId;
  final FakePlayerFailurePlan failurePlan;
  final Duration? knownDuration;
  final Map<FakePlayerCommandKind, Duration> commandDelays;
  final StreamController<TrackPlaybackSnapshot> _snapshotController =
      StreamController<TrackPlaybackSnapshot>.broadcast(sync: true);
  final List<FakePlayerCommand> commands = <FakePlayerCommand>[];
  TrackPlaybackSnapshot _snapshot;
  bool _disposed = false;

  @override
  Stream<TrackPlaybackSnapshot> get snapshots => _snapshotController.stream;

  TrackPlaybackSnapshot get snapshot => _snapshot;

  /// 测试主动注入后端事件，验证控制器对 stale/failure 的处理。
  void emit(TrackPlaybackSnapshot snapshot) {
    if (_disposed) {
      return;
    }
    _snapshot = snapshot;
    _snapshotController.add(snapshot);
  }

  @override
  Future<void> load(
    PlayableSource source, {
    Duration initialPosition = Duration.zero,
  }) async {
    _record(FakePlayerCommandKind.load, position: initialPosition);
    emit(
      TrackPlaybackSnapshot(
        trackId: trackId,
        phase: TrackPlaybackPhase.loading,
        playRequested: false,
        position: initialPosition,
        duration: knownDuration,
        effectiveVolume: _snapshot.effectiveVolume,
      ),
    );
    await _delayIfConfigured(FakePlayerCommandKind.load);
    _throwIfConfigured(FakePlayerCommandKind.load);
    emit(
      TrackPlaybackSnapshot(
        trackId: trackId,
        phase: TrackPlaybackPhase.ready,
        playRequested: false,
        position: initialPosition,
        duration: knownDuration,
        effectiveVolume: _snapshot.effectiveVolume,
      ),
    );
  }

  @override
  Future<void> play() async {
    _record(FakePlayerCommandKind.play);
    await _delayIfConfigured(FakePlayerCommandKind.play);
    _throwIfConfigured(FakePlayerCommandKind.play);
    emit(
      _snapshot.copyWith(
        phase: TrackPlaybackPhase.playing,
        playRequested: true,
      ),
    );
  }

  @override
  Future<void> pause() async {
    _record(FakePlayerCommandKind.pause);
    await _delayIfConfigured(FakePlayerCommandKind.pause);
    _throwIfConfigured(FakePlayerCommandKind.pause);
    emit(
      _snapshot.copyWith(
        phase: TrackPlaybackPhase.paused,
        playRequested: false,
      ),
    );
  }

  @override
  Future<void> stop() async {
    _record(FakePlayerCommandKind.stop);
    await _delayIfConfigured(FakePlayerCommandKind.stop);
    _throwIfConfigured(FakePlayerCommandKind.stop);
    emit(
      _snapshot.copyWith(
        phase: TrackPlaybackPhase.stopped,
        position: Duration.zero,
        playRequested: false,
      ),
    );
  }

  @override
  Future<void> seek(Duration position) async {
    _record(FakePlayerCommandKind.seek, position: position);
    await _delayIfConfigured(FakePlayerCommandKind.seek);
    _throwIfConfigured(FakePlayerCommandKind.seek);
    emit(
      _snapshot.copyWith(
        phase: _snapshot.phase == TrackPlaybackPhase.completed
            ? TrackPlaybackPhase.paused
            : _snapshot.phase,
        position: position,
        playRequested: false,
      ),
    );
  }

  @override
  Future<void> setVolume(double value) async {
    _record(FakePlayerCommandKind.setVolume, volume: value);
    await _delayIfConfigured(FakePlayerCommandKind.setVolume);
    _throwIfConfigured(FakePlayerCommandKind.setVolume);
    emit(_snapshot.copyWith(effectiveVolume: value));
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _record(FakePlayerCommandKind.dispose);
    _disposed = true;
    emit(
      _snapshot.copyWith(
        phase: TrackPlaybackPhase.disposed,
        playRequested: false,
      ),
    );
    await _snapshotController.close();
  }

  Future<void> _delayIfConfigured(FakePlayerCommandKind kind) async {
    final delay = commandDelays[kind];
    if (delay != null && delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
  }

  void _record(
    FakePlayerCommandKind kind, {
    Duration? position,
    double? volume,
  }) {
    if (_disposed && kind != FakePlayerCommandKind.dispose) {
      throw ResourceDisposedFailure();
    }
    commands.add(FakePlayerCommand(kind, position: position, volume: volume));
  }

  void _throwIfConfigured(FakePlayerCommandKind kind) {
    final failure = failurePlan.forCommand(kind);
    if (failure != null) {
      throw failure;
    }
  }
}

/// 按轨道 ID 管理 fake，确保一个活动轨道对应一个播放器实例。
final class FakeTrackPlayerFactory implements TrackPlayerFactory {
  FakeTrackPlayerFactory({
    this.failurePlans = const <ProjectTrackId, FakePlayerFailurePlan>{},
    this.durations = const <ProjectTrackId, Duration?>{},
    this.commandDelays =
        const <ProjectTrackId, Map<FakePlayerCommandKind, Duration>>{},
  });

  final Map<ProjectTrackId, FakePlayerFailurePlan> failurePlans;
  final Map<ProjectTrackId, Duration?> durations;
  final Map<ProjectTrackId, Map<FakePlayerCommandKind, Duration>> commandDelays;
  final Map<ProjectTrackId, FakeTrackPlayer> created =
      <ProjectTrackId, FakeTrackPlayer>{};
  final List<FakeTrackPlayer> createdInstances = <FakeTrackPlayer>[];

  @override
  FakeTrackPlayer create(ProjectTrackId trackId) {
    final player = FakeTrackPlayer(
      trackId: trackId,
      failurePlan: failurePlans[trackId] ?? const FakePlayerFailurePlan(),
      knownDuration: durations[trackId],
      commandDelays:
          commandDelays[trackId] ?? const <FakePlayerCommandKind, Duration>{},
    );
    created[trackId] = player;
    createdInstances.add(player);
    return player;
  }
}
