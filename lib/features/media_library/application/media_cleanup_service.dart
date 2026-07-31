import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/media_library/infrastructure/managed_media_store.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/project_store.dart';
import 'media_cleanup_models.dart';

/// 通过确认、重新计数、标记和删除的顺序执行手动孤儿媒体清理。
final class MediaCleanupService {
  const MediaCleanupService({
    required this.projectStore,
    required this.mediaStore,
  });

  /// 读取项目引用关系的数据库服务。
  final ProjectStore projectStore;

  /// 执行托管文件删除和孤儿标记的存储服务。
  final ManagedMediaStore mediaStore;

  /// 从所有项目的轨道引用中计算候选，不只看当前项目。
  Future<UnusedMediaSummary> findCandidates() async {
    final assets = await projectStore.findUnusedAssets();
    return UnusedMediaSummary(
      assets: List<MediaAsset>.unmodifiable(assets),
      totalBytes: assets.fold<int>(0, (sum, asset) => sum + asset.byteSize),
    );
  }

  /// 未确认时只返回未执行结果；确认后每个资产独立处理并隔离失败。
  Future<MediaCleanupBatchResult> cleanConfirmed({
    required Iterable<MediaAssetId> assetIds,
    required bool confirmed,
  }) async {
    final ids = assetIds.toList(growable: false);
    if (!confirmed) {
      return MediaCleanupBatchResult(items: const [], confirmed: false);
    }

    final results = <MediaCleanupItemResult>[];
    for (final assetId in ids) {
      // 先在数据库中重新确认“未引用”，防止展示候选后用户又新增轨道。
      final marked = await projectStore.markAssetDeletingIfUnused(assetId);
      if (marked == null) {
        results.add(
          MediaCleanupItemResult(
            assetId: assetId,
            cleaned: false,
            skipped: true,
          ),
        );
        continue;
      }
      try {
        // 文件删除成功后再删除资产行；任一步失败都会把资产保留为失败状态。
        await mediaStore.deleteManaged(marked.managedLocator);
        final deleted = await projectStore.deleteAssetIfUnreferenced(assetId);
        if (!deleted) {
          await projectStore.markAssetCleanupFailed(assetId);
          results.add(
            MediaCleanupItemResult(
              assetId: assetId,
              cleaned: false,
              failure: FileImportFailed(
                diagnosticMetadata: const <String, String>{
                  'operation': 'finalize_media_cleanup',
                },
              ),
            ),
          );
          continue;
        }
        results.add(MediaCleanupItemResult(assetId: assetId, cleaned: true));
      } catch (error, stackTrace) {
        final failure = _mapFailure(error, stackTrace);
        await projectStore.markAssetCleanupFailed(assetId);
        results.add(
          MediaCleanupItemResult(
            assetId: assetId,
            cleaned: false,
            failure: failure,
          ),
        );
      }
    }
    return MediaCleanupBatchResult(items: results, confirmed: true);
  }

  ApplicationFailure _mapFailure(Object error, StackTrace stackTrace) {
    if (error is ApplicationFailure) {
      return error;
    }
    return FileImportFailed(cause: error, stackTrace: stackTrace);
  }
}
