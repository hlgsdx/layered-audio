// 提供领域层使用的、彼此不可混淆的稳定标识值对象。

/// 所有领域标识共享的最小验证规则。
abstract class ValidatedId {
  /// 使用已经验证过的文本创建标识。
  const ValidatedId._(this.value);

  /// 标识的稳定字符串值。
  final String value;

  @override
  bool operator ==(Object other) =>
      other.runtimeType == runtimeType &&
      other is ValidatedId &&
      other.value == value;

  @override
  int get hashCode => Object.hash(runtimeType, value);

  @override
  String toString() => value;

  /// 校验并规范化外部传入的标识文本。
  static String validate(String raw, String fieldName) {
    final normalized = raw.trim();
    if (normalized.isEmpty || normalized.length > 256) {
      throw ArgumentError.value(raw, fieldName, '标识必须为 1 到 256 个字符');
    }
    if (normalized.contains(RegExp(r'[\u0000-\u001f\u007f]')) ||
        normalized.contains(RegExp(r'\s'))) {
      throw ArgumentError.value(raw, fieldName, '标识不能包含空白或控制字符');
    }
    return normalized;
  }
}

/// 项目的稳定标识，不与媒体资产或播放轨道标识混用。
final class ProjectId extends ValidatedId {
  /// 校验并创建项目标识。
  factory ProjectId(String value) =>
      ProjectId._(ValidatedId.validate(value, 'projectId'));

  /// 从数据库或路由文本解析项目标识。
  factory ProjectId.parse(String value) => ProjectId(value);

  const ProjectId._(super.value) : super._();
}

/// 项目内播放轨道的稳定标识。
final class ProjectTrackId extends ValidatedId {
  /// 校验并创建项目轨道标识。
  factory ProjectTrackId(String value) =>
      ProjectTrackId._(ValidatedId.validate(value, 'projectTrackId'));

  /// 从数据库或播放器边界解析项目轨道标识。
  factory ProjectTrackId.parse(String value) => ProjectTrackId(value);

  const ProjectTrackId._(super.value) : super._();
}

/// 受项目引用的媒体资产稳定标识。
final class MediaAssetId extends ValidatedId {
  /// 校验并创建媒体资产标识。
  factory MediaAssetId(String value) =>
      MediaAssetId._(ValidatedId.validate(value, 'mediaAssetId'));

  /// 从数据库或托管存储边界解析媒体资产标识。
  factory MediaAssetId.parse(String value) => MediaAssetId(value);

  const MediaAssetId._(super.value) : super._();
}
