import 'package:file_selector/file_selector.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/features/media_library/application/local_file_picker.dart';

/// 通过 file_selector 打开原生多选对话框，插件对象只停留在基础设施边界。
final class FileSelectorLocalFilePicker implements LocalFilePicker {
  /// 创建使用平台文件选择器的导入适配器。
  const FileSelectorLocalFilePicker();

  /// 预检和原生对话框共同使用的扩展名白名单。
  static const List<String> _extensions = <String>[
    'mp3',
    'm4a',
    'aac',
    'wav',
    'flac',
  ];

  /// iOS 只读取 UTI，其他平台继续使用扩展名和 MIME 类型过滤。
  static const XTypeGroup audioTypeGroup = XTypeGroup(
    label: 'Audio',
    extensions: _extensions,
    mimeTypes: <String>[
      'audio/mpeg',
      'audio/mp4',
      'audio/aac',
      'audio/wav',
      'audio/flac',
    ],
    uniformTypeIdentifiers: <String>['public.audio'],
  );

  @override
  Future<ImportSelection> pickAudioFiles() async {
    try {
      final files = await openFiles(
        acceptedTypeGroups: const <XTypeGroup>[audioTypeGroup],
      );
      if (files.isEmpty) {
        return const ImportSelection.cancelled();
      }
      return ImportSelection.selected(files.map(XFileImportCandidate.new));
    } catch (error, stackTrace) {
      throw PermissionDenied(
        cause: error,
        stackTrace: stackTrace,
        diagnosticMetadata: const <String, String>{
          'operation': 'select_audio_files',
        },
      );
    }
  }
}

/// 将 XFile 的流式读取能力转换为应用自己的导入候选接口。
final class XFileImportCandidate implements ImportCandidate {
  /// 保存插件候选，只在基础设施边界内暴露其读取能力。
  const XFileImportCandidate(this.file);

  /// 原生选择器返回的文件代理，不在应用层继续传播。
  final XFile file;

  @override
  String get name => file.name;

  @override
  String? get mimeType => file.mimeType;

  @override
  Future<int> length() => file.length();

  @override
  Future<DateTime?> lastModified() async => file.lastModified();

  @override
  Stream<List<int>> openRead() => file.openRead();
}
