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

  final db.AppDatabase database;
  final ProjectStore projectStore;
  final TrackPlayerFactory playerFactory;
  final PlatformCapabilities capabilities;
  final AudioSessionCoordinator? audioSessionCoordinator;
  final SystemMediaSession? systemMediaSession;
  final Future<AppMediaImporter?> Function(ProjectStore store)?
  mediaImporterFactory;
  final String? platform;
  final String defaultProjectTitle;
  bool _disposed = false;

  /// 恢复当前项目、创建独立轨道控制器，并为每条轨道解析托管来源。
  Future<BootstrappedProject> initialize() async {
    if (_disposed) {
      throw ResourceDisposedFailure();
    }
    final stored = await projectStore.ensureCurrentProject(
      defaultTitle: defaultProjectTitle,
    );
    final checkpoint = CheckpointCoordinator(
      clock: const SystemClock(),
      sink: ProjectStoreCheckpointSink(projectStore, stored.project.id),
      persistMasterVolume: (volume) =>
          projectStore.setMasterVolume(stored.project.id, volume),
    );
    var effectiveCapabilities = capabilities;
    BackgroundMediaSessionInitializationFailed? backgroundMediaFailure;
    final mediaSession = systemMediaSession;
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
        // 持久化失败保留在 coordinator 的 dirty 批次中，不能阻断播放释放。
      }
    }

    final previousStates = <ProjectTrackId, TrackControllerState>{};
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
          // 下一次周期仍会重试 dirty 批次，播放状态不因数据库失败而停止。
        }),
      );
    });
    BackgroundMediaCoordinator? backgroundMediaCoordinator;
    try {
      final mediaImporter = await mediaImporterFactory?.call(projectStore);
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

  final db.AppDatabase database;
  final ProjectStore projectStore;
  final MixSessionController session;
  final AudioSessionCoordinator? audioSessionCoordinator;
  final AppMediaImporter? mediaImporter;
  final CheckpointCoordinator checkpoint;
  final Map<ProjectTrackId, StreamSubscription<TrackControllerState>>
  trackSubscriptions;
  final Map<ProjectTrackId, TrackControllerState> previousStates;
  final Timer periodicTimer;
  final SystemMediaSession? systemMediaSession;
  final BackgroundMediaCoordinator? backgroundMediaCoordinator;
  final BackgroundMediaSessionInitializationFailed? backgroundMediaFailure;
  Map<MediaAssetId, MediaAsset> _assets;
  MixProject _project;
  List<ProjectTrack> _tracks;
  bool _disposed = false;
  bool _interactiveForeground = true;

  MixProject get project => _project;

  List<ProjectTrack> get tracks => _tracks;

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
              // 失败批次由 coordinator 保留，下一次周期继续重试。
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

  /// Entering a non-interactive lifecycle state only checkpoints the latest
  /// sampled positions. It never pauses eligible players or disposes the
  /// runtime, so mobile background playback remains owned by this object.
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
      // Keep the dirty checkpoint batch for the existing periodic retry; a
      // lifecycle persistence failure must not stop background audio.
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
      // master-volume persistence diagnostics remain isolated from disposal.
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

/// 统一记录单轨 checkpoint，并把控制字段变化压缩为一次 debounce 写入。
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
