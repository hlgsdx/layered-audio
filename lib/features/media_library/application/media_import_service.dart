import 'package:path/path.dart' as p;
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/media_library/infrastructure/managed_media_store.dart';
import 'package:layered_audio/features/media_library/infrastructure/media_failure_mapper.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/project_store.dart';

import 'local_file_picker.dart';

/// 将选择、复制和数据库事务串成一个可测试的本地导入应用服务。
final class MediaImportService {
  MediaImportService({
    required this.picker,
    required this.mediaStore,
    required this.projectStore,
    MediaAssetIdGenerator? idGenerator,
    DuplicateImportPolicy? duplicatePolicy,
  }) : idGenerator = idGenerator ?? MediaAssetIdGenerator(),
       duplicatePolicy = duplicatePolicy ?? const AllowDuplicateImportPolicy();

  /// 提供来源候选的文件选择器边界。
  final LocalFilePicker picker;

  /// 负责流式复制和临时文件补偿的托管存储。
  final ManagedMediaStore mediaStore;

  /// 在复制完成后以事务方式写入资产和项目轨道。
  final ProjectStore projectStore;

  /// 为每个导入候选分配独立资产身份。
  final MediaAssetIdGenerator idGenerator;

  /// 对轻量元数据重复项作出是否继续导入的决策。
  final DuplicateImportPolicy duplicatePolicy;

  /// 逐项处理多选结果；单项失败或取消不会撤销此前已完成的项。
  Future<ImportBatchResult> importIntoProject({
    required ProjectId projectId,
    ImportCancellationToken? cancellationToken,
    ImportProgressCallback? onProgress,
  }) async {
    late final ImportSelection selection;
    try {
      selection = await picker.pickAudioFiles();
    } catch (error, stackTrace) {
      return ImportBatchResult(
        items: const <ImportItemResult>[],
        selectionFailure: _mapFailure(error, stackTrace),
      );
    }
    if (selection.cancelled) {
      return ImportBatchResult(
        items: const <ImportItemResult>[],
        cancelled: true,
      );
    }

    final token = cancellationToken ?? ImportCancellationToken();
    final results = <ImportItemResult>[];
    for (final candidate in selection.candidates) {
      if (token.isCancelled) {
        results.add(
          ImportItemResult(fileName: candidate.name, cancelled: true),
        );
        break;
      }
      final result = await _importCandidate(
        candidate: candidate,
        projectId: projectId,
        cancellationToken: token,
        onProgress: onProgress,
      );
      results.add(result);
      if (result.cancelled) {
        break;
      }
    }
    return ImportBatchResult(items: results, cancelled: token.isCancelled);
  }

