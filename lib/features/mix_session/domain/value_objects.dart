// 提供音量与播放时间的纯领域不变量。

/// 表示已归一化到 `[0, 1]` 的有限音量。
final class Volume {
  /// 创建严格合法的音量；越界值会被裁剪到合法范围。
  factory Volume(double raw) {
    if (!raw.isFinite) {
      throw ArgumentError.value(raw, 'volume', '音量必须是有限数');
    }
    return Volume._(raw.clamp(0.0, 1.0));
  }

  const Volume._(this.value);

  /// 静音音量。
  static const zero = Volume._(0);

  /// 满音量。
  static const full = Volume._(1);

  /// unity 是 full 的语义别名，便于持久化模型表达默认音量。
  static const unity = full;

  /// 归一化后的音量数值。
  final double value;

  /// 把有限或无穷输入转换为合法音量；NaN 会被拒绝。
  static double clamp(double raw) => Volume(raw).value;

  /// 只接受原本就在合法范围内的有限音量。
  static double requireFinite(double raw) {
    if (!raw.isFinite || raw < 0 || raw > 1) {
      throw ArgumentError.value(raw, 'volume', '音量必须是 [0, 1] 内的有限数');
    }
    return raw;
  }

  @override
  bool operator ==(Object other) => other is Volume && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value.toString();
}

/// 校验非负播放时间，并在有 duration 时保证 position 不越界。
Duration validatePlaybackPosition(Duration position, {Duration? duration}) {
  if (position.isNegative) {
    throw ArgumentError.value(position, 'position', '播放位置不能为负数');
  }
  if (duration != null) {
    validateDuration(duration);
    if (position > duration) {
      throw ArgumentError.value(position, 'position', '播放位置不能超过 duration');
    }
  }
  return position;
}

/// 校验可选 duration 的非负不变量。
Duration validateDuration(Duration duration) {
  if (duration.isNegative) {
    throw ArgumentError.value(duration, 'duration', 'duration 不能为负数');
  }
  return duration;
}

/// 恢复旧 checkpoint 时允许短文件安全缩短位置，不伪造超过时长的播放点。
Duration clampRestoredPosition(Duration position, {Duration? duration}) {
  if (position.isNegative) {
    throw ArgumentError.value(position, 'position', '播放位置不能为负数');
  }
  if (duration == null) {
    return position;
  }
  validateDuration(duration);
  return position > duration ? duration : position;
}

/// 计算播放器实际接收的音量，并保持 mute 不改变保存的轨道音量。
double effectiveVolume({
  required double masterVolume,
  required double trackVolume,
  required bool muted,
}) {
  final master = Volume.requireFinite(masterVolume);
  final track = Volume.requireFinite(trackVolume);
  return master * track * (muted ? 0.0 : 1.0);
}
