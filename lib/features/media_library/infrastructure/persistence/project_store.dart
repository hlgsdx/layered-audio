import 'package:drift/drift.dart';

import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';

import 'app_database.dart' as db;
import 'checkpoint_coordinator.dart';

/// 当前项目及其关联轨道的持久化聚合；不包含运行时播放器实例。
final class StoredProject {
  const StoredProject({
    required this.project,
    required this.tracks,
    required this.assets,
  });

  /// 项目级持久化快照。
  final MixProject project;

  /// 按持久化顺序加载的项目轨道。
  final List<ProjectTrack> tracks;

  /// 当前数据库中可供轨道引用的媒体资产索引。
  final Map<MediaAssetId, MediaAsset> assets;
}

/// 将会话的批量检查点绑定到当前项目，不把数据库写入扩散到播放器。
final class ProjectStoreCheckpointSink implements CheckpointSink {
  const ProjectStoreCheckpointSink(this.store, this.projectId);

  /// 接收批量检查点的项目存储服务。
  final ProjectStore store;

  /// 该 sink 绑定的项目身份。
  final ProjectId projectId;

  @override
  Future<void> persist(Map<ProjectTrackId, TrackCheckpoint> checkpoints) {
    return store.persistCheckpoint(projectId, checkpoints);
  }
}

/// 面向当前项目和媒体关联的最小 Drift 持久化服务。
final class ProjectStore {
  ProjectStore(this.database);

  /// Drift 数据库实例；查询和事务都集中在该服务中。
  final db.AppDatabase database;

  /// 没有项目时创建默认项目，否则打开最近记录过“最后打开时间”的项目。
  Future<StoredProject> ensureCurrentProject({
    String defaultTitle = 'Layered Audio',
  }) async {
    try {
      final latest =
          await (database.select(database.projects)
                ..orderBy([(row) => OrderingTerm.desc(row.lastOpenedAt)])
                ..limit(1))
              .getSingleOrNull();
      if (latest == null) {
        final now = DateTime.now().toUtc();
        final projectId = ProjectId('project-${now.microsecondsSinceEpoch}');
        await database
            .into(database.projects)
            .insert(
              db.ProjectsCompanion.insert(
                id: projectId.value,
                title: _validTitle(defaultTitle),
                createdAt: now,
                updatedAt: now,
                lastOpenedAt: now,
              ),
            );
        return await _load(projectId);
      }
      final projectId = ProjectId(latest.id);
      await _markOpened(projectId);
      return await _load(projectId);
    } catch (error, stackTrace) {
      throw _databaseFailure(error, stackTrace);
    }
  }

  /// 创建一个独立项目，数据库不假设只能有一个项目。
  Future<MixProject> createProject({
    required String title,
    Volume masterVolume = Volume.full,
  }) async {
    try {
      final now = DateTime.now().toUtc();
      final id = ProjectId('project-${now.microsecondsSinceEpoch}');
      await database
          .into(database.projects)
          .insert(
            db.ProjectsCompanion.insert(
              id: id.value,
              title: _validTitle(title),
              masterVolume: Value(masterVolume.value),
              createdAt: now,
              updatedAt: now,
              lastOpenedAt: now,
            ),
          );
      return MixProject(
        id: id,
        title: title.trim(),
        trackIds: const <ProjectTrackId>[],
        masterVolume: masterVolume,
        createdAt: now,
        updatedAt: now,
        lastOpenedAt: now,
      );
    } catch (error, stackTrace) {
      throw _databaseFailure(error, stackTrace);
    }
  }

  /// 打开指定项目并记录新的“最后打开时间”，供项目切换使用。
  Future<StoredProject> openProject(ProjectId projectId) async {
    try {
      await _markOpened(projectId);
      return _load(projectId);
    } catch (error, stackTrace) {
      throw _databaseFailure(error, stackTrace);
    }
  }

