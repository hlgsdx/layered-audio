import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/app/media_importer.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/media_library/application/local_file_picker.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/app_database.dart'
    as db;
import 'package:layered_audio/features/media_library/infrastructure/persistence/project_store.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/checkpoint_coordinator.dart';
import 'package:layered_audio/core/lifecycle/clock.dart';
import 'package:layered_audio/features/background_media/application/background_media_coordinator.dart';
import 'package:layered_audio/features/background_media/domain/system_media_session.dart';
import 'package:layered_audio/features/background_media/infrastructure/audio_service_system_media_session.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/application/track_controller.dart';
import 'package:layered_audio/features/mix_session/infrastructure/audio_policy.dart';
import 'package:layered_audio/features/mix_session/infrastructure/audio_session_coordinator.dart';
import 'package:layered_audio/features/mix_session/infrastructure/just_audio_track_player.dart';
import 'package:layered_audio/features/mix_session/infrastructure/just_audio_backend.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';

import 'default_database.dart';
import 'default_media_import.dart';

/// 启动所需的持久化、播放器和平台能力依赖，避免在 Widget 中创建后端对象。
final class AppBootstrap {
  AppBootstrap({
    required this.database,
    this.playerFactory = const JustAudioTrackPlayerFactory(),
    ProjectStore? projectStore,
    this.capabilities = PlatformCapabilities.native,
    this.audioSessionCoordinator,
    this.systemMediaSession,
    this.mediaImporterFactory,
    this.platform,
    this.defaultProjectTitle = '叠声',
  }) : projectStore = projectStore ?? ProjectStore(database);

  /// 创建面向各平台的默认应用依赖；Web 只声明实验性当前会话能力。
  factory AppBootstrap.platformDefault() {
    final web = kIsWeb;
    final target = defaultTargetPlatform;
    final platformName = web ? 'web' : target.name;
    final isMobile =
        !web &&
        (target == TargetPlatform.iOS || target == TargetPlatform.android);
    initializeJustAudioBackend();
    return AppBootstrap(
      database: createDefaultDatabase(),
      capabilities: web
          ? PlatformCapabilities.webExperimental
          : target == TargetPlatform.iOS
          ? PlatformCapabilities.iosImplementedButUnverified
          : target == TargetPlatform.android
          ? PlatformCapabilities.androidImplementedButUnverified
          : PlatformCapabilities.desktopForegroundOnly,
      audioSessionCoordinator: web ? null : AudioSessionCoordinator(),
      systemMediaSession: isMobile
          ? AudioServiceSystemMediaSession(platform: platformName)
          : null,
      mediaImporterFactory: createDefaultMediaImporter,
      platform: platformName,
    );
  }

  /// Drift 数据库连接，生命周期由启动器统一关闭。
  final db.AppDatabase database;

  /// 当前项目和媒体关联的持久化服务。
  final ProjectStore projectStore;

  /// 每条轨道播放器的创建边界，Widget 不直接接触具体后端。
  final TrackPlayerFactory playerFactory;

  /// 启动时公开给页面的能力快照。
  final PlatformCapabilities capabilities;

  /// 统一处理系统音频中断和输出路由变化的协调器。
  final AudioSessionCoordinator? audioSessionCoordinator;

  /// 可选的系统媒体控制适配器。
  final SystemMediaSession? systemMediaSession;

  /// 按平台创建本地或会话级媒体导入服务的工厂。
  final Future<AppMediaImporter?> Function(ProjectStore store)?
  mediaImporterFactory;

  /// 传给平台失败诊断和能力映射的稳定平台名称。
  final String? platform;

  /// 没有项目时创建的默认项目标题。
  final String defaultProjectTitle;

  /// 释放后阻止再次初始化依赖。
  bool _disposed = false;

