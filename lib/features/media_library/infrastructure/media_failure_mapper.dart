import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/features/media_library/application/local_file_picker.dart';

/// 统一把文件系统和音频后端的边界错误翻译为应用可识别的失败值。
final class MediaFailureMapper {
  const MediaFailureMapper._();

  /// 映射选择候选、读取长度和托管复制阶段的错误。
  static ApplicationFailure mapImportFailure(
    Object error,
    StackTrace stackTrace, {
    required String operation,
    String? extension,
  }) {
    if (error is ApplicationFailure) {
      return error;
    }
    final metadata = _metadata(operation: operation, extension: extension);
    final message = _lowerMessage(error);
    final boundaryFailure = _mapBoundaryFailure(
      error,
      stackTrace,
      metadata,
      forImport: true,
    );
    if (boundaryFailure != null) {
      return boundaryFailure;
    }
    if (_containsAny(message, <String>[
      'empty',
      'zero length',
      'zero-byte',
      'no audio data',
    ])) {
      return FileImportFailed(
        cause: error,
        stackTrace: stackTrace,
        diagnosticMetadata: {...metadata, 'reason': 'empty_file'},
      );
    }
    if (_containsAny(message, <String>[
      'unsupported',
      'not a supported',
      'unknown format',
      'codec not found',
    ])) {
      return UnsupportedAudioFormat(
        cause: error,
        stackTrace: stackTrace,
        diagnosticMetadata: {...metadata, 'reason': 'unsupported_format'},
      );
    }
    return FileImportFailed(
      cause: error,
      stackTrace: stackTrace,
      diagnosticMetadata: metadata,
    );
  }

  /// 映射播放器加载阶段的原始异常；不依赖具体音频插件类型。
  static ApplicationFailure mapBackendLoadFailure(
    Object error,
    StackTrace stackTrace, {
    required String operation,
    String? extension,
    String? managedLocator,
    int? byteSize,
  }) {
    if (error is ApplicationFailure) {
      return error;
    }
    final hint = extension == null
        ? null
        : audioFormatHintForExtension(extension);
    final metadata = _metadata(
      operation: operation,
      extension: extension,
      hint: hint,
      managedLocator: managedLocator,
      byteSize: byteSize,
    );
    final message = _lowerMessage(error);
    final boundaryFailure = _mapBoundaryFailure(
      error,
      stackTrace,
      metadata,
      forImport: false,
    );
    if (boundaryFailure != null) {
      return boundaryFailure;
    }
    if (_containsAny(message, <String>[
      'unsupported',
      'not a supported',
      'unknown format',
      'codec not found',
      'format not recognized',
    ])) {
      return UnsupportedAudioFormat(
        cause: error,
        stackTrace: stackTrace,
        diagnosticMetadata: {...metadata, 'reason': 'unsupported_format'},
      );
    }
    if (_containsAny(message, <String>[
      'empty',
      'zero length',
      'zero-byte',
      'no audio data',
    ])) {
      return AudioLoadFailed(
        cause: error,
        stackTrace: stackTrace,
        diagnosticMetadata: {...metadata, 'reason': 'empty_file'},
      );
    }
    if (_containsAny(message, <String>[
      'corrupt',
      'malformed',
      'invalid data',
      'decode failed',
      'unrecognized data',
    ])) {
      return AudioLoadFailed(
        cause: error,
        stackTrace: stackTrace,
        diagnosticMetadata: {...metadata, 'reason': 'corrupt_content'},
      );
    }
    if (_containsAny(message, <String>[
      'duration unavailable',
      'unknown duration',
      'cannot determine duration',
      'duration is null',
    ])) {
      return AudioLoadFailed(
        cause: error,
        stackTrace: stackTrace,
        diagnosticMetadata: {...metadata, 'reason': 'unknown_duration'},
      );
    }
    if (operation == 'load') {
      return AudioLoadFailed(
        cause: error,
        stackTrace: stackTrace,
        diagnosticMetadata: metadata,
      );
    }
    return AudioPlaybackFailed(
      cause: error,
      stackTrace: stackTrace,
      diagnosticMetadata: metadata,
    );
  }

