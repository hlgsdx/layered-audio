import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';

/// 清理候选汇总，供确认界面展示数量和总字节数。
final class UnusedMediaSummary {
  const UnusedMediaSummary({required this.assets, required this.totalBytes});

  final List<MediaAsset> assets;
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

  final MediaAssetId assetId;
  final bool cleaned;
  final bool skipped;
  final ApplicationFailure? failure;
}

/// 一次用户确认清理的结果，不提供定时器或自动触发入口。
final class MediaCleanupBatchResult {
  MediaCleanupBatchResult({
    required Iterable<MediaCleanupItemResult> items,
    required this.confirmed,
  }) : items = List<MediaCleanupItemResult>.unmodifiable(items);

  final List<MediaCleanupItemResult> items;
  final bool confirmed;

  int get cleanedCount => items.where((item) => item.cleaned).length;
}
