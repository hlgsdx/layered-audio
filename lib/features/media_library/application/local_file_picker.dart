import 'dart:async';

import 'package:path/path.dart' as p;
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';

/// 长文件复制进度回调，不把文件内容带回界面层。
typedef ImportProgressCallback = void Function(ImportProgress progress);

/// 导入服务接收的文件复制进度；回调只携带计数，不保留文件内容。
final class ImportProgress {
  const ImportProgress({
    required this.fileName,
    required this.completedBytes,
    required this.totalBytes,
  });

  /// 当前正在复制的原始文件名，仅用于进度展示。
  final String fileName;

  /// 已经从来源流读取并写入托管文件的字节数。
  final int completedBytes;

  /// 预检得到的来源长度；小于等于零表示无法计算比例。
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
  /// 取消状态只允许从未取消变为已取消，不支持恢复。
  bool _isCancelled = false;

  /// 当前复制流程是否应在下一个安全边界停止。
  bool get isCancelled => _isCancelled;

  /// 请求协作式取消；不会强行中断已经进行中的文件系统写入。
  void cancel() => _isCancelled = true;

  /// 在复制循环中检查取消状态，并用专门异常退出当前候选项。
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
  /// 文件选择器提供的显示名称，通常包含原始扩展名。
  String get name;

  /// 选择器报告的 MIME 类型，缺失时由扩展名提示补充。
  String? get mimeType;

  /// 读取来源长度，用于预检和复制完整性校验。
  Future<int> length();

  /// 读取可选的来源修改时间；失败不应阻止流式导入。
  Future<DateTime?> lastModified();

  /// 以流形式读取文件，避免把长音频一次性载入 Dart 内存。
  Stream<List<int>> openRead();
}

/// 文件选择器应用边界；取消必须作为正常结果返回。
abstract interface class LocalFilePicker {
  /// 打开多选入口；用户取消必须返回 [ImportSelection.cancelled]。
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

  /// 选中的候选文件；列表在构造时冻结，避免异步导入期间被外部修改。
  final List<ImportCandidate> candidates;

  /// 是否是用户取消选择，而不是选择器发生异常。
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

  /// 与该结果对应的用户可见文件名。
  final String fileName;

  /// 成功导入后创建的媒体资产；失败或取消时为空。
  final MediaAsset? asset;

  /// 成功导入后创建的项目轨道；资产与轨道必须成对出现。
  final ProjectTrack? track;

  /// 该文件的结构化失败；不影响同一批次其他文件继续处理。
  final ApplicationFailure? failure;

  /// 只通过轻量元数据发现的重复候选，不能视为字节级重复。
  final List<DuplicateImportMatch> duplicateMatches;

  /// 该文件是否因用户取消或重复策略拒绝而未完成导入。
  final bool cancelled;

  /// 只有资产、轨道均已创建且没有失败值时才算成功。
  bool get succeeded => asset != null && track != null && failure == null;
}

/// 一次导入的聚合结果；选择器级异常与逐文件失败分开表达。
final class ImportBatchResult {
  ImportBatchResult({
    required Iterable<ImportItemResult> items,
    this.selectionFailure,
    this.cancelled = false,
  }) : items = List<ImportItemResult>.unmodifiable(items);

  /// 每个候选文件的独立结果，顺序与选择器返回顺序一致。
  final List<ImportItemResult> items;

  /// 选择器整体失败时的错误；逐文件失败仍放在 [items] 中。
  final ApplicationFailure? selectionFailure;

  /// 是否在处理完全部候选前收到取消请求。
  final bool cancelled;

  /// 批次中是否至少有一个文件完成了资产和轨道创建。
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

  /// 规范化后的文件扩展名，不含点号。
  final String extension;

  /// 供选择器和元数据使用的 MIME 类型提示。
  final String mimeType;

  /// 面向界面的短格式名称。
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

  /// 格式族枚举，用于应用内部判断。
  final SupportedAudioFormat format;

  /// 不含点号的小写扩展名。
  final String extension;

  /// 与格式对应的 MIME 类型提示。
  final String mimeType;

  /// 面向用户或诊断的格式标签。
  final String label;
}

/// 扩展名到轻量格式提示的规范化查找表；键统一为小写且不带点号。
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

  /// 已存在的疑似重复资产，仅作为提示来源。
  final MediaAsset existingAsset;

  /// 新选择文件的原始名称。
  final String incomingName;

  /// 新选择文件的规范化扩展名。
  final String incomingExtension;

  /// 新选择文件在复制前读取到的字节数。
  final int incomingByteSize;

  /// 触发提示的元数据字段集合。
  final Set<DuplicateMatchField> matchedFields;

  /// 该策略没有计算指纹，因此永远不能把元数据匹配当作字节级相等。
  bool get fingerprintVerified => false;
}

/// 重复导入提示的决策边界；默认策略允许导入并为两个资产生成不同身份。
abstract interface class DuplicateImportPolicy {
  /// 返回是否允许当前候选继续复制和入库。
  FutureOr<bool> shouldAllow(DuplicateImportMatch match);
}

/// MVP 默认不阻止重复导入；界面可以在调用策略时展示可选警告。
final class AllowDuplicateImportPolicy implements DuplicateImportPolicy {
  const AllowDuplicateImportPolicy();

  @override
  bool shouldAllow(DuplicateImportMatch match) => true;
}

/// 将重复导入警告交给上层决定，但不改变默认的非阻塞行为。
final class CallbackDuplicateImportPolicy implements DuplicateImportPolicy {
  const CallbackDuplicateImportPolicy(this.callback);

  /// 由界面或宿主决定是否继续导入的回调。
  final FutureOr<bool> Function(DuplicateImportMatch match) callback;

  @override
  FutureOr<bool> shouldAllow(DuplicateImportMatch match) => callback(match);
}

/// 生成应用管理的媒体资产身份，避免重复导入错误复用同一个 ID。
final class MediaAssetIdGenerator {
  /// 同一进程内最近发出的时间戳，防止系统时钟回拨造成 ID 冲突。
  static int _lastIssuedTimestamp = 0;

  /// 当前生成器的序列号，用于区分同一微秒内的多个资产。
  int _sequence = 0;

  /// 组合单调时间戳和实例序列，生成新的媒体资产 ID。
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
