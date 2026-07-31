// 定义项目级系统媒体投影使用的不可变、插件中立值对象。

import 'package:layered_audio/core/ids/validated_ids.dart';

/// 系统媒体会话可能认识的播放传输控制。
///
/// 当前产品只会发布 [play] 和 [pause]。其余值保留在领域模型中，方便
/// 测试明确断言它们不会被投影到系统控制面板。
enum SystemMediaControl {
  play,
  pause,
  previous,
  next,
  seek,
  fastForward,
  rewind,
  rating,
  browse,
}

/// 公开给系统媒体会话的聚合播放状态。
enum SystemMediaPlaybackStatus { idle, playing, paused, stopped }

/// 当前项目的安全媒体元数据。
///
/// 该值对象有意不接受 locator、文件路径、URI 或单轨媒体信息。稳定的
/// [mediaId] 只由 [projectId] 派生，因此系统媒体层不会因为发布元数据而
/// 暴露应用托管文件的位置。
final class ProjectMediaMetadata {
  /// 创建项目级媒体元数据。
  ProjectMediaMetadata({
    required this.projectId,
    required String title,
    String album = '叠声 / Layered Audio',
    this.subtitle,
    this.audibleTrackCount,
  }) : title = _requireNonEmpty(title, 'title'),
       album = _requireNonEmpty(album, 'album') {
    if (audibleTrackCount != null && audibleTrackCount! < 0) {
      throw ArgumentError.value(
        audibleTrackCount,
        'audibleTrackCount',
        'audibleTrackCount 不能为负数',
      );
    }
    if (subtitle != null && subtitle!.trim().isEmpty) {
      throw ArgumentError.value(subtitle, 'subtitle', 'subtitle 不能为空字符串');
    }
  }

  /// 项目的稳定身份。
  final ProjectId projectId;

  /// 对用户显示的项目标题。
  final String title;

  /// 对用户显示的应用/专辑标签。
  final String album;

  /// 可选的项目级短副标题，例如当前可听轨道数量。
  final String? subtitle;

  /// 可选的可听轨道数；不代表队列或共同时间轴。
  final int? audibleTrackCount;

  /// 由项目身份派生的稳定系统媒体项 ID。
  String get mediaId => 'project:${projectId.value}';

  /// 与常见媒体 API 命名兼容的稳定 ID 别名。
  String get id => mediaId;

  /// 与媒体 API 常见命名兼容的应用标签别名。
  String get application => album;

  /// 复制项目元数据并替换局部展示字段。
  ProjectMediaMetadata copyWith({
    ProjectId? projectId,
    String? title,
    String? album,
    String? subtitle,
    int? audibleTrackCount,
  }) {
    return ProjectMediaMetadata(
      projectId: projectId ?? this.projectId,
      title: title ?? this.title,
      album: album ?? this.album,
      subtitle: subtitle ?? this.subtitle,
      audibleTrackCount: audibleTrackCount ?? this.audibleTrackCount,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ProjectMediaMetadata &&
        other.projectId == projectId &&
        other.title == title &&
        other.album == album &&
        other.subtitle == subtitle &&
        other.audibleTrackCount == audibleTrackCount;
  }

  @override
  int get hashCode =>
      Object.hash(projectId, title, album, subtitle, audibleTrackCount);

  @override
  String toString() {
    return 'ProjectMediaMetadata(projectId: $projectId, title: $title, '
        'album: $album, subtitle: $subtitle, '
        'audibleTrackCount: $audibleTrackCount)';
  }
}

/// 一次系统媒体状态发布的不可变值对象。
final class SystemMediaPlaybackState {
  /// 创建状态，并过滤当前产品不支持的系统控制。
  factory SystemMediaPlaybackState({
    required SystemMediaPlaybackStatus status,
    Iterable<SystemMediaControl> controls = const <SystemMediaControl>{},
    bool degraded = false,
    int? bindingGeneration,
  }) {
    final supportedControls = controls.where(_isSupportedSystemControl).toSet();
    return SystemMediaPlaybackState._(
      status: status,
      controls: Set<SystemMediaControl>.unmodifiable(supportedControls),
      degraded: degraded,
      bindingGeneration: bindingGeneration,
    );
  }

  const SystemMediaPlaybackState._({
    required this.status,
    required this.controls,
    required this.degraded,
    required this.bindingGeneration,
  });

  /// 运输状态。
  final SystemMediaPlaybackStatus status;

  /// 系统应展示的控制集合；只可能包含 play/pause。
  final Set<SystemMediaControl> controls;

  /// 是否存在轨道失败但仍有健康可听轨道。
  final bool degraded;

  /// 产生此状态的系统媒体绑定 generation。
  final int? bindingGeneration;

