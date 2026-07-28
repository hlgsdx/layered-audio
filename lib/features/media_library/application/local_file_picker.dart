import 'dart:async';

import 'package:path/path.dart' as p;
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';

/// 长文件复制进度回调，不把文件内容带回 UI 层。
typedef ImportProgressCallback = void Function(ImportProgress progress);

/// 导入服务接收的文件复制进度；回调只携带计数，不保留文件内容。
final class ImportProgress {
  const ImportProgress({
    required this.fileName,
    required this.completedBytes,
    required this.totalBytes,
  });

  final String fileName;
  final int completedBytes;
  final int totalBytes;

  /// 对未知长度文件不伪造百分比。
  double? get fraction {
    if (totalBytes <= 0) {
      return null;
    }
    return completedBytes / totalBytes;
  }
}

/// 长文件复制的协作式取消标记，复制循环在每个安全边界检查它。
final class ImportCancellationToken {
  bool _isCancelled = false;

  bool get isCancelled => _isCancelled;

  void cancel() => _isCancelled = true;

  void throwIfCancelled() {
    if (_isCancelled) {
      throw const ImportCancelled();
    }
  }
}

/// 取消不是系统异常；服务会将当前项目标记为未创建轨道并停止后续复制。
final class ImportCancelled implements Exception {
  const ImportCancelled();

  @override
  String toString() => 'Import was cancelled';
}

/// 应用层文件候选描述，隔离 XFile、平台路径和安全作用域对象。
abstract interface class ImportCandidate {
  String get name;

  String? get mimeType;

  Future<int> length();

  Future<DateTime?> lastModified();

  Stream<List<int>> openRead();
}

/// 文件选择器应用边界；取消必须作为正常结果返回。
abstract interface class LocalFilePicker {
  Future<ImportSelection> pickAudioFiles();
}

/// 一次选择结果，候选文件由应用自有接口描述而不是插件类型。
final class ImportSelection {
  ImportSelection.selected(Iterable<ImportCandidate> candidates)
    : candidates = List<ImportCandidate>.unmodifiable(candidates),
      cancelled = false;

  const ImportSelection.cancelled()
    : candidates = const <ImportCandidate>[],
      cancelled = true;

  final List<ImportCandidate> candidates;
  final bool cancelled;
}

/// 单个候选文件的导入结果；一个失败项不会抑制同批次其他文件。
final class ImportItemResult {
  ImportItemResult({
    required this.fileName,
    this.asset,
    this.track,
    this.failure,
    Iterable<DuplicateImportMatch> duplicateMatches =
        const <DuplicateImportMatch>[],
    this.cancelled = false,
  }) : duplicateMatches = List<DuplicateImportMatch>.unmodifiable(
         duplicateMatches,
       );

  final String fileName;
  final MediaAsset? asset;
  final ProjectTrack? track;
  final ApplicationFailure? failure;
  final List<DuplicateImportMatch> duplicateMatches;
  final bool cancelled;

  bool get succeeded => asset != null && track != null && failure == null;
}

/// 一次导入的聚合结果；选择器级异常与逐文件失败分开表达。
final class ImportBatchResult {
  ImportBatchResult({
    required Iterable<ImportItemResult> items,
    this.selectionFailure,
    this.cancelled = false,
  }) : items = List<ImportItemResult>.unmodifiable(items);

  final List<ImportItemResult> items;
  final ApplicationFailure? selectionFailure;
  final bool cancelled;

  bool get hasSuccess => items.any((item) => item.succeeded);
}

/// 应用在导入预检阶段能够识别的格式族；真正的解码能力仍由后端决定。
enum SupportedAudioFormat {
  mp3('mp3', 'audio/mpeg', 'MP3'),
  m4a('m4a', 'audio/mp4', 'M4A'),
  aac('aac', 'audio/aac', 'AAC'),
  wav('wav', 'audio/wav', 'WAV'),
  flac('flac', 'audio/flac', 'FLAC');

  const SupportedAudioFormat(this.extension, this.mimeType, this.label);

  final String extension;
  final String mimeType;
  final String label;
}

/// 供文件选择、资产元数据和后端诊断共用的轻量格式提示。
final class AudioFormatHint {
  const AudioFormatHint({
    required this.format,
    required this.extension,
    required this.mimeType,
    required this.label,
  });

  final SupportedAudioFormat format;
  final String extension;
  final String mimeType;
  final String label;
}

