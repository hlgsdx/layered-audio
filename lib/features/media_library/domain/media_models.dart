import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';

/// 媒体资产的清理生命周期；删除轨道不会自动改变资产为 deleting。
enum MediaCleanupState { available, deleting, failed }

/// 持久化媒体来源的 sealed 家族，为未来非本地来源保留扩展点。
sealed class TrackSource {
  const TrackSource();
}

/// 本变更唯一可构造的持久化来源，保存托管位置而不是临时 picker 权限。
final class LocalFileSource extends TrackSource {
  const LocalFileSource({required this.assetId, required this.managedLocator});

  final MediaAssetId assetId;
  final String managedLocator;
}

/// 跨项目共享的媒体资产，不包含项目轨道的音量、顺序和运行时状态。
final class MediaAsset {
  MediaAsset({
    required this.id,
    required this.managedLocator,
    required this.originalName,
    required this.extension,
    required this.byteSize,
    required this.importedAt,
    this.mimeType,
    this.originalModifiedAt,
    this.knownDuration,
    this.cleanupState = MediaCleanupState.available,
  }) : assert(byteSize >= 0),
       assert(!extension.contains('/')),
       assert(!extension.contains('\\')) {
    validateDuration(knownDuration ?? Duration.zero);
  }

  final MediaAssetId id;
  final String managedLocator;
  final String originalName;
  final String extension;
  final int byteSize;
  final String? mimeType;
  final DateTime? originalModifiedAt;
  final DateTime importedAt;
  final Duration? knownDuration;
  final MediaCleanupState cleanupState;
}

/// 项目内的轨道关联，拥有独立控制和 checkpoint 字段，但不拥有播放器。
final class ProjectTrack {
  ProjectTrack({
    required this.id,
    required this.projectId,
    required this.mediaAssetId,
    required this.title,
    required this.order,
    required this.createdAt,
    required this.updatedAt,
    this.volume = Volume.unity,
    this.muted = false,
    Duration savedPosition = Duration.zero,
    this.completed = false,
  }) : savedPosition = validatePlaybackPosition(savedPosition) {
    if (order < 0) {
      throw ArgumentError.value(
        order,
        'order',
        'Track order must not be negative',
      );
    }
  }

  final ProjectTrackId id;
  final ProjectId projectId;
  final MediaAssetId mediaAssetId;
  final String title;
  final int order;
  final Volume volume;
  final bool muted;
  final Duration savedPosition;
  final bool completed;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// 项目只持有有序轨道身份和项目级控制，不序列化运行时对象或 UI 状态。
final class MixProject {
  MixProject({
    required this.id,
    required this.title,
    required Iterable<ProjectTrackId> trackIds,
    required this.createdAt,
    required this.updatedAt,
    required this.lastOpenedAt,
    this.masterVolume = Volume.unity,
    this.schemaVersion = 1,
  }) : trackIds = List<ProjectTrackId>.unmodifiable(trackIds) {
    if (title.trim().isEmpty) {
      throw ArgumentError.value(
        title,
        'title',
        'Project title must not be empty',
      );
    }
    if (schemaVersion < 1) {
      throw ArgumentError.value(
        schemaVersion,
        'schemaVersion',
        'Schema version must be positive',
      );
    }
  }

  final ProjectId id;
  final String title;
  final List<ProjectTrackId> trackIds;
  final Volume masterVolume;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime lastOpenedAt;
  final int schemaVersion;
}
