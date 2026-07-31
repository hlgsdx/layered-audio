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
  backgroundMediaSessionUnavailable,
  backgroundMediaSessionInitializationFailed,
  backgroundMediaCommandFailed,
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

/// 后台媒体失败共享的、不会泄露插件对象的边界信息。
abstract class BackgroundMediaFailure extends ApplicationFailure {
  /// 创建带平台和操作诊断的后台媒体失败。
  BackgroundMediaFailure({
    required super.code,
    required super.userMessage,
    required this.platform,
    required this.operation,
    Map<String, String> diagnosticMetadata = const <String, String>{},
    super.cause,
    super.stackTrace,
    super.retryable,
  }) : super(
         diagnosticMetadata: _safeBackgroundMediaDiagnostics(
           platform: platform,
           operation: operation,
           additional: diagnosticMetadata,
         ),
       );

  /// 产生失败的平台标识，例如 `ios`、`android` 或 `web`。
  final String platform;

  /// 失败发生的应用操作，例如 `initialize` 或 `pause`。
  final String operation;
}

/// 当前平台没有可用的后台媒体会话或系统控制能力。
final class BackgroundMediaSessionUnavailable extends BackgroundMediaFailure {
  /// 创建后台媒体会话不可用失败。
  BackgroundMediaSessionUnavailable({
    super.platform = 'unknown',
    super.operation = 'unknown',
    super.userMessage = '当前平台不可用后台媒体控制',
    super.diagnosticMetadata,
    super.cause,
    super.stackTrace,
    super.retryable,
  }) : super(code: ApplicationFailureCode.backgroundMediaSessionUnavailable);
}

/// 后台媒体会话初始化失败；应用仍可保留健康的前台播放。
final class BackgroundMediaSessionInitializationFailed
    extends BackgroundMediaFailure {
  /// 创建后台媒体会话初始化失败。
  BackgroundMediaSessionInitializationFailed({
    super.platform = 'unknown',
    super.operation = 'initialize',
    super.userMessage = '后台媒体会话初始化失败，已保留前台播放',
    super.diagnosticMetadata,
    super.cause,
    super.stackTrace,
    super.retryable = true,
  }) : super(
         code:
             ApplicationFailureCode.backgroundMediaSessionInitializationFailed,
       );
}

/// 一次系统媒体命令执行失败；失败只影响该命令，不应污染健康轨道。
final class BackgroundMediaCommandFailed extends BackgroundMediaFailure {
  /// 创建后台媒体命令失败。
  BackgroundMediaCommandFailed({
    super.platform = 'unknown',
    String? operation,
    String? command,
    super.userMessage = '系统媒体命令执行失败',
    super.diagnosticMetadata,
    super.cause,
    super.stackTrace,
    super.retryable,
  }) : command = command ?? operation ?? 'unknown',
       super(
         code: ApplicationFailureCode.backgroundMediaCommandFailed,
         operation: operation ?? command ?? 'unknown',
       );

  /// 失败的系统媒体命令；与 operation 保持兼容的语义别名。
  final String command;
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

Map<String, String> _safeBackgroundMediaDiagnostics({
  required String platform,
  required String operation,
  required Map<String, String> additional,
}) {
  // 后台媒体错误可能来自系统插件，因此只保留可诊断且不暴露本地路径的信息。
  final safe = <String, String>{
    'platform': _safeDiagnosticValue(platform),
    'operation': _safeDiagnosticValue(operation),
  };
  for (final entry in additional.entries) {
    final key = entry.key.trim();
    if (key.isEmpty || _looksSensitiveBackgroundMediaKey(key)) {
      continue;
    }
    final value = _safeDiagnosticValue(entry.value);
    if (value.isNotEmpty && !_looksLikePath(value)) {
      safe[key] = value;
    }
  }
  return safe;
}

String _safeDiagnosticValue(String value) => value.trim();

bool _looksSensitiveBackgroundMediaKey(String key) {
  // 键名本身也参与过滤，避免调用方用任意字段名绕过路径信息保护。
  final normalized = key.toLowerCase();
  return normalized.contains('path') ||
      normalized.contains('locator') ||
      normalized.contains('file') ||
      normalized.contains('uri') ||
      normalized.contains('url');
}

bool _looksLikePath(String value) {
  // 同时覆盖 POSIX、Windows 和 URI 形式，系统媒体元数据不应携带这些值。
  return value.startsWith('/') ||
      value.startsWith('\\') ||
      RegExp(r'^[A-Za-z]:[\\/]').hasMatch(value) ||
      value.contains('://');
}
