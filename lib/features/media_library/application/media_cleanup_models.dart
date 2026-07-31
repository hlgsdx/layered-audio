import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';

/// 清理候选汇总，供确认界面展示数量和总字节数。
final class UnusedMediaSummary {
  const UnusedMediaSummary({required this.assets, required this.totalBytes});

  /// 未被任何项目轨道引用的资产列表。
  final List<MediaAsset> assets;

  /// 候选资产的总字节数，用于确认界面展示释放空间。
  final int totalBytes;
}

/// 单个资产的清理结果；跳过、成功和失败都保留可追踪状态。
final class MediaCleanupItemResult {
  const MediaCleanupItemResult({
    required this.assetId,
    required this.cleaned,
    this.skipped = false,
    this.failure,
  });

  /// 本次尝试处理的资产身份。
  final MediaAssetId assetId;

  /// 文件和数据库引用是否都已清理完成。
  final bool cleaned;

  /// 资产在重新检查时已被引用、删除中或不存在，因此被安全跳过。
  final bool skipped;

  /// 清理失败的结构化原因；成功或跳过时为空。
  final ApplicationFailure? failure;
}

/// 一次用户确认清理的结果，不提供定时器或自动触发入口。
final class MediaCleanupBatchResult {
  MediaCleanupBatchResult({
    required Iterable<MediaCleanupItemResult> items,
    required this.confirmed,
  }) : items = List<MediaCleanupItemResult>.unmodifiable(items);

  /// 每个请求资产的独立处理结果。
  final List<MediaCleanupItemResult> items;

  /// 是否由用户明确确认了删除操作。
  final bool confirmed;

  /// 已完成文件删除和数据库收尾的资产数量。
  int get cleanedCount => items.where((item) => item.cleaned).length;
}