  /// 恢复当前项目、创建独立轨道控制器，并为每条轨道解析托管来源。
  Future<BootstrappedProject> initialize() async {
    if (_disposed) {
      throw ResourceDisposedFailure();
    }
    // 先恢复项目和持久化检查点，再创建运行时播放器；任何播放器实例都不
    // 进入数据库模型。
    final stored = await projectStore.ensureCurrentProject(
      defaultTitle: defaultProjectTitle,
    );
    final checkpoint = CheckpointCoordinator(
      clock: const SystemClock(),
      sink: ProjectStoreCheckpointSink(projectStore, stored.project.id),
      persistMasterVolume: (volume) =>
          projectStore.setMasterVolume(stored.project.id, volume),
    );
    // 能力快照先按配置创建；系统媒体初始化失败时只替换后台相关字段。
    var effectiveCapabilities = capabilities;
    BackgroundMediaSessionInitializationFailed? backgroundMediaFailure;
    final mediaSession = systemMediaSession;
    // 系统媒体会话是可选能力。初始化失败只降级对应能力，不影响前台多轨播放。
    if (mediaSession != null) {
      try {
        await mediaSession.initialize();
      } catch (error, stackTrace) {
        backgroundMediaFailure =
            error is BackgroundMediaSessionInitializationFailed
            ? error
            : BackgroundMediaFailureMapper.initialization(
                error: error,
                stackTrace: stackTrace,
                platform: platform ?? defaultTargetPlatform.name,
              );
        effectiveCapabilities = capabilities.copyWith(
          backgroundPlaybackAvailability:
              BackgroundPlaybackAvailability.unavailable,
          systemMediaControlAvailability:
              SystemMediaControlAvailability.unavailable,
          backgroundPlaybackFidelity:
              BackgroundMediaCapabilityFidelity.unsupported,
          systemMediaControlFidelity:
              BackgroundMediaCapabilityFidelity.unsupported,
        );
      }
    }
    final session = MixSessionController(
      project: stored.project,
      tracks: stored.tracks,
      playerFactory: playerFactory,
      capabilities: effectiveCapabilities,
      onMasterVolumeChanged: (volume) {
        checkpoint.recordMasterVolume(volume);
        checkpoint.scheduleControlFlush();
        return Future<void>.value();
      },
    );
    final trackSubscriptions =
        <ProjectTrackId, StreamSubscription<TrackControllerState>>{};
    Future<void> safeSemanticFlush() async {
      try {
        await checkpoint.onSemanticEvent();
      } catch (_) {
        // 持久化失败会保留在协调器的待写入批次中，不能阻断播放器释放。
      }
    }

    final previousStates = <ProjectTrackId, TrackControllerState>{};
    // 每条轨道独立订阅，用于批量记录位置、音量、静音和完成状态。
    for (final track in stored.tracks) {
      trackSubscriptions[track.id] = _subscribeToCheckpoint(
        session: session,
        trackId: track.id,
        checkpoint: checkpoint,
        previousStates: previousStates,
        onSemanticFlush: safeSemanticFlush,
      );
    }
    final periodicTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(
        checkpoint.onPeriodicTick().catchError((_) {
          // 下一次周期仍会重试待写入批次，播放状态不因数据库失败而停止。
        }),
      );
    });
    BackgroundMediaCoordinator? backgroundMediaCoordinator;
    try {
      final mediaImporter = await mediaImporterFactory?.call(projectStore);
      // 先解析并加载每条托管资产；单条资产缺失只隔离为该轨道失败。
      for (final track in stored.tracks) {
        final asset = stored.assets[track.mediaAssetId];
        if (asset == null) {
          await session.markTrackFailure(
            track.id,
            AudioFileMissing(
              diagnosticMetadata: <String, String>{
                'trackId': track.id.value,
                'assetId': track.mediaAssetId.value,
                'operation': 'restore_project',
              },
            ),
          );
          continue;
        }
        await session.loadTrack(
          track.id,
          LocalPlayableSource(assetId: asset.id, locator: asset.managedLocator),
        );
      }

      final coordinator = audioSessionCoordinator;
      // 应用只注册一个音频会话协调器，避免多个播放器各自处理系统中断。
      if (coordinator != null) {
        await coordinator.initialize(
          policy: AudioPolicy.applicationMixing,
          platform: platform ?? defaultTargetPlatform.name,
          eventHandler: (event) async {
            switch (event.type) {
              case AudioSessionEventType.interruptionBegan:
                await session.beginInterruption(
                  interruptionId: event.interruptionId ?? 'interruption',
                );
              case AudioSessionEventType.interruptionEnded:
                await session.endInterruption();
              case AudioSessionEventType.routeLoss:
                await session.beginInterruption(
                  interruptionId: event.interruptionId ?? 'route-loss',
                );
            }
          },
        );
      }
      // 播放器和音频会话健康后才绑定系统媒体投影，避免发布半初始化状态。
      if (mediaSession != null && backgroundMediaFailure == null) {
        backgroundMediaCoordinator = BackgroundMediaCoordinator(
          mediaSession: mediaSession,
        );
        try {
          await backgroundMediaCoordinator.bindProject(
            project: stored.project,
            session: session,
          );
        } catch (error, stackTrace) {
          backgroundMediaFailure =
              error is BackgroundMediaSessionInitializationFailed
              ? error
              : BackgroundMediaFailureMapper.initialization(
                  error: error,
                  stackTrace: stackTrace,
                  platform: platform ?? defaultTargetPlatform.name,
                  operation: 'bind',
                );
          await backgroundMediaCoordinator.shutdown();
          backgroundMediaCoordinator = null;
          effectiveCapabilities = effectiveCapabilities.copyWith(
            backgroundPlaybackAvailability:
                BackgroundPlaybackAvailability.unavailable,
            systemMediaControlAvailability:
                SystemMediaControlAvailability.unavailable,
            backgroundPlaybackFidelity:
                BackgroundMediaCapabilityFidelity.unsupported,
            systemMediaControlFidelity:
                BackgroundMediaCapabilityFidelity.unsupported,
          );
        }
      }
      return BootstrappedProject(
        database: database,
        projectStore: projectStore,
        project: stored.project,
        tracks: stored.tracks,
        assets: stored.assets,
        session: session,
        audioSessionCoordinator: coordinator,
        mediaImporter: mediaImporter,
        checkpoint: checkpoint,
        trackSubscriptions: trackSubscriptions,
        previousStates: previousStates,
        periodicTimer: periodicTimer,
        systemMediaSession: mediaSession,
        backgroundMediaCoordinator: backgroundMediaCoordinator,
        backgroundMediaFailure: backgroundMediaFailure,
      );
    } catch (_) {
      periodicTimer.cancel();
      for (final subscription in trackSubscriptions.values) {
        await subscription.cancel();
      }
      await checkpoint.dispose();
      await backgroundMediaCoordinator?.shutdown();
      if (backgroundMediaCoordinator == null) {
        await mediaSession?.dispose();
      }
      await session.dispose();
      rethrow;
    }
  }

  /// 应用根卸载时释放数据库连接；运行时播放器由 BootstrappedProject 释放。
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await database.close();
  }
}

