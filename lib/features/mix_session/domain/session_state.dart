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
/// 应用内部多轨混音策略；不承诺与其他 App 同时输出。
enum AudioPolicy { applicationMixing, exclusive }

enum AudioPolicyFidelity { exact, bestEffort, unsupported }

/// 后台播放能力在当前平台和验证阶段的状态。
enum BackgroundPlaybackAvailability {
  /// 平台或应用配置不提供后台播放。
  unavailable,

  /// 只承诺前台播放，尚未启用后台播放。
  foregroundOnly,

  /// 已实现适配，但尚未完成对应实体设备验证。
  implementedButUnverified,

  /// 已通过当前发布门槛并可用。
  available,
}

/// 系统媒体 play/pause 控制在当前平台和验证阶段的状态。
enum SystemMediaControlAvailability {
  /// 平台不提供系统媒体控制。
  unavailable,

  /// 只提供应用内前台控制。
  foregroundOnly,

  /// 已实现适配，但尚未完成对应实体设备验证。
  implementedButUnverified,

  /// 已通过当前发布门槛并可用。
  available,
}

/// 后台媒体能力的语义保真度。
enum BackgroundMediaCapabilityFidelity {
  exact,
  bestEffort,
  unsupported,
  unverified,
}

/// 平台能力证据状态，区分“不可用”和“已实现但尚未验证”。
enum PlatformCapabilityEvidenceStatus { notApplicable, unverified, verified }

/// 能力枚举的语义别名，避免应用层重新定义同一组状态。
typedef MediaCapabilityFidelity = BackgroundMediaCapabilityFidelity;
typedef CapabilityEvidenceStatus = PlatformCapabilityEvidenceStatus;
typedef BackgroundPlaybackSupport = BackgroundPlaybackAvailability;
typedef SystemMediaControlSupport = SystemMediaControlAvailability;

final class PlatformCapabilities {
  const PlatformCapabilities({
    required this.durableManagedImport,
    required this.sessionOnlyFilePlayback,
    required this.restartRecovery,
    required this.localMediaPlayback,
    required this.audioPolicyFidelity,
    this.experimental = false,
    this.backgroundPlaybackAvailability =
        BackgroundPlaybackAvailability.foregroundOnly,
    this.systemMediaControlAvailability =
        SystemMediaControlAvailability.foregroundOnly,
    this.backgroundPlaybackFidelity =
        BackgroundMediaCapabilityFidelity.bestEffort,
    this.systemMediaControlFidelity =
        BackgroundMediaCapabilityFidelity.bestEffort,
    this.evidenceStatus = PlatformCapabilityEvidenceStatus.notApplicable,
  });

  final bool durableManagedImport;
  final bool sessionOnlyFilePlayback;
  final bool restartRecovery;
  final bool localMediaPlayback;
  final AudioPolicyFidelity audioPolicyFidelity;
  final bool experimental;

  /// 后台播放的可用性和验证状态。
  final BackgroundPlaybackAvailability backgroundPlaybackAvailability;

  /// 系统媒体控制的可用性和验证状态。
  final SystemMediaControlAvailability systemMediaControlAvailability;

  /// 后台播放语义的实际保真度。
  final BackgroundMediaCapabilityFidelity backgroundPlaybackFidelity;

  /// 系统媒体控制语义的实际保真度。
  final BackgroundMediaCapabilityFidelity systemMediaControlFidelity;

  /// 当前平台能力声明的证据状态。
  final PlatformCapabilityEvidenceStatus evidenceStatus;

  /// 简短命名别名，便于应用层投影能力。
  BackgroundPlaybackAvailability get backgroundPlayback =>
      backgroundPlaybackAvailability;

  /// 简短命名别名，便于应用层投影能力。
  SystemMediaControlAvailability get systemMediaControls =>
      systemMediaControlAvailability;

  /// 后台播放是否已经实现且可被运行时尝试。
  bool get backgroundPlaybackImplemented =>
      backgroundPlaybackAvailability ==
          BackgroundPlaybackAvailability.available ||
      backgroundPlaybackAvailability ==
          BackgroundPlaybackAvailability.implementedButUnverified;

  /// 系统媒体控制是否已经实现且可被运行时尝试。
  bool get systemMediaControlsImplemented =>
      systemMediaControlAvailability ==
          SystemMediaControlAvailability.available ||
      systemMediaControlAvailability ==
          SystemMediaControlAvailability.implementedButUnverified;

  /// 后台播放是否是当前已验证能力。
  bool get backgroundPlaybackAvailable =>
      backgroundPlaybackAvailability ==
      BackgroundPlaybackAvailability.available;

  /// 系统媒体控制是否是当前已验证能力。
  bool get systemMediaControlsAvailable =>
      systemMediaControlAvailability ==
      SystemMediaControlAvailability.available;

  /// Creates a capability snapshot for an adapter initialization outcome.
  PlatformCapabilities copyWith({
    bool? durableManagedImport,
    bool? sessionOnlyFilePlayback,
    bool? restartRecovery,
    bool? localMediaPlayback,
    AudioPolicyFidelity? audioPolicyFidelity,
    bool? experimental,
    BackgroundPlaybackAvailability? backgroundPlaybackAvailability,
    SystemMediaControlAvailability? systemMediaControlAvailability,
    BackgroundMediaCapabilityFidelity? backgroundPlaybackFidelity,
    BackgroundMediaCapabilityFidelity? systemMediaControlFidelity,
    PlatformCapabilityEvidenceStatus? evidenceStatus,
  }) {
    return PlatformCapabilities(
      durableManagedImport: durableManagedImport ?? this.durableManagedImport,
      sessionOnlyFilePlayback:
          sessionOnlyFilePlayback ?? this.sessionOnlyFilePlayback,
      restartRecovery: restartRecovery ?? this.restartRecovery,
      localMediaPlayback: localMediaPlayback ?? this.localMediaPlayback,
      audioPolicyFidelity: audioPolicyFidelity ?? this.audioPolicyFidelity,
      experimental: experimental ?? this.experimental,
      backgroundPlaybackAvailability:
          backgroundPlaybackAvailability ?? this.backgroundPlaybackAvailability,
      systemMediaControlAvailability:
          systemMediaControlAvailability ?? this.systemMediaControlAvailability,
      backgroundPlaybackFidelity:
          backgroundPlaybackFidelity ?? this.backgroundPlaybackFidelity,
      systemMediaControlFidelity:
          systemMediaControlFidelity ?? this.systemMediaControlFidelity,
      evidenceStatus: evidenceStatus ?? this.evidenceStatus,
    );
  }

