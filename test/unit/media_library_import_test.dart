import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/features/media_library/application/local_file_picker.dart';
import 'package:layered_audio/features/media_library/infrastructure/media_failure_mapper.dart';

void main() {
  // 这些测试只验证媒体库边界的格式和失败值，不启动真实播放器或读取大型文件。
  test('recognizes MP3, M4A/AAC, WAV and FLAC format hints', () {
    final expected = <String, String>{
      'MP3': 'audio/mpeg',
      'M4A': 'audio/mp4',
      'AAC': 'audio/aac',
      'WAV': 'audio/wav',
      'FLAC': 'audio/flac',
    };

    for (final entry in expected.entries) {
      final hint = audioFormatHintForFileName('sample.${entry.key}');
      expect(hint, isNotNull);
      expect(hint!.mimeType, entry.value);
      expect(hint.label, entry.key);
    }
    expect(
      audioFormatHintForExtension('.Mp3')!.format,
      SupportedAudioFormat.mp3,
    );
    expect(audioFormatHintForExtension('ogg'), isNull);
  });

  test('maps backend format, content and duration failures', () {
    final unsupported = MediaFailureMapper.mapBackendLoadFailure(
      StateError('codec not found for source'),
      StackTrace.current,
      operation: 'load',
      extension: 'flac',
    );
    final corrupt = MediaFailureMapper.mapBackendLoadFailure(
      StateError('corrupt audio data'),
      StackTrace.current,
      operation: 'load',
      extension: 'wav',
    );
    final empty = MediaFailureMapper.mapBackendLoadFailure(
      StateError('zero-byte source'),
      StackTrace.current,
      operation: 'load',
      extension: 'm4a',
    );
    final unknownDuration = MediaFailureMapper.mapBackendLoadFailure(
      StateError('duration unavailable'),
      StackTrace.current,
      operation: 'load',
      extension: 'aac',
    );

    expect(unsupported, isA<UnsupportedAudioFormat>());
    expect(unsupported.diagnosticMetadata['format'], 'FLAC');
    expect(unsupported.diagnosticMetadata['mimeTypeHint'], 'audio/flac');
    expect(corrupt, isA<AudioLoadFailed>());
    expect(corrupt.diagnosticMetadata['reason'], 'corrupt_content');
    expect(empty.diagnosticMetadata['reason'], 'empty_file');
    expect(unknownDuration.diagnosticMetadata['reason'], 'unknown_duration');
  });

  test('maps missing, permission and storage backend failures', () {
    final missing = MediaFailureMapper.mapBackendLoadFailure(
      FileSystemException(
        'No such file or directory',
        '/managed/missing.mp3',
        OSError('No such file or directory', 2),
      ),
      StackTrace.current,
      operation: 'load',
      extension: 'mp3',
      managedLocator: '/managed/missing.mp3',
    );
    final permission = MediaFailureMapper.mapBackendLoadFailure(
      StateError('access is denied'),
      StackTrace.current,
      operation: 'load',
      extension: 'mp3',
    );
    final storage = MediaFailureMapper.mapBackendLoadFailure(
      StateError('disk full'),
      StackTrace.current,
      operation: 'load',
      extension: 'mp3',
    );

    expect(missing, isA<AudioFileMissing>());
    expect(missing.diagnosticMetadata['managedLocatorPresent'], 'true');
    expect(permission, isA<PermissionDenied>());
    expect(storage, isA<StorageUnavailable>());
  });
}