/// 当前项目的运行时聚合，持有控制器但不把播放器写入持久化模型。
final class BootstrappedProject {
  BootstrappedProject({
    required this.database,
    required this.projectStore,
    required MixProject project,
    required Iterable<ProjectTrack> tracks,
    required Map<MediaAssetId, MediaAsset> assets,
    required this.session,
    required this.audioSessionCoordinator,
    required this.mediaImporter,
    required this.checkpoint,
    required this.trackSubscriptions,
    required this.previousStates,
    required this.periodicTimer,
    required this.systemMediaSession,
    required this.backgroundMediaCoordinator,
    required this.backgroundMediaFailure,
  }) : _project = project,
       _tracks = List<ProjectTrack>.unmodifiable(tracks),
       _assets = Map<MediaAssetId, MediaAsset>.unmodifiable(assets);

  /// 当前项目的数据库连接和持久化入口。
  final db.AppDatabase database;

  /// 用于刷新项目、资产和轨道关系的存储服务。
  final ProjectStore projectStore;

  /// 当前运行时的聚合会话控制器。
  final MixSessionController session;

  /// 应用级系统音频事件协调器。
  final AudioSessionCoordinator? audioSessionCoordinator;

  /// 当前平台的导入和孤儿媒体清理入口。
  final AppMediaImporter? mediaImporter;

  /// 位置、音量、静音和完成状态的批量检查点协调器。
  final CheckpointCoordinator checkpoint;

  /// 每条轨道的检查点订阅，随运行时一起释放。
  final Map<ProjectTrackId, StreamSubscription<TrackControllerState>>
  trackSubscriptions;

  /// 用于区分位置更新与控制字段/阶段变化的前一份状态。
  final Map<ProjectTrackId, TrackControllerState> previousStates;

  /// 每秒驱动周期检查点，不直接驱动播放器。
  final Timer periodicTimer;

  /// 可选的系统媒体会话资源；若已被协调器接管则由协调器释放。
  final SystemMediaSession? systemMediaSession;