  /// 只更新当前项目标题，不创建项目浏览器语义。
  Future<void> renameProject(ProjectId projectId, String title) async {
    try {
      final updated =
          await (database.update(
            database.projects,
          )..where((row) => row.id.equals(projectId.value))).write(
            db.ProjectsCompanion(
              title: Value(_validTitle(title)),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
          );
      if (updated != 1) {
        throw StateError('Project does not exist: ${projectId.value}');
      }
    } catch (error, stackTrace) {
      throw _databaseFailure(error, stackTrace);
    }
  }

  /// 写入项目级主音量，并由会话层负责分发给每个播放器。
  Future<void> setMasterVolume(ProjectId projectId, Volume volume) async {
    try {
      final updated =
          await (database.update(
            database.projects,
          )..where((row) => row.id.equals(projectId.value))).write(
            db.ProjectsCompanion(
              masterVolume: Value(volume.value),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
          );
      if (updated != 1) {
        throw StateError('Project does not exist: ${projectId.value}');
      }
    } catch (error, stackTrace) {
      throw _databaseFailure(error, stackTrace);
    }
  }

  /// 导入服务在复制完成后插入一个独立媒体资产。
  Future<MediaAsset> insertMediaAsset(MediaAsset asset) async {
    try {
      await database
          .into(database.mediaAssets)
          .insert(
            db.MediaAssetsCompanion.insert(
              id: asset.id.value,
              managedLocator: asset.managedLocator,
              originalName: asset.originalName,
              extension: asset.extension,
              mimeType: Value(asset.mimeType),
              byteSize: asset.byteSize,
              originalModifiedAt: Value(asset.originalModifiedAt),
              importedAt: asset.importedAt,
              knownDurationMillis: Value(asset.knownDuration?.inMilliseconds),
              cleanupState: Value(asset.cleanupState.name),
            ),
          );
      return asset;
    } catch (error, stackTrace) {
      throw _databaseFailure(error, stackTrace);
    }
  }

  /// 将新资产和首个项目轨道放入同一个事务，避免出现不可播放的孤儿记录。
  Future<ProjectTrack> insertAssetAndTrack({
    required MediaAsset asset,
    required ProjectId projectId,
    String? title,
  }) async {
    try {
      return await database.transaction(() async {
        await database
            .into(database.mediaAssets)
            .insert(
              db.MediaAssetsCompanion.insert(
                id: asset.id.value,
                managedLocator: asset.managedLocator,
                originalName: asset.originalName,
                extension: asset.extension,
                mimeType: Value(asset.mimeType),
                byteSize: asset.byteSize,
                originalModifiedAt: Value(asset.originalModifiedAt),
                importedAt: asset.importedAt,
                knownDurationMillis: Value(asset.knownDuration?.inMilliseconds),
                cleanupState: Value(asset.cleanupState.name),
              ),
            );
        final project = await (database.select(
          database.projects,
        )..where((row) => row.id.equals(projectId.value))).getSingleOrNull();
        if (project == null) {
          throw StateError('Project foreign key is missing');
        }
        final existing =
            await (database.select(database.projectTracks)
                  ..where((row) => row.projectId.equals(projectId.value))
                  ..orderBy([(row) => OrderingTerm.desc(row.trackOrder)])
                  ..limit(1))
                .getSingleOrNull();
        final now = DateTime.now().toUtc();
        final trackId = ProjectTrackId('track-${now.microsecondsSinceEpoch}');
        final trackTitle = title?.trim().isNotEmpty == true
            ? title!.trim()
            : asset.originalName;
        await database
            .into(database.projectTracks)
            .insert(
              db.ProjectTracksCompanion.insert(
                id: trackId.value,
                projectId: projectId.value,
                mediaAssetId: asset.id.value,
                title: trackTitle,
                trackOrder: (existing?.trackOrder ?? -1) + 1,
                createdAt: now,
                updatedAt: now,
              ),
            );
        return ProjectTrack(
          id: trackId,
          projectId: projectId,
          mediaAssetId: asset.id,
          title: trackTitle,
          order: (existing?.trackOrder ?? -1) + 1,
          createdAt: now,
          updatedAt: now,
        );
      });
    } catch (error, stackTrace) {
      throw _databaseFailure(error, stackTrace);
    }
  }

  /// 为项目增加一个轨道关联；资产处于删除中时拒绝建立新引用。
  Future<ProjectTrack> addTrack({
    required ProjectId projectId,
    required MediaAssetId mediaAssetId,
    String? title,
  }) async {
    try {
      return await database.transaction(() async {
        final project = await (database.select(
          database.projects,
        )..where((row) => row.id.equals(projectId.value))).getSingleOrNull();
        final asset = await (database.select(
          database.mediaAssets,
        )..where((row) => row.id.equals(mediaAssetId.value))).getSingleOrNull();
        if (project == null || asset == null) {
          throw StateError('Project or media asset foreign key is missing');
        }
        if (asset.cleanupState == MediaCleanupState.deleting.name) {
          throw StateError('Media asset is being deleted');
        }
        final existing =
            await (database.select(database.projectTracks)
                  ..where((row) => row.projectId.equals(projectId.value))
                  ..orderBy([(row) => OrderingTerm.desc(row.trackOrder)])
                  ..limit(1))
                .getSingleOrNull();
        final order = (existing?.trackOrder ?? -1) + 1;
        final now = DateTime.now().toUtc();
        final trackId = ProjectTrackId('track-${now.microsecondsSinceEpoch}');
        await database
            .into(database.projectTracks)
            .insert(
              db.ProjectTracksCompanion.insert(
                id: trackId.value,
                projectId: projectId.value,
                mediaAssetId: mediaAssetId.value,
                title: title?.trim().isNotEmpty == true
                    ? title!.trim()
                    : asset.originalName,
                trackOrder: order,
                createdAt: now,
                updatedAt: now,
              ),
            );
        return ProjectTrack(
          id: trackId,
          projectId: projectId,
          mediaAssetId: mediaAssetId,
          title: title?.trim().isNotEmpty == true
              ? title!.trim()
              : asset.originalName,
          order: order,
          createdAt: now,
          updatedAt: now,
        );
      });
    } catch (error, stackTrace) {
      throw _databaseFailure(error, stackTrace);
    }
  }

  /// 删除轨道关联但保留媒体资产和托管文件。
  Future<void> removeTrack(ProjectTrackId trackId) async {
    try {
      await database.transaction(() async {
        final row = await (database.select(
          database.projectTracks,
        )..where((item) => item.id.equals(trackId.value))).getSingleOrNull();
        if (row == null) {
          throw StateError('Track does not exist: ${trackId.value}');
        }
        await (database.delete(
          database.projectTracks,
        )..where((item) => item.id.equals(trackId.value))).go();
      });
    } catch (error, stackTrace) {
      throw _databaseFailure(error, stackTrace);
    }
  }

  /// 在一个事务内重写全部顺序，失败时数据库保持原有顺序。
  Future<void> reorderTracks(
    ProjectId projectId,
    List<ProjectTrackId> orderedTrackIds,
  ) async {
    try {
      // 先验证请求集合与数据库集合完全一致，再一次性重写连续顺序。
      await database.transaction(() async {
        final rows = await (database.select(
          database.projectTracks,
        )..where((row) => row.projectId.equals(projectId.value))).get();
        final existingIds = rows.map((row) => row.id).toSet();
        final requestedIds = orderedTrackIds.map((id) => id.value).toSet();
        if (existingIds.length != requestedIds.length ||
            !existingIds.containsAll(requestedIds)) {
          throw StateError(
            'Reorder list must contain every project track exactly once',
          );
        }
        // 先移到不冲突的临时区间，避免唯一顺序约束在交换时短暂冲突。
        for (var index = 0; index < orderedTrackIds.length; index++) {
          await (database.update(
            database.projectTracks,
          )..where((row) => row.id.equals(orderedTrackIds[index].value))).write(
            db.ProjectTracksCompanion(
              trackOrder: Value(index + orderedTrackIds.length),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
          );
        }
        for (var index = 0; index < orderedTrackIds.length; index++) {
          await (database.update(
            database.projectTracks,
          )..where((row) => row.id.equals(orderedTrackIds[index].value))).write(
            db.ProjectTracksCompanion(
              trackOrder: Value(index),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
          );
        }
      });
    } catch (error, stackTrace) {
      throw _databaseFailure(error, stackTrace);
    }
  }

  /// 查询所有项目中的零引用资产，供显式清理界面展示候选。
  Future<List<MediaAsset>> findUnusedAssets() async {
    try {
      final assets = await database.select(database.mediaAssets).get();
      final referenced = await database.select(database.projectTracks).get();
      final references = referenced.map((row) => row.mediaAssetId).toSet();
      return assets
          .where((asset) => !references.contains(asset.id))
          .map(_mapAsset)
          .toList(growable: false);
    } catch (error, stackTrace) {
      throw _databaseFailure(error, stackTrace);
    }
  }

  /// 只按文件名、扩展名和字节数筛选重复导入提示，不读取或哈希媒体内容。
  Future<List<MediaAsset>> findPotentialDuplicateAssets({
    required String originalName,
    required String extension,
    required int byteSize,
  }) async {
    try {
      final normalizedName = _normalizeDuplicateName(originalName);
      final normalizedExtension = extension.toLowerCase();
      final rows =
          await (database.select(database.mediaAssets)..where(
                (row) =>
                    row.byteSize.equals(byteSize) &
                    row.extension.equals(normalizedExtension),
              ))
              .get();
      return rows
          .where(
            (row) =>
                _normalizeDuplicateName(row.originalName) == normalizedName,
          )
          .map(_mapAsset)
          .toList(growable: false);
    } catch (error, stackTrace) {
      throw _databaseFailure(error, stackTrace);
    }
  }

  /// 在清理事务中重新检查全局引用并标记为删除中，阻止新轨道抢占资产。
  Future<MediaAsset?> markAssetDeletingIfUnused(MediaAssetId assetId) async {
    try {
      return await database.transaction(() async {
        final asset = await (database.select(
          database.mediaAssets,
        )..where((row) => row.id.equals(assetId.value))).getSingleOrNull();
        if (asset == null ||
            asset.cleanupState == MediaCleanupState.deleting.name) {
          return null;
        }
        final references = await (database.select(
          database.projectTracks,
        )..where((row) => row.mediaAssetId.equals(assetId.value))).get();
        if (references.isNotEmpty) {
          return null;
        }
        await (database.update(
          database.mediaAssets,
        )..where((row) => row.id.equals(assetId.value))).write(
          db.MediaAssetsCompanion(
            cleanupState: Value(MediaCleanupState.deleting.name),
          ),
        );
        final marked = await (database.select(
          database.mediaAssets,
        )..where((row) => row.id.equals(assetId.value))).getSingle();
        return _mapAsset(marked);
      });
    } catch (error, stackTrace) {
      throw _databaseFailure(error, stackTrace);
    }
  }

  /// 文件删除后再次检查引用并删除资产行；若出现引用则恢复可用状态。
  Future<bool> deleteAssetIfUnreferenced(MediaAssetId assetId) async {
    try {
      return await database.transaction(() async {
        final asset = await (database.select(
          database.mediaAssets,
        )..where((row) => row.id.equals(assetId.value))).getSingleOrNull();
        if (asset == null ||
            asset.cleanupState != MediaCleanupState.deleting.name) {
          return false;
        }
        final references = await (database.select(
          database.projectTracks,
        )..where((row) => row.mediaAssetId.equals(assetId.value))).get();
        if (references.isNotEmpty) {
          await (database.update(
            database.mediaAssets,
          )..where((row) => row.id.equals(assetId.value))).write(
            db.MediaAssetsCompanion(
              cleanupState: Value(MediaCleanupState.available.name),
            ),
          );
          return false;
        }
        return await (database.delete(
              database.mediaAssets,
            )..where((row) => row.id.equals(assetId.value))).go() ==
            1;
      });
    } catch (error, stackTrace) {
      throw _databaseFailure(error, stackTrace);
    }
  }

  /// 文件删除或事务失败时保留资产记录，供用户再次确认清理并显示失败状态。
  Future<void> markAssetCleanupFailed(MediaAssetId assetId) async {
    try {
      await (database.update(
        database.mediaAssets,
      )..where((row) => row.id.equals(assetId.value))).write(
        db.MediaAssetsCompanion(
          cleanupState: Value(MediaCleanupState.failed.name),
        ),
      );
    } catch (error, stackTrace) {
      throw _databaseFailure(error, stackTrace);
    }
  }

  /// 在一个事务内提交多个轨道的最新位置和控制字段，不按位置事件单独写库。
  Future<void> persistCheckpoint(
    ProjectId projectId,
    Map<ProjectTrackId, TrackCheckpoint> checkpoints,
  ) async {
    try {
      await database.transaction(() async {
        for (final entry in checkpoints.entries) {
          final updated =
              await (database.update(database.projectTracks)..where(
                    (row) =>
                        row.id.equals(entry.key.value) &
                        row.projectId.equals(projectId.value),
                  ))
                  .write(
                    db.ProjectTracksCompanion(
                      savedPositionMillis: Value(
                        entry.value.position.inMilliseconds,
                      ),
                      trackVolume: Value(entry.value.volume.value),
                      muted: Value(entry.value.muted),
                      completed: Value(entry.value.completed),
                      updatedAt: Value(DateTime.now().toUtc()),
                    ),
                  );
          if (updated != 1) {
            throw StateError('Checkpoint track is missing from project');
          }
        }
      });
    } catch (error, stackTrace) {
      throw _databaseFailure(error, stackTrace);
    }
  }

  Future<StoredProject> _load(ProjectId projectId) async {
    final project = await (database.select(
      database.projects,
    )..where((row) => row.id.equals(projectId.value))).getSingleOrNull();
    if (project == null) {
      throw StateError('Project does not exist: ${projectId.value}');
    }
    final trackRows =
        await (database.select(database.projectTracks)
              ..where((row) => row.projectId.equals(projectId.value))
              ..orderBy([(row) => OrderingTerm.asc(row.trackOrder)]))
            .get();
    final assetRows = await database.select(database.mediaAssets).get();
    final assetMap = <MediaAssetId, MediaAsset>{
      for (final row in assetRows) MediaAssetId(row.id): _mapAsset(row),
    };
    final tracks = <ProjectTrack>[];
    for (final row in trackRows) {
      final assetId = MediaAssetId(row.mediaAssetId);
      if (!assetMap.containsKey(assetId)) {
        throw StateError('Track references missing asset: ${row.mediaAssetId}');
      }
      tracks.add(_mapTrack(row));
    }
    return StoredProject(
      project: _mapProject(project, tracks),
      tracks: List<ProjectTrack>.unmodifiable(tracks),
      assets: Map<MediaAssetId, MediaAsset>.unmodifiable(assetMap),
    );
  }

  Future<void> _markOpened(ProjectId projectId) async {
    final now = DateTime.now().toUtc();
    final updated =
        await (database.update(
          database.projects,
        )..where((row) => row.id.equals(projectId.value))).write(
          db.ProjectsCompanion(lastOpenedAt: Value(now), updatedAt: Value(now)),
        );
    if (updated != 1) {
      throw StateError('Project does not exist: ${projectId.value}');
    }
  }

  MixProject _mapProject(db.Project row, List<ProjectTrack> tracks) {
    return MixProject(
      id: ProjectId(row.id),
      title: row.title,
      trackIds: tracks.map((track) => track.id),
      masterVolume: Volume(row.masterVolume),
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      lastOpenedAt: row.lastOpenedAt,
    );
  }

  MediaAsset _mapAsset(db.MediaAsset row) {
    final durationMillis = row.knownDurationMillis;
    if (row.byteSize < 0 || (durationMillis != null && durationMillis < 0)) {
      throw StateError('Media asset contains a negative numeric value');
    }
    final cleanupState = MediaCleanupState.values.firstWhere(
      (state) => state.name == row.cleanupState,
      orElse: () =>
          throw StateError('Unknown cleanup state: ${row.cleanupState}'),
    );
    return MediaAsset(
      id: MediaAssetId(row.id),
      managedLocator: row.managedLocator,
      originalName: row.originalName,
      extension: row.extension,
      byteSize: row.byteSize,
      mimeType: row.mimeType,
      originalModifiedAt: row.originalModifiedAt,
      importedAt: row.importedAt,
      knownDuration: durationMillis == null
          ? null
          : Duration(milliseconds: durationMillis),
      cleanupState: cleanupState,
    );
  }

  ProjectTrack _mapTrack(db.ProjectTrack row) {
    if (row.trackOrder < 0 || row.savedPositionMillis < 0) {
      throw StateError('Project track contains a negative numeric value');
    }
    return ProjectTrack(
      id: ProjectTrackId(row.id),
      projectId: ProjectId(row.projectId),
      mediaAssetId: MediaAssetId(row.mediaAssetId),
      title: row.title,
      order: row.trackOrder,
      volume: Volume(row.trackVolume),
      muted: row.muted,
      savedPosition: Duration(milliseconds: row.savedPositionMillis),
      completed: row.completed,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
    );
  }

  String _validTitle(String title) {
    final normalized = title.trim();
    if (normalized.isEmpty) {
      throw ArgumentError.value(
        title,
        'title',
        'Project title must not be empty',
      );
    }
    return normalized;
  }

  String _normalizeDuplicateName(String name) => name.trim().toLowerCase();

  DatabaseFailure _databaseFailure(Object error, StackTrace stackTrace) {
    if (error is DatabaseFailure) {
      return error;
    }
    return DatabaseFailure(
      cause: error,
      stackTrace: stackTrace,
      diagnosticMetadata: <String, String>{'operation': 'project_store'},
    );
  }
}
