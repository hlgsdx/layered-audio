import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';

/// 媒体资产的清理生命周期；删除轨道不会自动把资产改为“删除中”。
enum MediaCleanupState { available, deleting, failed }

/// 持久化媒体来源的 sealed 类型族，为未来的非本地来源保留扩展点。
sealed class TrackSource {
  const TrackSource();
}

/// 当前唯一可构造的持久化来源，保存应用托管位置而不是临时选择器权限。
final class LocalFileSource extends TrackSource {
  const LocalFileSource({required this.assetId, required this.managedLocator});

  /// 对应的媒体资产身份，用于将运行时来源映射回持久化记录。
  final MediaAssetId assetId;

  /// 应用托管文件的稳定定位信息，不是用户临时选择的原始路径。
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

  /// 跨项目复用的媒体资产身份。
  final MediaAssetId id;

  /// 应用托管媒体文件的定位信息。
  final String managedLocator;

  /// 导入时保留的原始文件名，用于展示和重复提示。
  final String originalName;

  /// 托管文件使用的安全扩展名。
  final String extension;

  /// 导入时复制到托管目录的实际字节数。
  final int byteSize;

  /// 来源提供的 MIME 类型提示，可能为空。
  final String? mimeType;

  /// 来源文件的修改时间，仅用于元数据和重复提示。
  final DateTime? originalModifiedAt;

  /// 资产进入应用数据库的 UTC 时间。
  final DateTime importedAt;

  /// 后端已知的时长缓存；未知时保持为空。
  final Duration? knownDuration;

  /// 孤儿清理流程使用的数据库状态。
  final MediaCleanupState cleanupState;
}

/// 项目内的轨道关联，拥有独立控制和检查点字段，但不拥有播放器实例。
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

  /// 项目内轨道的稳定身份。
  final ProjectTrackId id;

  /// 轨道所属项目身份。
  final ProjectId projectId;

  /// 被该轨道引用的媒体资产身份。
  final MediaAssetId mediaAssetId;

  /// 轨道展示标题，默认来自媒体原始文件名。
  final String title;

  /// 项目内从零开始的排序值。
  final int order;

  /// 用户保存的轨道音量，不受静音开关覆盖。
  final Volume volume;

  /// 轨道静音标记；实际输出由音量合成逻辑决定。
  final bool muted;

  /// 最近一次可恢复的播放位置。
  final Duration savedPosition;

  /// 是否已经自然播放到文件末尾。
  final bool completed;

  /// 轨道首次创建时间。
  final DateTime createdAt;

  /// 轨道最后一次持久化修改时间。
  final DateTime updatedAt;
}

/// 项目只持有有序轨道身份和项目级控制，不序列化运行时对象或界面状态。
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

  /// 项目的稳定身份。
  final ProjectId id;

  /// 用户可见的项目标题。
  final String title;

  /// 按展示顺序保存的项目轨道身份列表。
  final List<ProjectTrackId> trackIds;

  /// 项目级主音量，应用层会将它分发到每条播放器。
  final Volume masterVolume;

  /// 项目创建时间。
  final DateTime createdAt;

  /// 项目元数据最近修改时间。
  final DateTime updatedAt;

  /// 用于最近项目选择的最后打开时间。
  final DateTime lastOpenedAt;

  /// 领域模型对应的持久化结构版本。
  final int schemaVersion;
}