  Future<ImportItemResult> _importCandidate({
    required ImportCandidate candidate,
    required ProjectId projectId,
    required ImportCancellationToken cancellationToken,
    required ImportProgressCallback? onProgress,
  }) async {
    // 预检只读取文件名、扩展名和轻量元数据，不把完整文件读入 Dart 内存。
    final extension = p
        .extension(candidate.name)
        .replaceFirst('.', '')
        .toLowerCase();
    final formatHint = audioFormatHintForExtension(extension);
    if (candidate.name.trim().isEmpty) {
      return ImportItemResult(
        fileName: candidate.name,
        failure: FileImportFailed(
          diagnosticMetadata: const <String, String>{
            'operation': 'preflight',
            'reason': 'missing_file_name',
          },
        ),
      );
    }
    if (formatHint == null) {
      return ImportItemResult(
        fileName: candidate.name,
        failure: UnsupportedAudioFormat(
          diagnosticMetadata: <String, String>{
            'fileName': candidate.name,
            'extension': extension,
          },
        ),
      );
    }

    late final int totalBytes;
    try {
      totalBytes = await candidate.length();
    } catch (error, stackTrace) {
      return ImportItemResult(
        fileName: candidate.name,
        failure: MediaFailureMapper.mapImportFailure(
          error,
          stackTrace,
          operation: 'read_candidate_length',
          extension: extension,
        ),
      );
    }
    if (totalBytes <= 0) {
      return ImportItemResult(
        fileName: candidate.name,
        failure: MediaFailureMapper.emptyFile(
          operation: 'preflight',
          fileName: candidate.name,
          actualBytes: totalBytes,
        ),
      );
    }

    DateTime? originalModifiedAt;
    try {
      originalModifiedAt = await candidate.lastModified();
    } catch (_) {
      // 修改时间只是可选元数据；读取失败不应阻止仍可流式读取的媒体导入。
      originalModifiedAt = null;
    }

    late final List<DuplicateImportMatch> duplicateMatches;
    try {
      // 重复提示在复制前完成；它只读取元数据，不读取完整音频内容。
      duplicateMatches = await _findDuplicateMatches(
        candidate: candidate,
        extension: extension,
        totalBytes: totalBytes,
        originalModifiedAt: originalModifiedAt,
      );
      for (final match in duplicateMatches) {
        final allow = await duplicatePolicy.shouldAllow(match);
        if (!allow) {
          cancellationToken.cancel();
          return ImportItemResult(
            fileName: candidate.name,
            duplicateMatches: duplicateMatches,
            cancelled: true,
          );
        }
      }
    } catch (error, stackTrace) {
      return ImportItemResult(
        fileName: candidate.name,
        failure: _mapFailure(error, stackTrace),
      );
    }

    final assetId = idGenerator.next();
    ManagedMediaFile? managedFile;
    try {
      // 先把源文件复制到应用托管目录，只有复制完整且尺寸一致后才进入数据库事务。
      managedFile = await mediaStore.copyCandidate(
        candidate: candidate,
        assetId: assetId,
        totalBytes: totalBytes,
        cancellationToken: cancellationToken,
        onProgress: onProgress,
      );
    } on ImportCancelled {
      return ImportItemResult(fileName: candidate.name, cancelled: true);
    } catch (error, stackTrace) {
      return ImportItemResult(
        fileName: candidate.name,
        duplicateMatches: duplicateMatches,
        failure: MediaFailureMapper.mapImportFailure(
          error,
          stackTrace,
          operation: 'copy_managed_file',
          extension: extension,
        ),
      );
    }

    if (managedFile.byteSize <= 0) {
      // 空文件已落盘但仍不能成为资产，先清理最终文件再返回失败。
      await _removeUncommittedFile(managedFile.locator);
      return ImportItemResult(
        fileName: candidate.name,
        duplicateMatches: duplicateMatches,
        failure: MediaFailureMapper.emptyFile(
          operation: 'copy_managed_file',
          fileName: candidate.name,
          actualBytes: managedFile.byteSize,
          declaredBytes: totalBytes,
        ),
      );
    }
    if (managedFile.byteSize != totalBytes) {
      // 来源在预检后发生变化时丢弃副本，防止把截断或扩展后的文件登记为原资产。
      await _removeUncommittedFile(managedFile.locator);
      return ImportItemResult(
        fileName: candidate.name,
        duplicateMatches: duplicateMatches,
        failure: MediaFailureMapper.sourceSizeChanged(
          operation: 'copy_managed_file',
          fileName: candidate.name,
          declaredBytes: totalBytes,
          actualBytes: managedFile.byteSize,
        ),
      );
    }

    final asset = MediaAsset(
      id: assetId,
      managedLocator: managedFile.locator,
      originalName: candidate.name,
      extension: managedFile.extension,
      byteSize: managedFile.byteSize,
      mimeType: candidate.mimeType?.trim().isNotEmpty == true
          ? candidate.mimeType
          : formatHint.mimeType,
      originalModifiedAt: originalModifiedAt,
      importedAt: DateTime.now().toUtc(),
    );

    try {
      // 资产和首个轨道在同一事务中提交；数据库失败时补偿删除已落盘文件。
      final track = await projectStore.insertAssetAndTrack(
        asset: asset,
        projectId: projectId,
      );
      return ImportItemResult(
        asset: asset,
        fileName: candidate.name,
        track: track,
        duplicateMatches: duplicateMatches,
      );
    } catch (error, stackTrace) {
      // 数据库失败后先删除最终文件；删除失败会留下 orphan 标记供启动清理。
      try {
        await mediaStore.deleteManaged(managedFile.locator);
      } catch (_) {
        await mediaStore.recordOrphan(managedFile.locator);
      }
      return ImportItemResult(
        fileName: candidate.name,
        duplicateMatches: duplicateMatches,
        failure: _mapFailure(error, stackTrace),
      );
    }
  }

  Future<List<DuplicateImportMatch>> _findDuplicateMatches({
    required ImportCandidate candidate,
    required String extension,
    required int totalBytes,
    required DateTime? originalModifiedAt,
  }) async {
    final existingAssets = await projectStore.findPotentialDuplicateAssets(
      originalName: candidate.name,
      extension: extension,
      byteSize: totalBytes,
    );
    return existingAssets
        .map(
          (asset) => DuplicateImportMatch(
            existingAsset: asset,
            incomingName: candidate.name,
            incomingExtension: extension,
            incomingByteSize: totalBytes,
            matchedFields: <DuplicateMatchField>{
              DuplicateMatchField.originalName,
              DuplicateMatchField.extension,
              DuplicateMatchField.byteSize,
              if (originalModifiedAt != null &&
                  asset.originalModifiedAt == originalModifiedAt)
                DuplicateMatchField.originalModifiedAt,
            },
          ),
        )
        .toList(growable: false);
  }

  Future<void> _removeUncommittedFile(String locator) async {
    try {
      await mediaStore.deleteManaged(locator);
    } catch (_) {
      await mediaStore.recordOrphan(locator);
    }
  }

  ApplicationFailure _mapFailure(Object error, StackTrace stackTrace) {
    return MediaFailureMapper.mapImportFailure(
      error,
      stackTrace,
      operation: 'commit_asset_and_track',
    );
  }
}
