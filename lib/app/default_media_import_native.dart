import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:layered_audio/app/media_importer.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/application/local_file_picker.dart';
import 'package:layered_audio/features/media_library/application/media_cleanup_service.dart';
import 'package:layered_audio/features/media_library/application/media_cleanup_models.dart';
import 'package:layered_audio/features/media_library/application/media_import_service.dart';
import 'package:layered_audio/features/media_library/infrastructure/file_selector_picker.dart';
import 'package:layered_audio/features/media_library/infrastructure/managed_media_store.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/project_store.dart';

/// 原生平台在应用支持目录下创建托管媒体导入服务，并先清理未完成事务。
Future<AppMediaImporter?> createDefaultMediaImporter(ProjectStore store) async {
  final supportDirectory = await getApplicationSupportDirectory();
  final mediaStore = ManagedMediaStore(
    root: Directory(p.join(supportDirectory.path, 'media')),
  );
  await mediaStore.cleanupIncompleteImports();
  final cleanup = MediaCleanupService(
    projectStore: store,
    mediaStore: mediaStore,
  );
  return _NativeMediaImporter(
    MediaImportService(
      picker: FileSelectorLocalFilePicker(),
      mediaStore: mediaStore,
      projectStore: store,
    ),
    cleanup,
  );
}

/// 原生导入器的组合外观，把文件导入和未使用媒体清理转发到两个应用服务。
final class _NativeMediaImporter implements AppMediaImporter {
  const _NativeMediaImporter(this.service, this.cleanup);

  final MediaImportService service;
  final MediaCleanupService cleanup;

  @override
  Future<ImportBatchResult> importIntoProject({
    required ProjectId projectId,
    ImportCancellationToken? cancellationToken,
    ImportProgressCallback? onProgress,
  }) {
    return service.importIntoProject(
      projectId: projectId,
      cancellationToken: cancellationToken,
      onProgress: onProgress,
    );
  }

  @override
  Future<UnusedMediaSummary> findUnusedMedia() => cleanup.findCandidates();

  @override
  Future<MediaCleanupBatchResult> cleanUnusedMedia({
    required Iterable<MediaAssetId> assetIds,
    required bool confirmed,
  }) {
    return cleanup.cleanConfirmed(assetIds: assetIds, confirmed: confirmed);
  }
}
