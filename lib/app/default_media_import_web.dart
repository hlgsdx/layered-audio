import 'package:path/path.dart' as p;
import 'package:layered_audio/app/media_importer.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/application/local_file_picker.dart';
import 'package:layered_audio/features/media_library/application/media_cleanup_models.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/media_library/infrastructure/file_selector_picker.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/project_store.dart';

/// Web 只把浏览器对象 URL 保留在当前会话，不复制到应用托管目录。
const bool webManagedMediaImportSupported = false;

Future<AppMediaImporter?> createDefaultMediaImporter(ProjectStore _) async {
  // Web 的数据库和媒体来源都只在当前浏览器会话有效，故不注入原生导入服务。
  return WebSessionMediaImporter();
}

/// 通过浏览器 File/Blob 提供实验性的当前会话导入，不写入 Drift。
final class WebSessionMediaImporter implements AppMediaImporter {
  WebSessionMediaImporter({
    LocalFilePicker? picker,
    String? Function(ImportCandidate candidate)? sourceLocator,
  }) : _picker = picker ?? const FileSelectorLocalFilePicker(),
       _sourceLocator = sourceLocator ?? _defaultSourceLocator;

  /// 浏览器文件选择边界，负责提供当前会话可读的 File/Blob。
  final LocalFilePicker _picker;

  /// 将候选文件映射为播放器可使用的会话定位信息。
  final String? Function(ImportCandidate candidate) _sourceLocator;

  /// 为当前会话创建独立资产身份，避免重复选择覆盖已有对象。
  final MediaAssetIdGenerator _assetIds = MediaAssetIdGenerator();

  @override
  Future<ImportBatchResult> importIntoProject({
    required ProjectId projectId,
    ImportCancellationToken? cancellationToken,
    ImportProgressCallback? onProgress,
  }) async {
    late final ImportSelection selection;
    try {
      selection = await _picker.pickAudioFiles();
    } catch (error, stackTrace) {
      return ImportBatchResult(
        items: const <ImportItemResult>[],
        selectionFailure: PermissionDenied(
          cause: error,
          stackTrace: stackTrace,
          diagnosticMetadata: const <String, String>{
            'operation': 'select_web_session_audio_files',
          },
        ),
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
      // Web 没有原生复制事务；每个候选仍独立预检，失败不会吞掉前项结果。
      if (token.isCancelled) {
        results.add(
          ImportItemResult(fileName: candidate.name, cancelled: true),
        );
        break;
      }
      results.add(
        await _createSessionItem(
          candidate: candidate,
          projectId: projectId,
          token: token,
          onProgress: onProgress,
        ),
      );
    }
    return ImportBatchResult(items: results, cancelled: token.isCancelled);
  }

  Future<ImportItemResult> _createSessionItem({
    required ImportCandidate candidate,
    required ProjectId projectId,
    required ImportCancellationToken token,
    required ImportProgressCallback? onProgress,
  }) async {
    final extension = p
        .extension(candidate.name)
        .replaceFirst('.', '')
        .toLowerCase();
    final formatHint = audioFormatHintForExtension(extension);
    if (formatHint == null) {
      return ImportItemResult(
        fileName: candidate.name,
        failure: UnsupportedAudioFormat(
          diagnosticMetadata: <String, String>{
            'fileName': candidate.name,
            'extension': extension,
            'operation': 'web_session_preflight',
          },
        ),
      );
    }

    final sourceLocator = _sourceLocator(candidate);
    if (sourceLocator == null || sourceLocator.isEmpty) {
      return ImportItemResult(
        fileName: candidate.name,
        failure: FileImportFailed(
          diagnosticMetadata: const <String, String>{
            'operation': 'web_session_source_locator',
          },
        ),
      );
    }

    late final int byteSize;
    try {
      byteSize = await candidate.length();
    } catch (error, stackTrace) {
      return ImportItemResult(
        fileName: candidate.name,
        failure: FileImportFailed(
          cause: error,
          stackTrace: stackTrace,
          diagnosticMetadata: const <String, String>{
            'operation': 'web_session_read_length',
          },
        ),
      );
    }
    if (byteSize <= 0) {
      return ImportItemResult(
        fileName: candidate.name,
        failure: FileImportFailed(
          diagnosticMetadata: const <String, String>{
            'operation': 'web_session_preflight',
            'reason': 'empty_file',
          },
        ),
      );
    }

    DateTime? modifiedAt;
    try {
      modifiedAt = await candidate.lastModified();
    } catch (_) {
      // 修改时间只是展示元数据，读取失败不影响当前会话播放。
    }
    if (token.isCancelled) {
      return ImportItemResult(fileName: candidate.name, cancelled: true);
    }
    onProgress?.call(
      ImportProgress(
        fileName: candidate.name,
        completedBytes: byteSize,
        totalBytes: byteSize,
      ),
    );

    final assetId = _assetIds.next();
    // 这里生成的资产和轨道只供当前运行时使用，不会写入 Drift 或承诺重启恢复。
    final now = DateTime.now().toUtc();
    final asset = MediaAsset(
      id: assetId,
      managedLocator: sourceLocator,
      originalName: candidate.name,
      extension: extension,
      byteSize: byteSize,
      mimeType: candidate.mimeType ?? formatHint.mimeType,
      originalModifiedAt: modifiedAt,
      importedAt: now,
    );
    final track = ProjectTrack(
      id: ProjectTrackId.parse('web-track-${assetId.value}'),
      projectId: projectId,
      mediaAssetId: assetId,
      title: candidate.name,
      order: 0,
      createdAt: now,
      updatedAt: now,
    );
    return ImportItemResult(
      fileName: candidate.name,
      asset: asset,
      track: track,
    );
  }

  static String? _defaultSourceLocator(ImportCandidate candidate) {
    return candidate is XFileImportCandidate ? candidate.file.path : null;
  }

  @override
  Future<UnusedMediaSummary> findUnusedMedia() async {
    return const UnusedMediaSummary(assets: <MediaAsset>[], totalBytes: 0);
  }

  @override
  Future<MediaCleanupBatchResult> cleanUnusedMedia({
    required Iterable<MediaAssetId> assetIds,
    required bool confirmed,
  }) async {
    return MediaCleanupBatchResult(items: const [], confirmed: confirmed);
  }
}