  /// 当前项目的系统媒体 generation 协调器。
  final BackgroundMediaCoordinator? backgroundMediaCoordinator;

  /// 后台媒体初始化降级原因，供页面或诊断展示。
  final BackgroundMediaSessionInitializationFailed? backgroundMediaFailure;

  /// 当前会话所使用的资产快照。
  Map<MediaAssetId, MediaAsset> _assets;

  /// 当前页面展示的项目元数据快照。
  MixProject _project;

  /// 当前页面展示的有序轨道列表。
  List<ProjectTrack> _tracks;

  /// 防止重复释放运行时拥有的资源。
  bool _disposed = false;

  /// 只在从非交互状态第一次离开前台时执行一次语义刷新。
  bool _interactiveForeground = true;

  /// 当前项目元数据；返回的是运行时内部的不可变领域对象。
  MixProject get project => _project;

  /// 当前项目有序轨道列表。
  List<ProjectTrack> get tracks => _tracks;

  /// 当前资产索引的只读视图。
  Map<MediaAssetId, MediaAsset> get assets =>
      Map<MediaAssetId, MediaAsset>.unmodifiable(_assets);

  /// 执行原生批量导入，并把新项目轨道加载进当前运行时。
  Future<ImportBatchResult> importSelected({
    ImportCancellationToken? cancellationToken,
    ImportProgressCallback? onProgress,
  }) async {
    final importer = mediaImporter;
    if (importer == null) {
      return ImportBatchResult(
        items: const <ImportItemResult>[],
        selectionFailure: UnsupportedAudioFormat(
          userMessage: '当前平台暂不支持持久化本地导入',
        ),
      );
    }
    final result = await importer.importIntoProject(
      projectId: _project.id,
      cancellationToken: cancellationToken,
      onProgress: onProgress,
    );
    if (result.hasSuccess && session.state.capabilities.durableManagedImport) {
      final refreshed = await projectStore.openProject(_project.id);
      final existingIds = _tracks.map((track) => track.id).toSet();
      for (final track in refreshed.tracks.where(
        (item) => !existingIds.contains(item.id),
      )) {
        await session.addTrack(track);
        trackSubscriptions[track.id] = _subscribeToCheckpoint(
          session: session,
          trackId: track.id,
          checkpoint: checkpoint,
          previousStates: previousStates,
          onSemanticFlush: () async {
            try {
              await checkpoint.onSemanticEvent();
            } catch (_) {
              // 失败批次由协调器保留，下一次周期继续重试。
            }
          },
        );
        final asset = refreshed.assets[track.mediaAssetId];
        if (asset != null) {
          await session.loadTrack(
            track.id,
            LocalPlayableSource(
              assetId: asset.id,
              locator: asset.managedLocator,
            ),
          );
        }
      }
      _project = refreshed.project;
      _tracks = refreshed.tracks;
      _assets = refreshed.assets;
    } else if (result.hasSuccess) {
      for (final item in result.items.where((item) => item.succeeded)) {
        final track = item.track!;
        final asset = item.asset!;
        await session.addTrack(track);
        await session.loadTrack(
          track.id,
          PlayableSource(locator: asset.managedLocator, mediaAssetId: asset.id),
        );
        _tracks = List<ProjectTrack>.unmodifiable(<ProjectTrack>[
          ..._tracks,
          track,
        ]);
        _assets = <MediaAssetId, MediaAsset>{..._assets, asset.id: asset};
      }
      _project = _copyProject(trackIds: _tracks.map((track) => track.id));
    }
    return result;
  }

  /// 持久化并立即更新当前项目标题，页面无需打开项目浏览器。
  Future<MixProject> renameProject(String title) async {
    await projectStore.renameProject(_project.id, title);
    _project = _copyProject(title: title.trim());
    return _project;
  }

  /// 先释放被移除轨道的播放器，再事务删除项目轨道关联。
  Future<void> removeTrack(ProjectTrackId trackId) async {
    await trackSubscriptions.remove(trackId)?.cancel();
    await session.removeTrack(trackId);
    if (session.state.capabilities.durableManagedImport) {
      await projectStore.removeTrack(trackId);
    }
    _tracks = List<ProjectTrack>.unmodifiable(
      _tracks.where((track) => track.id != trackId),
    );
    _project = _copyProject(trackIds: _tracks.map((track) => track.id));
  }

