// 提供跨基础设施边界传递的不可变结构化失败值。

/// 应用层可识别的失败种类。
enum ApplicationFailureCode {
  unsupportedAudioFormat,
  audioFileMissing,
  audioLoadFailed,
  audioPlaybackFailed,
  audioSeekFailed,
  fileImportFailed,
  storageUnavailable,
  databaseFailure,
  permissionDenied,
  resourceDisposed,
  unexpected,
}

/// 失败诊断的统一不可变载体，既可面向用户也可保留边界信息。
abstract class ApplicationFailure implements Exception {
  /// 创建一个结构化应用失败。
  ApplicationFailure({
    required this.code,
    required this.userMessage,
    Map<String, String> diagnosticMetadata = const <String, String>{},
    this.cause,
    this.stackTrace,
    this.retryable = false,
  }) : diagnosticMetadata = Map<String, String>.unmodifiable(
         diagnosticMetadata,
       );

  /// 稳定的失败代码。
  final ApplicationFailureCode code;

  /// 可直接展示或进一步本地化的消息。
  final String userMessage;

  /// 不会泄露插件对象的边界诊断字段。
  final Map<String, String> diagnosticMetadata;

  /// 原始异常；仅作为诊断信息保留。
  final Object? cause;

  /// 原始异常堆栈；仅作为诊断信息保留。
  final StackTrace? stackTrace;

  /// 是否适合由上层自动重试。
  final bool retryable;

  @override
  String toString() => '$runtimeType(${code.name}): $userMessage';
}

/// 构造具有统一默认值的音频失败基类实例。
abstract class AudioApplicationFailure extends ApplicationFailure {
  /// 创建音频边界失败。
  AudioApplicationFailure({
    required super.code,
    required super.userMessage,
    super.diagnosticMetadata,
    super.cause,
    super.stackTrace,
    super.retryable,
  });
}

/// 表示文件扩展名或内容不是当前后端支持的音频格式。
final class UnsupportedAudioFormat extends AudioApplicationFailure {
  /// 创建不支持格式失败。
  UnsupportedAudioFormat({
    super.userMessage = '当前平台不支持此音频格式',
    super.diagnosticMetadata,
    super.cause,
    super.stackTrace,
  }) : super(code: ApplicationFailureCode.unsupportedAudioFormat);
}

/// 表示应用管理的音频文件不存在或不可访问。
final class AudioFileMissing extends AudioApplicationFailure {
  /// 创建文件缺失失败。
  AudioFileMissing({
    super.userMessage = '找不到应用管理的音频文件',
    super.diagnosticMetadata,
    super.cause,
    super.stackTrace,
  }) : super(code: ApplicationFailureCode.audioFileMissing);
}

/// 表示加载或解码音频失败。
final class AudioLoadFailed extends AudioApplicationFailure {
  /// 创建音频加载失败。
  AudioLoadFailed({
    super.userMessage = '音频加载失败',
    super.diagnosticMetadata,
    super.cause,
    super.stackTrace,
  }) : super(code: ApplicationFailureCode.audioLoadFailed);
}

/// 表示播放或播放器运行时失败。
final class AudioPlaybackFailed extends AudioApplicationFailure {
  /// 创建音频播放失败。
  AudioPlaybackFailed({
    super.userMessage = '音频播放失败',
    super.diagnosticMetadata,
    super.cause,
    super.stackTrace,
  }) : super(code: ApplicationFailureCode.audioPlaybackFailed);
}

/// 表示有效 seek 请求被后端拒绝或无法完成。
final class AudioSeekFailed extends AudioApplicationFailure {
  /// 创建音频 seek 失败。
  AudioSeekFailed({
    super.userMessage = '音频定位失败',
    super.diagnosticMetadata,
    super.cause,
    super.stackTrace,
  }) : super(code: ApplicationFailureCode.audioSeekFailed);
}

/// 表示导入文件复制或临时文件整理失败。
final class FileImportFailed extends ApplicationFailure {
  /// 创建文件导入失败。
  FileImportFailed({
    super.userMessage = '文件导入失败',
    super.diagnosticMetadata,
    super.cause,
    super.stackTrace,
    super.retryable,
  }) : super(code: ApplicationFailureCode.fileImportFailed);
}

/// 表示应用管理存储不可用或空间不足。
final class StorageUnavailable extends ApplicationFailure {
  /// 创建存储不可用失败。
  StorageUnavailable({
    super.userMessage = '应用存储暂时不可用',
    super.diagnosticMetadata,
    super.cause,
    super.stackTrace,
    super.retryable = true,
  }) : super(code: ApplicationFailureCode.storageUnavailable);
}

/// 表示持久化数据库操作失败。
final class DatabaseFailure extends ApplicationFailure {
  /// 创建数据库失败。
  DatabaseFailure({
    super.userMessage = '项目数据保存失败',
    super.diagnosticMetadata,
    super.cause,
    super.stackTrace,
    super.retryable = true,
  }) : super(code: ApplicationFailureCode.databaseFailure);
}

/// 表示用户没有授予文件或存储访问权限。
final class PermissionDenied extends ApplicationFailure {
  /// 创建权限失败。
  PermissionDenied({
    super.userMessage = '没有获得所需的文件访问权限',
    super.diagnosticMetadata,
    super.cause,
    super.stackTrace,
  }) : super(code: ApplicationFailureCode.permissionDenied);
}

/// 表示未被更具体失败类型覆盖的边界异常。
final class UnexpectedApplicationFailure extends ApplicationFailure {
  /// 创建带原始异常诊断的通用失败。
  UnexpectedApplicationFailure({
    super.userMessage = '发生了未预期的应用错误',
    super.diagnosticMetadata,
    super.cause,
    super.stackTrace,
  }) : super(code: ApplicationFailureCode.unexpected);
}

/// 表示对象已经释放后仍收到命令的边界失败。
final class ResourceDisposedFailure extends ApplicationFailure {
  /// 创建资源已释放失败。
  ResourceDisposedFailure({
    super.userMessage = '资源已经释放',
    super.diagnosticMetadata,
    super.cause,
    super.stackTrace,
  }) : super(code: ApplicationFailureCode.resourceDisposed);
}
