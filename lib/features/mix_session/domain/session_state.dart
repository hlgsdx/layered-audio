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

  /// 聚合暂停时捕获的、允许用户下一次播放恢复的轨道集合。
  final Set<ProjectTrackId> trackIds;

  /// 每次新的聚合捕获递增的版本，帮助调用方识别陈旧计划。
  final int epoch;

  /// 显式移除一条轨道，保留原计划版本以便异步命令防止陈旧。
  AggregateResumePlan without(ProjectTrackId trackId) {
    return AggregateResumePlan(
      trackIds: {...trackIds}..remove(trackId),
      epoch: epoch,
    );
  }
}

/// 系统中断恢复计划，拥有独立中断身份、版本和用户主动退出集合。
final class InterruptionResumePlan {
  InterruptionResumePlan({
    required Iterable<ProjectTrackId> trackIds,
    required this.interruptionId,
    required this.epoch,
    Iterable<ProjectTrackId> optedOutTrackIds = const <ProjectTrackId>{},
  }) : trackIds = Set<ProjectTrackId>.unmodifiable(trackIds),
       optedOutTrackIds = Set<ProjectTrackId>.unmodifiable(optedOutTrackIds);

  /// 系统中断开始时捕获的可听轨道集合。
  final Set<ProjectTrackId> trackIds;

  /// 当前系统中断的外部身份，用于匹配开始和结束事件。
  final String interruptionId;

  /// 与会话生命周期同步的恢复计划版本。
  final int epoch;

  /// 用户明确选择保持暂停的轨道，不参与自动恢复候选。
  final Set<ProjectTrackId> optedOutTrackIds;

  /// 同时属于捕获集合且没有被用户退出的轨道。
  Set<ProjectTrackId> get eligibleTrackIds =>
      trackIds.difference(optedOutTrackIds);

  /// 记录用户明确保持暂停的轨道，即使后端已经处于暂停状态。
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

/// 平台能力先于文件操作公开，Web 的仅当前会话能力不会伪装成持久化能力。
/// 应用内部采用多轨混音策略；不承诺与其他应用同时输出。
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

/// 系统媒体播放/暂停控制在当前平台和验证阶段的状态。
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

/// 描述当前平台可以安全向界面和应用层声明的能力集合。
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

  /// 是否可以将文件复制到应用托管目录并跨重启恢复。
  final bool durableManagedImport;

  /// 是否只支持当前会话中的文件引用。
  final bool sessionOnlyFilePlayback;

  /// 是否能从数据库恢复项目、轨道和播放检查点。
  final bool restartRecovery;

  /// 当前平台是否可以播放本地媒体。
  final bool localMediaPlayback;

  /// 应用内音频混音策略在当前平台的保真度。
  final AudioPolicyFidelity audioPolicyFidelity;

  /// 当前能力声明是否仍处于实验阶段。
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

  /// 根据平台适配器的初始化结果创建能力快照。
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

  /// iOS 适配器已经实现，但在实体设备验收完成前仍标记为未验证；这是开发
  /// 阶段应使用的真实能力声明。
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

/// 只在应用层计算每条播放器的有效音量，不假设平台提供主混音总线。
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

/// 按规格统计正在播放和请求播放的缓冲中轨道，不推导共同时间轴。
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

/// 用纯函数推导聚合状态，避免 Widget 从图标反向推断恢复语义。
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
