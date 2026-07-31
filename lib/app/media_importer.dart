import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/application/local_file_picker.dart';
import 'package:layered_audio/features/media_library/application/media_cleanup_models.dart';

/// 根运行时使用的导入边界，不把 dart:io 或选择器插件类型带入 Web 组合层。
abstract interface class AppMediaImporter {
  /// 选择并导入一批文件；每个文件的结果独立返回，不因单项失败回滚整批。
  Future<ImportBatchResult> importIntoProject({
    required ProjectId projectId,
    ImportCancellationToken? cancellationToken,
    ImportProgressCallback? onProgress,
  });

  /// 查询所有项目均未引用的托管媒体，交由确认界面展示。
  Future<UnusedMediaSummary> findUnusedMedia();

  /// 只执行用户已确认的清理，并保留每个资产的独立结果。
  Future<MediaCleanupBatchResult> cleanUnusedMedia({
    required Iterable<MediaAssetId> assetIds,
    required bool confirmed,
  });
}