const Map<String, AudioFormatHint> audioFormatHintsByExtension =
    <String, AudioFormatHint>{
      'mp3': AudioFormatHint(
        format: SupportedAudioFormat.mp3,
        extension: 'mp3',
        mimeType: 'audio/mpeg',
        label: 'MP3',
      ),
      'm4a': AudioFormatHint(
        format: SupportedAudioFormat.m4a,
        extension: 'm4a',
        mimeType: 'audio/mp4',
        label: 'M4A',
      ),
      'aac': AudioFormatHint(
        format: SupportedAudioFormat.aac,
        extension: 'aac',
        mimeType: 'audio/aac',
        label: 'AAC',
      ),
      'wav': AudioFormatHint(
        format: SupportedAudioFormat.wav,
        extension: 'wav',
        mimeType: 'audio/wav',
        label: 'WAV',
      ),
      'flac': AudioFormatHint(
        format: SupportedAudioFormat.flac,
        extension: 'flac',
        mimeType: 'audio/flac',
        label: 'FLAC',
      ),
    };

/// 支持的扩展名是预检提示，最终可播放性仍由实际播放器解码决定。
const Set<String> supportedImportExtensions = <String>{
  'mp3',
  'm4a',
  'aac',
  'wav',
  'flac',
};

/// 根据扩展名返回格式提示；调用方可以传入带点号或任意大小写。
AudioFormatHint? audioFormatHintForExtension(String extension) {
  final normalized = extension.replaceFirst(RegExp(r'^\.'), '').toLowerCase();
  return audioFormatHintsByExtension[normalized];
}

/// 从文件名提取格式提示，不读取文件内容，也不声称内容一定可解码。
AudioFormatHint? audioFormatHintForFileName(String fileName) =>
    audioFormatHintForExtension(p.extension(fileName));

/// 将文件扩展名映射为可供播放器和诊断使用的格式提示。
String? mimeTypeHintForExtension(String extension) {
  return audioFormatHintForExtension(extension)?.mimeType;
}

/// 元数据匹配字段只用于可选提示，不足以证明两个文件字节级相同。
enum DuplicateMatchField {
  originalName,
  extension,
  byteSize,
  originalModifiedAt,
}

/// 一次不读取完整文件内容的重复导入候选匹配。
final class DuplicateImportMatch {
  DuplicateImportMatch({
    required this.existingAsset,
    required this.incomingName,
    required this.incomingExtension,
    required this.incomingByteSize,
    required Iterable<DuplicateMatchField> matchedFields,
  }) : matchedFields = Set<DuplicateMatchField>.unmodifiable(matchedFields);

  final MediaAsset existingAsset;
  final String incomingName;
  final String incomingExtension;
  final int incomingByteSize;
  final Set<DuplicateMatchField> matchedFields;

  /// 该策略没有计算指纹，因此永远不能把元数据匹配当作字节级相等。
  bool get fingerprintVerified => false;
}

/// 重复导入提示的决策边界；默认策略允许导入并为两个资产生成不同身份。
abstract interface class DuplicateImportPolicy {
  FutureOr<bool> shouldAllow(DuplicateImportMatch match);
}

/// MVP 默认不阻止重复导入；UI 可以在调用策略时展示可选警告。
final class AllowDuplicateImportPolicy implements DuplicateImportPolicy {
  const AllowDuplicateImportPolicy();

  @override
  bool shouldAllow(DuplicateImportMatch match) => true;
}

/// 将重复导入警告交给上层决定，但不改变默认的非阻塞行为。
final class CallbackDuplicateImportPolicy implements DuplicateImportPolicy {
  const CallbackDuplicateImportPolicy(this.callback);

  final FutureOr<bool> Function(DuplicateImportMatch match) callback;

  @override
  FutureOr<bool> shouldAllow(DuplicateImportMatch match) => callback(match);
}

/// 生成应用管理的媒体资产身份，避免重复导入错误复用同一个 ID。
final class MediaAssetIdGenerator {
  static int _lastIssuedTimestamp = 0;

  int _sequence = 0;

  MediaAssetId next() {
    final wallClock = DateTime.now().microsecondsSinceEpoch;
    final timestamp = wallClock <= _lastIssuedTimestamp
        ? _lastIssuedTimestamp + 1
        : wallClock;
    _lastIssuedTimestamp = timestamp;
    _sequence++;
    return MediaAssetId('asset-$timestamp-$_sequence');
  }
}