  /// 持久化新顺序并将展示序号重建为连续值。
  Future<List<ProjectTrack>> reorderTracks(
    Iterable<ProjectTrack> orderedTracks,
  ) async {
    final ordered = orderedTracks.toList(growable: false);
    if (session.state.capabilities.durableManagedImport) {
      await projectStore.reorderTracks(
        _project.id,
        ordered.map((track) => track.id).toList(growable: false),
      );
    }
    _tracks = List<ProjectTrack>.unmodifiable(
      ordered.indexed.map((entry) => _copyTrack(entry.$2, order: entry.$1)),
    );
    _project = _copyProject(trackIds: _tracks.map((track) => track.id));
    return _tracks;
  }

  /// 进入非交互生命周期状态时只保存最近采样的位置，不暂停可播放轨道，
  /// 也不释放运行时；移动端后台播放仍由当前运行时对象负责。
  Future<void> handleLifecycleState(AppLifecycleState state) async {
    if (_disposed) {
      return;
    }
    if (state == AppLifecycleState.resumed) {
      _interactiveForeground = true;
      return;
    }
    if (!_interactiveForeground) {
      return;
    }
    _interactiveForeground = false;
    try {
      await checkpoint.onSemanticEvent();
    } catch (_) {
      // 保留 dirty checkpoint 批次交给既有周期任务重试；生命周期保存失败
      // 不能停止后台音频。
    }
  }

  /// 关闭系统音频监听和当前项目所有播放器，调用可重复执行。
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    periodicTimer.cancel();
    try {
      await session.flushPendingMasterVolume();
    } catch (_) {
      // 主音量持久化诊断与资源释放隔离，不能阻塞后续释放流程。
    }
    try {
      await checkpoint.onSemanticEvent();
    } catch (_) {
      // 最终 checkpoint 失败不能阻止后续播放器和订阅释放。
    }
    await backgroundMediaCoordinator?.shutdown();
    if (backgroundMediaCoordinator == null) {
      await systemMediaSession?.dispose();
    }
    for (final subscription in trackSubscriptions.values) {
      await subscription.cancel();
    }
    await checkpoint.dispose();
    await audioSessionCoordinator?.dispose();
    await session.dispose();
  }

  MixProject _copyProject({String? title, Iterable<ProjectTrackId>? trackIds}) {
    return MixProject(
      id: _project.id,
      title: title ?? _project.title,
      trackIds: trackIds ?? _project.trackIds,
      masterVolume: session.state.masterVolume,
      createdAt: _project.createdAt,
      updatedAt: DateTime.now().toUtc(),
      lastOpenedAt: _project.lastOpenedAt,
      schemaVersion: _project.schemaVersion,
    );
  }

  ProjectTrack _copyTrack(ProjectTrack track, {required int order}) {
    return ProjectTrack(
      id: track.id,
      projectId: track.projectId,
      mediaAssetId: track.mediaAssetId,
      title: track.title,
      order: order,
      volume: track.volume,
      muted: track.muted,
      savedPosition: track.savedPosition,
      completed: track.completed,
      createdAt: track.createdAt,
      updatedAt: DateTime.now().toUtc(),
    );
  }
}

/// 统一记录单轨检查点，并把控制字段变化压缩为一次防抖写入。
StreamSubscription<TrackControllerState> _subscribeToCheckpoint({
  required MixSessionController session,
  required ProjectTrackId trackId,
  required CheckpointCoordinator checkpoint,
  required Map<ProjectTrackId, TrackControllerState> previousStates,
  required Future<void> Function() onSemanticFlush,
}) {
  void record(TrackControllerState state) {
    checkpoint.record(
      trackId,
      TrackCheckpoint(
        position: state.snapshot.position,
        volume: state.trackVolume,
        muted: state.muted,
        completed: state.snapshot.phase == TrackPlaybackPhase.completed,
      ),
    );
    final previous = previousStates[trackId];
    previousStates[trackId] = state;
    if (previous == null) {
      return;
    }
    if (previous.trackVolume != state.trackVolume ||
        previous.muted != state.muted) {
      checkpoint.scheduleControlFlush();
    }
    if (previous.snapshot.phase != state.snapshot.phase) {
      unawaited(onSemanticFlush());
    }
  }

  record(session.trackState(trackId));
  return session.trackStates(trackId).listen(record);
}