  /// 空文件在复制完成后仍需阻止建立可播放记录。
  static FileImportFailed emptyFile({
    required String operation,
    required String fileName,
    required int actualBytes,
    int? declaredBytes,
  }) {
    return FileImportFailed(
      diagnosticMetadata: <String, String>{
        'operation': operation,
        'reason': 'empty_file',
        'fileName': fileName,
        'actualBytes': '$actualBytes',
        if (declaredBytes != null) 'declaredBytes': '$declaredBytes',
      },
    );
  }

  /// 源文件在长度读取和流式复制之间发生变化时，不把截断副本落成资产。
  static FileImportFailed sourceSizeChanged({
    required String operation,
    required String fileName,
    required int declaredBytes,
    required int actualBytes,
  }) {
    return FileImportFailed(
      diagnosticMetadata: <String, String>{
        'operation': operation,
        'reason': 'source_size_changed',
        'fileName': fileName,
        'declaredBytes': '$declaredBytes',
        'actualBytes': '$actualBytes',
      },
    );
  }

  static ApplicationFailure? _mapBoundaryFailure(
    Object error,
    StackTrace stackTrace,
    Map<String, String> metadata, {
    required bool forImport,
  }) {
    final message = _lowerMessage(error);
    if (_containsAny(message, <String>[
      'permission denied',
      'operation not permitted',
      'access is denied',
    ])) {
      return PermissionDenied(
        cause: error,
        stackTrace: stackTrace,
        diagnosticMetadata: {...metadata, 'reason': 'permission_denied'},
      );
    }
    if (_containsAny(message, <String>[
      'no space left',
      'disk full',
      'not enough space',
    ])) {
      return StorageUnavailable(
        cause: error,
        stackTrace: stackTrace,
        diagnosticMetadata: {...metadata, 'reason': 'storage_exhausted'},
      );
    }
    if (_containsAny(message, <String>[
      'permission denied',
      'operation not permitted',
      'access is denied',
    ])) {
      return PermissionDenied(
        cause: error,
        stackTrace: stackTrace,
        diagnosticMetadata: {...metadata, 'reason': 'permission_denied'},
      );
    }
    if (_containsAny(message, <String>[
      'no space left',
      'disk full',
      'not enough space',
    ])) {
      return StorageUnavailable(
        cause: error,
        stackTrace: stackTrace,
        diagnosticMetadata: {...metadata, 'reason': 'storage_exhausted'},
      );
    }
    if (_containsAny(message, <String>[
      'file not found',
      'no such file',
      'does not exist',
      'path not found',
      'source file missing',
      'managed file missing',
    ])) {
      if (forImport) {
        return FileImportFailed(
          cause: error,
          stackTrace: stackTrace,
          diagnosticMetadata: {...metadata, 'reason': 'source_missing'},
        );
      }
      return AudioFileMissing(
        cause: error,
        stackTrace: stackTrace,
        diagnosticMetadata: {...metadata, 'reason': 'managed_file_missing'},
      );
    }
    return null;
  }

  static Map<String, String> _metadata({
    required String operation,
    String? extension,
    AudioFormatHint? hint,
    String? managedLocator,
    int? byteSize,
  }) {
    return <String, String>{
      'operation': operation,
      if (extension != null && extension.isNotEmpty) 'extension': extension,
      if (hint != null) 'format': hint.label,
      if (hint != null) 'mimeTypeHint': hint.mimeType,
      if (managedLocator != null) 'managedLocatorPresent': 'true',
      if (byteSize != null) 'byteSize': '$byteSize',
    };
  }

  static String _lowerMessage(Object error) => error.toString().toLowerCase();

  static bool _containsAny(String message, Iterable<String> needles) =>
      needles.any(message.contains);
}