  /// 是否仍有至少一条轨道在播放或保持播放请求。
  bool get isPlaying => status == SystemMediaPlaybackStatus.playing;

  /// 是否处于可恢复的暂停状态。
  bool get isPaused => status == SystemMediaPlaybackStatus.paused;

  /// 与 media-session 术语兼容的控制别名。
  Set<SystemMediaControl> get availableControls => controls;

  /// 创建常见的播放状态；播放时只暴露 pause。
  factory SystemMediaPlaybackState.playing({
    bool degraded = false,
    int? bindingGeneration,
  }) {
    return SystemMediaPlaybackState(
      status: SystemMediaPlaybackStatus.playing,
      controls: const <SystemMediaControl>{SystemMediaControl.pause},
      degraded: degraded,
      bindingGeneration: bindingGeneration,
    );
  }

  /// 创建常见的暂停状态；暂停时只暴露 play。
  factory SystemMediaPlaybackState.paused({int? bindingGeneration}) {
    return SystemMediaPlaybackState(
      status: SystemMediaPlaybackStatus.paused,
      controls: const <SystemMediaControl>{SystemMediaControl.play},
      bindingGeneration: bindingGeneration,
    );
  }

  /// 创建没有活动媒体项的状态。
  factory SystemMediaPlaybackState.idle({int? bindingGeneration}) {
    return SystemMediaPlaybackState(
      status: SystemMediaPlaybackStatus.idle,
      bindingGeneration: bindingGeneration,
    );
  }

  /// 创建显式停止状态；停止状态不发布远程控制。
  factory SystemMediaPlaybackState.stopped({int? bindingGeneration}) {
    return SystemMediaPlaybackState(
      status: SystemMediaPlaybackStatus.stopped,
      bindingGeneration: bindingGeneration,
    );
  }

  /// 复制状态并替换局部字段。
  SystemMediaPlaybackState copyWith({
    SystemMediaPlaybackStatus? status,
    Iterable<SystemMediaControl>? controls,
    bool? degraded,
    int? bindingGeneration,
  }) {
    return SystemMediaPlaybackState(
      status: status ?? this.status,
      controls: controls ?? this.controls,
      degraded: degraded ?? this.degraded,
      bindingGeneration: bindingGeneration ?? this.bindingGeneration,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is SystemMediaPlaybackState &&
        other.status == status &&
        other.controls.length == controls.length &&
        other.controls.containsAll(controls) &&
        other.degraded == degraded &&
        other.bindingGeneration == bindingGeneration;
  }

  @override
  int get hashCode => Object.hash(
    status,
    Object.hashAll(controls),
    degraded,
    bindingGeneration,
  );

  @override
  String toString() {
    return 'SystemMediaPlaybackState(status: $status, controls: $controls, '
        'degraded: $degraded, bindingGeneration: $bindingGeneration)';
  }
}

/// 一个项目级媒体元数据和聚合状态的发布单元。
final class ProjectMediaSessionSnapshot {
  /// 创建项目级媒体会话快照。
  const ProjectMediaSessionSnapshot({
    required this.metadata,
    required this.playbackState,
    this.bindingGeneration,
  });

  /// 项目级媒体元数据。
  final ProjectMediaMetadata metadata;

  /// 项目级聚合播放状态。
  final SystemMediaPlaybackState playbackState;

  /// 可选的绑定 generation，用于拒绝陈旧发布。
  final int? bindingGeneration;

  /// 与状态命名兼容的简短别名。
  SystemMediaPlaybackState get state => playbackState;

  /// 与媒体 API 命名兼容的元数据别名。
  ProjectMediaMetadata get mediaMetadata => metadata;

  @override
  bool operator ==(Object other) {
    return other is ProjectMediaSessionSnapshot &&
        other.metadata == metadata &&
        other.playbackState == playbackState &&
        other.bindingGeneration == bindingGeneration;
  }

  @override
  int get hashCode => Object.hash(metadata, playbackState, bindingGeneration);
}

bool _isSupportedSystemControl(SystemMediaControl control) {
  return control == SystemMediaControl.play ||
      control == SystemMediaControl.pause;
}

String _requireNonEmpty(String value, String fieldName) {
  final normalized = value.trim();
  if (normalized.isEmpty) {
    throw ArgumentError.value(value, fieldName, '$fieldName 不能为空');
  }
  return normalized;
}

// 常用命名别名保持契约语义一致，仍然指向同一个不可变类型。
typedef SystemMediaMetadata = ProjectMediaMetadata;
typedef SystemMediaState = SystemMediaPlaybackState;
typedef SystemMediaSnapshot = ProjectMediaSessionSnapshot;
