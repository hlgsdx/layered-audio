import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart'
    as values;

/// 聚合控制在没有具体播放器插件状态时使用的运输模式。
enum AggregateTransportMode {
  idle,
  playing,
  pausedByMaster,
  pausedByInterruption,
  stopped,
}

/// 主界面展示的聚合播放状态，由快照和编排模式纯函数推导。
enum MasterPlaybackState {
  idle,
  playing,
  mixed,
  pausedByMaster,
  pausedByInterruption,
  stopped,
  degraded,
}

/// 用户单轨意图，用来区别显式暂停和编排造成的暂停。
enum TrackPlaybackIntent {
  none,
  userPlaying,
  userPaused,
  userStopped,
  keepPaused,
}

/// 聚合暂停时捕获的轨道集合，与系统中断计划严格分离。
final class AggregateResumePlan {
  AggregateResumePlan({
    required Iterable<ProjectTrackId> trackIds,
    required this.epoch,
  }) : trackIds = Set<ProjectTrackId>.unmodifiable(trackIds);

  final Set<ProjectTrackId> trackIds;
  final int epoch;

  /// 显式移除一条轨道，保留原计划 epoch 以便异步命令防陈旧。
  AggregateResumePlan without(ProjectTrackId trackId) {
    return AggregateResumePlan(
      trackIds: {...trackIds}..remove(trackId),
      epoch: epoch,
    );
  }
}

/// 系统中断恢复计划，拥有独立中断身份、epoch 和用户 opt-out 集合。
final class InterruptionResumePlan {
  InterruptionResumePlan({
    required Iterable<ProjectTrackId> trackIds,
    required this.interruptionId,
    required this.epoch,
    Iterable<ProjectTrackId> optedOutTrackIds = const <ProjectTrackId>{},
  }) : trackIds = Set<ProjectTrackId>.unmodifiable(trackIds),
       optedOutTrackIds = Set<ProjectTrackId>.unmodifiable(optedOutTrackIds);

  final Set<ProjectTrackId> trackIds;
  final String interruptionId;
  final int epoch;
  final Set<ProjectTrackId> optedOutTrackIds;

  Set<ProjectTrackId> get eligibleTrackIds =>
      trackIds.difference(optedOutTrackIds);

  /// 记录用户明确保持暂停的轨道，即使后端已经处于 paused。
  InterruptionResumePlan keepPaused(ProjectTrackId trackId) {
    return InterruptionResumePlan(
      trackIds: trackIds,
      interruptionId: interruptionId,
      epoch: epoch,
      optedOutTrackIds: {...optedOutTrackIds, trackId},
    );
  }

  /// 从计划中删除已停止、已播放或已移除的轨道。
  InterruptionResumePlan without(ProjectTrackId trackId) {
    return InterruptionResumePlan(
      trackIds: {...trackIds}..remove(trackId),
      interruptionId: interruptionId,
      epoch: epoch,
      optedOutTrackIds: {...optedOutTrackIds}..remove(trackId),
    );
  }
}

/// 平台能力先于文件操作公开，Web 的 session-only 能力不会伪装成持久化。
enum AudioPolicy { mixWithOthers, exclusive }

enum AudioPolicyFidelity { exact, bestEffort, unsupported }

final class PlatformCapabilities {
  const PlatformCapabilities({
    required this.durableManagedImport,
    required this.sessionOnlyFilePlayback,
    required this.restartRecovery,
    required this.localMediaPlayback,
    required this.audioPolicyFidelity,
    this.experimental = false,
  });

  final bool durableManagedImport;
  final bool sessionOnlyFilePlayback;
  final bool restartRecovery;
  final bool localMediaPlayback;
  final AudioPolicyFidelity audioPolicyFidelity;
  final bool experimental;

  static const PlatformCapabilities native = PlatformCapabilities(
    durableManagedImport: true,
    sessionOnlyFilePlayback: false,
    restartRecovery: true,
    localMediaPlayback: true,
    audioPolicyFidelity: AudioPolicyFidelity.bestEffort,
  );

  static const PlatformCapabilities webExperimental = PlatformCapabilities(
    durableManagedImport: false,
    sessionOnlyFilePlayback: true,
    restartRecovery: false,
    localMediaPlayback: true,
    audioPolicyFidelity: AudioPolicyFidelity.bestEffort,
    experimental: true,
  );
}

/// 只在应用层计算每条播放器的有效音量，不假设平台有 master bus。
double effectiveVolume({
  required values.Volume master,
  required values.Volume track,
  required bool muted,
}) {
  return values.effectiveVolume(
    masterVolume: master.value,
    trackVolume: track.value,
    muted: muted,
  );
}

/// 按规格统计 playing 和 play-requested buffering，不推导共同时间轴。
int playingCount(Iterable<TrackPlaybackSnapshot> snapshots) {
  return snapshots
      .where(
        (snapshot) =>
            snapshot.phase == TrackPlaybackPhase.playing ||
            (snapshot.phase == TrackPlaybackPhase.buffering &&
                snapshot.playRequested),
      )
      .length;
}

/// 纯函数推导聚合状态，避免 Widget 从图标反推 resume 语义。
MasterPlaybackState deriveMasterPlaybackState({
  required Iterable<TrackPlaybackSnapshot> snapshots,
  required AggregateTransportMode transportMode,
}) {
  final values = snapshots.toList(growable: false);
  if (transportMode == AggregateTransportMode.pausedByMaster) {
    return MasterPlaybackState.pausedByMaster;
  }
  if (transportMode == AggregateTransportMode.pausedByInterruption) {
    return MasterPlaybackState.pausedByInterruption;
  }
  if (values.any((snapshot) => snapshot.phase == TrackPlaybackPhase.failed)) {
    return MasterPlaybackState.degraded;
  }
  final count = playingCount(values);
  if (count == 0) {
    if (transportMode == AggregateTransportMode.stopped ||
        values.any(
          (snapshot) => snapshot.phase == TrackPlaybackPhase.stopped,
        )) {
      return MasterPlaybackState.stopped;
    }
    return MasterPlaybackState.idle;
  }
  return count == values.length
      ? MasterPlaybackState.playing
      : MasterPlaybackState.mixed;
}
