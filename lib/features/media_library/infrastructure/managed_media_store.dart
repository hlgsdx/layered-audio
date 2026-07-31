import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:path/path.dart' as p;
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/application/local_file_picker.dart';
import 'media_failure_mapper.dart';

/// 已完成的托管媒体文件，只暴露应用可持久化的 locator 和元数据。
final class ManagedMediaFile {
  const ManagedMediaFile({
    required this.locator,
    required this.extension,
    required this.byteSize,
  });

  /// 最终文件的应用托管 locator。
  final String locator;

  /// 由来源文件名清洗后的扩展名。
  final String extension;

  /// 实际写入最终文件的字节数，而不是来源声明长度。
  final int byteSize;
}

/// 启动清理的结果，便于日志和诊断展示实际移除的临时对象数量。
final class StartupCleanupReport {
  const StartupCleanupReport({
    required this.removedTemporaryFiles,
    required this.removedOrphanFiles,
  });

  /// 启动时移除的 `.part` 临时文件数量。
  final int removedTemporaryFiles;

  /// 启动时依据 `.orphan` 标记移除的最终文件数量。
  final int removedOrphanFiles;
}

/// 负责应用管理目录中的有界复制、同目录落盘和失败补偿。
final class ManagedMediaStore {
  ManagedMediaStore({required this.root, this.chunkSize = 64 * 1024})
    : assert(chunkSize > 0);

  /// 应用管理媒体和事务标记所在的根目录。
  final Directory root;

  /// 对来源流再次切分时使用的最大写入块大小。
  final int chunkSize;

  /// 创建目录但不扫描或删除任何合法媒体文件。
  Future<void> initialize() => root.create(recursive: true);

  /// 将候选文件写入临时文件，关闭后再在同一目录内原子改名。
  Future<ManagedMediaFile> copyCandidate({
    required ImportCandidate candidate,
    required MediaAssetId assetId,
    required int totalBytes,
    ImportCancellationToken? cancellationToken,
    ImportProgressCallback? onProgress,
  }) async {
    final token = cancellationToken ?? ImportCancellationToken();
    final extension = sanitizeManagedExtension(candidate.name);
    final finalPath = p.join(root.path, '${assetId.value}.$extension');
    final temporaryPath = '$finalPath.part';
    IOSink? sink;

    try {
      // 使用同目录临时文件，确保完成复制前不会出现看似合法的最终媒体路径。
      await initialize();
      token.throwIfCancelled();
      sink = File(temporaryPath).openWrite();
      var copiedBytes = 0;
      await for (final chunk in candidate.openRead()) {
        token.throwIfCancelled();
        // 对来源流再次按固定大小切块，控制单次写入量并持续报告进度。
        for (var offset = 0; offset < chunk.length; offset += chunkSize) {
          token.throwIfCancelled();
          final end = math.min(offset + chunkSize, chunk.length);
          final boundedChunk = chunk.sublist(offset, end);
          sink.add(boundedChunk);
          await sink.flush();
          copiedBytes += boundedChunk.length;
          onProgress?.call(
            ImportProgress(
              fileName: candidate.name,
              completedBytes: copiedBytes,
              totalBytes: totalBytes,
            ),
          );
        }
      }
      token.throwIfCancelled();
      await sink.close();
      sink = null;
      // 关闭临时文件后在同一目录内改名，避免数据库引用到半成品。
      await File(temporaryPath).rename(finalPath);
      return ManagedMediaFile(
        locator: finalPath,
        extension: extension,
        byteSize: copiedBytes,
      );
    } catch (error, stackTrace) {
      if (sink != null) {
        await sink.close().catchError((_) {});
      }
      await _deleteIfExists(File(temporaryPath));
      if (error is ImportCancelled) {
        rethrow;
      }
      throw _mapCopyFailure(error, stackTrace);
    }
  }

  /// 删除托管文件；删除失败时写入仅供启动恢复使用的孤儿标记。
  Future<void> deleteManaged(String locator) async {
    final file = File(locator);
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } catch (error, stackTrace) {
      await _writeOrphanMarker(locator);
      throw MediaFailureMapper.mapImportFailure(
        error,
        stackTrace,
        operation: 'delete_managed_file',
      );
    }
  }

  /// 仅移除未完成复制和已登记的失败事务孤儿，不触碰合法的未引用媒体。
  Future<StartupCleanupReport> cleanupIncompleteImports() async {
    if (!await root.exists()) {
      return const StartupCleanupReport(
        removedTemporaryFiles: 0,
        removedOrphanFiles: 0,
      );
    }
    var temporaryCount = 0;
    var orphanCount = 0;
    await for (final entity in root.list(followLinks: false)) {
      if (entity is! File) {
        continue;
      }
      final fileName = p.basename(entity.path);
      if (fileName.endsWith('.part')) {
        await _deleteIfExists(entity);
        temporaryCount++;
        continue;
      }
      if (!fileName.endsWith('.orphan')) {
        continue;
      }
      final locator = (await entity.readAsString()).trim();
      if (_isManagedPath(locator)) {
        await _deleteIfExists(File(locator));
      }
      await _deleteIfExists(entity);
      orphanCount++;
    }
    return StartupCleanupReport(
      removedTemporaryFiles: temporaryCount,
      removedOrphanFiles: orphanCount,
    );
  }

  /// 供事务补偿登记最终文件，避免数据库写入失败后留下不可追踪文件。
  Future<void> recordOrphan(String locator) => _writeOrphanMarker(locator);

  /// 扩展名只保留安全 ASCII 字符；受支持格式仍保持原始格式提示。
  static String sanitizeManagedExtension(String fileName) {
    final rawExtension = p
        .extension(fileName)
        .replaceFirst('.', '')
        .toLowerCase();
    final sanitized = rawExtension.replaceAll(RegExp(r'[^a-z0-9]'), '');
    return sanitized.isEmpty ? 'audio' : sanitized;
  }

  Future<void> _writeOrphanMarker(String locator) async {
    if (!_isManagedPath(locator)) {
      return;
    }
    await initialize();
    final marker = File('$locator.orphan');
    await marker.writeAsString(locator, flush: true);
  }

  bool _isManagedPath(String locator) {
    // 只允许删除根目录内部的文件，拒绝空路径、根目录本身和目录外路径。
    final normalizedRoot = p.normalize(p.absolute(root.path));
    final normalizedLocator = p.normalize(p.absolute(locator));
    return normalizedLocator != normalizedRoot &&
        p.isWithin(normalizedRoot, normalizedLocator);
  }

  Future<void> _deleteIfExists(File file) async {
    if (await file.exists()) {
      await file.delete();
    }
  }

  ApplicationFailure _mapCopyFailure(Object error, StackTrace stackTrace) {
    return MediaFailureMapper.mapImportFailure(
      error,
      stackTrace,
      operation: 'copy_managed_file',
    );
  }
}