  static const PlatformCapabilities native = PlatformCapabilities(
    durableManagedImport: true,
    sessionOnlyFilePlayback: false,
    restartRecovery: true,
    localMediaPlayback: true,
    audioPolicyFidelity: AudioPolicyFidelity.bestEffort,
    backgroundPlaybackFidelity: BackgroundMediaCapabilityFidelity.unsupported,
    systemMediaControlFidelity: BackgroundMediaCapabilityFidelity.unsupported,
  );

  /// 桌面平台的前台播放能力；不承诺系统媒体中心集成。
  static const PlatformCapabilities
  desktopForegroundOnly = PlatformCapabilities(
    durableManagedImport: true,
    sessionOnlyFilePlayback: false,
    restartRecovery: true,
    localMediaPlayback: true,
    audioPolicyFidelity: AudioPolicyFidelity.bestEffort,
    backgroundPlaybackAvailability:
        BackgroundPlaybackAvailability.foregroundOnly,
    systemMediaControlAvailability:
        SystemMediaControlAvailability.foregroundOnly,
    backgroundPlaybackFidelity: BackgroundMediaCapabilityFidelity.unsupported,
    systemMediaControlFidelity: BackgroundMediaCapabilityFidelity.unsupported,
  );

  /// 桌面平台前台能力的简短别名。
  static const PlatformCapabilities desktop = desktopForegroundOnly;

  /// iOS 适配通过实体设备门槛后的能力模板。
  static const PlatformCapabilities iosVerified = PlatformCapabilities(
    durableManagedImport: true,
    sessionOnlyFilePlayback: false,
    restartRecovery: true,
    localMediaPlayback: true,
    audioPolicyFidelity: AudioPolicyFidelity.bestEffort,
    backgroundPlaybackAvailability: BackgroundPlaybackAvailability.available,
    systemMediaControlAvailability: SystemMediaControlAvailability.available,
    backgroundPlaybackFidelity: BackgroundMediaCapabilityFidelity.exact,
    systemMediaControlFidelity: BackgroundMediaCapabilityFidelity.exact,
    evidenceStatus: PlatformCapabilityEvidenceStatus.verified,
  );

  /// iOS adapter is implemented but remains unverified until physical-device
  /// acceptance is executed; this is the truthful development default.
  static const PlatformCapabilities
  iosImplementedButUnverified = PlatformCapabilities(
    durableManagedImport: true,
    sessionOnlyFilePlayback: false,
    restartRecovery: true,
    localMediaPlayback: true,
    audioPolicyFidelity: AudioPolicyFidelity.bestEffort,
    backgroundPlaybackAvailability:
        BackgroundPlaybackAvailability.implementedButUnverified,
    systemMediaControlAvailability:
        SystemMediaControlAvailability.implementedButUnverified,
    backgroundPlaybackFidelity: BackgroundMediaCapabilityFidelity.unverified,
    systemMediaControlFidelity: BackgroundMediaCapabilityFidelity.unverified,
    evidenceStatus: PlatformCapabilityEvidenceStatus.unverified,
  );

  /// Android 适配已实现但尚未完成实体设备验收的能力模板。
  static const PlatformCapabilities
  androidImplementedButUnverified = PlatformCapabilities(
    durableManagedImport: true,
    sessionOnlyFilePlayback: false,
    restartRecovery: true,
    localMediaPlayback: true,
    audioPolicyFidelity: AudioPolicyFidelity.bestEffort,
    backgroundPlaybackAvailability:
        BackgroundPlaybackAvailability.implementedButUnverified,
    systemMediaControlAvailability:
        SystemMediaControlAvailability.implementedButUnverified,
    backgroundPlaybackFidelity: BackgroundMediaCapabilityFidelity.unverified,
    systemMediaControlFidelity: BackgroundMediaCapabilityFidelity.unverified,
    evidenceStatus: PlatformCapabilityEvidenceStatus.unverified,
  );

  /// 常用的 Android 能力别名。
  static const PlatformCapabilities androidUnverified =
      androidImplementedButUnverified;

  /// Android 能力的简短别名。
  static const PlatformCapabilities android = androidImplementedButUnverified;

  static const PlatformCapabilities webExperimental = PlatformCapabilities(
    durableManagedImport: false,
    sessionOnlyFilePlayback: true,
    restartRecovery: false,
    localMediaPlayback: true,
    audioPolicyFidelity: AudioPolicyFidelity.bestEffort,
    backgroundPlaybackAvailability:
        BackgroundPlaybackAvailability.foregroundOnly,
    systemMediaControlAvailability:
        SystemMediaControlAvailability.foregroundOnly,
    backgroundPlaybackFidelity: BackgroundMediaCapabilityFidelity.unsupported,
    systemMediaControlFidelity: BackgroundMediaCapabilityFidelity.unsupported,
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
