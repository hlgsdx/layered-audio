import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:layered_audio/app/theme/app_spacing.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/application/track_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/master_control_dock.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/overflow_filename_text.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/player_header.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/player_shell.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/project_status_bar.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/track_card.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/track_number_badge.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/track_progress_control.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/track_transport_controls.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/track_volume_control.dart';

/// 当前项目播放器的界面组合。播放与会话所有权仍由注入的
/// [MixSessionController] 持有；页面只管理临时文件名激活和界面回调。
final class CurrentProjectPlayerPage extends StatefulWidget {
  const CurrentProjectPlayerPage({
    required this.session,
    required this.project,
    required this.tracks,
    this.capabilities = PlatformCapabilities.native,
    this.assets = const <MediaAssetId, MediaAsset>{},
    this.onSettingsPressed,
    this.onRenameProject,
    this.onImport,
    this.onRemoveTrack,
    this.onReloadTrack,
    this.onKeepTrackPaused,
    this.onReorderTracks,
    this.onCleanupUnusedMedia,
    this.onBuildRegion,
    super.key,
  });

  /// 当前项目运行时会话，不由页面创建或释放。
  final MixSessionController session;

  /// 页面标题和项目菜单使用的项目快照。
  final MixProject project;

  /// 当前展示顺序的持久化轨道列表。
  final List<ProjectTrack> tracks;

  /// 控制能力提示和导入入口可见性的能力快照。
  final PlatformCapabilities capabilities;

  /// 按资产身份查找托管文件元数据，避免页面读取文件系统。
  final Map<MediaAssetId, MediaAsset> assets;
  final VoidCallback? onSettingsPressed;
  final Future<void> Function(String title)? onRenameProject;
  final Future<void> Function()? onImport;
  final Future<void> Function(ProjectTrack track)? onRemoveTrack;
  final Future<void> Function(ProjectTrack track)? onReloadTrack;
  final Future<void> Function(ProjectTrack track)? onKeepTrackPaused;
  final Future<void> Function(List<ProjectTrack> tracks)? onReorderTracks;
  final Future<void> Function()? onCleanupUnusedMedia;
  final void Function(String region)? onBuildRegion;

  @override
  State<CurrentProjectPlayerPage> createState() =>
      _CurrentProjectPlayerPageState();
}

final class _CurrentProjectPlayerPageState
    extends State<CurrentProjectPlayerPage> {
  /// 共享给所有轨道卡片的文件名溢出协调器，统一管理测量和滚动资源。
  final OverflowFilenameCoordinator _filenameCoordinator =
      OverflowFilenameCoordinator();

  @override
  void dispose() {
    _filenameCoordinator.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    widget.onBuildRegion?.call('page');
    return PlayerShell(
      key: const ValueKey<String>('current-project-player-page'),
      header: PlayerHeader(
        projectTitle: widget.project.title,
        onMenuPressed: () => _showProjectMenu(context),
        onSettingsPressed: widget.onSettingsPressed,
        onBuildRegion: widget.onBuildRegion,
      ),
      statusBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _ProjectStatusRegion(
            session: widget.session,
            trackCount: widget.tracks.length,
            onImport: widget.onImport,
            onBuildRegion: widget.onBuildRegion,
          ),
          ProjectCapabilityNotice(
            durableManagedImport: widget.capabilities.durableManagedImport,
            sessionOnlyFilePlayback:
                widget.capabilities.sessionOnlyFilePlayback,
          ),
        ],
      ),
      trackList: _ReorderableTrackList(
        session: widget.session,
        tracks: widget.tracks,
        assets: widget.assets,
        filenameCoordinator: _filenameCoordinator,
        onRemoveTrack: widget.onRemoveTrack,
        onReloadTrack: widget.onReloadTrack,
        onKeepTrackPaused: widget.onKeepTrackPaused,
        onReorderTracks: widget.onReorderTracks,
        onBuildRegion: widget.onBuildRegion,
      ),
      masterControlDock: MasterControlDock(
        session: widget.session,
        onBuildRegion: widget.onBuildRegion,
      ),
    );
  }

  Future<void> _showProjectMenu(BuildContext context) async {
    final action = await showDialog<_ProjectAction>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('项目操作'),
        children: <Widget>[
          if (widget.onRenameProject != null)
            SimpleDialogOption(
              key: const ValueKey<String>('rename-current-project'),
              onPressed: () => Navigator.of(context).pop(_ProjectAction.rename),
              child: const Text('重命名当前项目'),
            ),
          if (widget.onCleanupUnusedMedia != null)
            SimpleDialogOption(
              key: const ValueKey<String>('cleanup-unused-media'),
              onPressed: () =>
                  Navigator.of(context).pop(_ProjectAction.cleanup),
              child: const Text('清理未使用媒体'),
            ),
          SimpleDialogOption(
            key: const ValueKey<String>('aggregate-stop'),
            onPressed: () => Navigator.of(context).pop(_ProjectAction.stop),
            child: const Text('停止全部轨道'),
          ),
        ],
      ),
    );
    if (!context.mounted) {
      return;
    }
    switch (action) {
      case _ProjectAction.rename:
        await _showRenameDialog(context);
      case _ProjectAction.cleanup:
        await widget.onCleanupUnusedMedia?.call();
      case _ProjectAction.stop:
        await widget.session.stopAll();
      case null:
        break;
    }
  }

  Future<void> _showRenameDialog(BuildContext context) async {
    final controller = TextEditingController(text: widget.project.title);
    final title = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('重命名当前项目'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: '项目名称'),
          onSubmitted: (value) => Navigator.of(context).pop(value),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    if (!mounted || title == null || title.trim().isEmpty) {
      return;
    }
    await widget.onRenameProject?.call(title.trim());
  }
}

enum _ProjectAction { rename, cleanup, stop }

/// 只订阅聚合播放数量的状态区域，避免状态栏随单轨位置事件重建。
final class _ProjectStatusRegion extends StatefulWidget {
  const _ProjectStatusRegion({
    required this.session,
    required this.trackCount,
    this.onImport,
    this.onBuildRegion,
  });

  /// 用于读取聚合播放数量的会话控制器。
  final MixSessionController session;

  /// 展示在状态栏中的项目轨道数量。
  final int trackCount;

  /// 可选的导入动作；平台不支持时为 null。
  final Future<void> Function()? onImport;

  /// 调试和测试使用的区域构建回调。
  final void Function(String region)? onBuildRegion;

  @override
  State<_ProjectStatusRegion> createState() => _ProjectStatusRegionState();
}

final class _ProjectStatusRegionState extends State<_ProjectStatusRegion> {
  late int _playingCount;
  StreamSubscription<int>? _subscription;

  @override
  void initState() {
    super.initState();
    _playingCount = widget.session.state.playingCount;
    _connect();
  }

  @override
  void didUpdateWidget(covariant _ProjectStatusRegion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      _disconnect();
      _playingCount = widget.session.state.playingCount;
      _connect();
    }
  }

  void _connect() {
    _subscription = widget.session.states
        .map((state) => state.playingCount)
        .distinct()
        .listen((next) {
          if (!mounted || next == _playingCount) {
            return;
          }
          setState(() => _playingCount = next);
        });
  }

  void _disconnect() {
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
  }

  @override
  void dispose() {
    _disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ProjectStatusBar(
      trackCount: widget.trackCount,
      playingCount: _playingCount,
      onImport: widget.onImport,
      onBuildRegion: widget.onBuildRegion,
    );
  }
}

/// 页面唯一的滚动区域。它只协调界面层的文件名滚动，session/player 的释放
/// 仍由更下层负责。
final class _ReorderableTrackList extends StatefulWidget {
  const _ReorderableTrackList({
    required this.session,
    required this.tracks,
    required this.assets,
    required this.filenameCoordinator,
    this.onRemoveTrack,
    this.onReorderTracks,
    this.onReloadTrack,
    this.onKeepTrackPaused,
    this.onBuildRegion,
  });

  final MixSessionController session;
  final List<ProjectTrack> tracks;
  final Map<MediaAssetId, MediaAsset> assets;
  final OverflowFilenameCoordinator filenameCoordinator;
  final Future<void> Function(ProjectTrack track)? onRemoveTrack;
  final Future<void> Function(List<ProjectTrack> tracks)? onReorderTracks;
  final Future<void> Function(ProjectTrack track)? onReloadTrack;
  final Future<void> Function(ProjectTrack track)? onKeepTrackPaused;
  final void Function(String region)? onBuildRegion;

  @override
  State<_ReorderableTrackList> createState() => _ReorderableTrackListState();
}

final class _ReorderableTrackListState extends State<_ReorderableTrackList> {
  late List<ProjectTrack> _tracks = List<ProjectTrack>.of(widget.tracks);

  @override
  void didUpdateWidget(covariant _ReorderableTrackList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tracks != widget.tracks) {
      _tracks = List<ProjectTrack>.of(widget.tracks);
      final activeId = widget.filenameCoordinator.activeId;
      if (activeId != null && !_tracks.any((track) => track.id == activeId)) {
        widget.filenameCoordinator.clear();
      }
    }
  }

  @override
  void dispose() {
    widget.filenameCoordinator.setListScrolling(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_tracks.isEmpty) {
      return const Center(child: Text('还没有轨道，导入本地音频开始混音。'));
    }
    final list = widget.onReorderTracks == null
        ? ListView.builder(
            padding: _listPadding,
            itemCount: _tracks.length,
            itemBuilder: _buildItem,
          )
        : ReorderableListView.builder(
            padding: _listPadding,
            buildDefaultDragHandles: false,
            itemCount: _tracks.length,
            onReorder: _reorder,
            itemBuilder: _buildItem,
          );
    return NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: list,
    );
  }

  static const EdgeInsets _listPadding = EdgeInsets.fromLTRB(
    AppSpacing.pageHorizontal,
    AppSpacing.xSmall,
    AppSpacing.pageHorizontal,
    AppSpacing.xxLarge,
  );

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification ||
        notification is ScrollUpdateNotification ||
        notification is OverscrollNotification) {
      widget.filenameCoordinator.setListScrolling(true);
    } else if (notification is ScrollEndNotification ||
        notification is UserScrollNotification &&
            notification.direction == ScrollDirection.idle) {
      widget.filenameCoordinator.setListScrolling(false);
    }
    return false;
  }

  void _reorder(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) {
        newIndex -= 1;
      }
      final moved = _tracks.removeAt(oldIndex);
      _tracks.insert(newIndex, moved);
    });
    unawaited(
      widget.onReorderTracks!(List<ProjectTrack>.unmodifiable(_tracks)),
    );
  }

  Widget _buildItem(BuildContext context, int index) {
    final track = _tracks[index];
    return Padding(
      key: ValueKey<ProjectTrackId>(track.id),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.small),
      child: _ProjectTrackCard(
        session: widget.session,
        track: track,
        asset: widget.assets[track.mediaAssetId],
        filenameCoordinator: widget.filenameCoordinator,
        reorderIndex: widget.onReorderTracks == null ? null : index,
        onMoveUp: widget.onReorderTracks == null || index == 0
            ? null
            : () => _moveTrack(index, -1),
        onMoveDown:
            widget.onReorderTracks == null || index == _tracks.length - 1
            ? null
            : () => _moveTrack(index, 1),
        onReload: widget.onReloadTrack == null
            ? null
            : () => widget.onReloadTrack!(track),
        onKeepPaused: widget.onKeepTrackPaused == null
            ? null
            : () => widget.onKeepTrackPaused!(track),
        onBuildRegion: widget.onBuildRegion,
        onRemove: () async {
          setState(() => _tracks.removeWhere((item) => item.id == track.id));
          if (widget.filenameCoordinator.activeId == track.id) {
            widget.filenameCoordinator.clear();
          }
          if (widget.onRemoveTrack != null) {
            await widget.onRemoveTrack!(track);
          } else {
            await widget.session.removeTrack(track.id);
          }
        },
      ),
    );
  }

  Future<void> _moveTrack(int oldIndex, int delta) async {
    final newIndex = oldIndex + delta;
    if (newIndex < 0 || newIndex >= _tracks.length) {
      return;
    }
    setState(() {
      final moved = _tracks.removeAt(oldIndex);
      _tracks.insert(newIndex, moved);
    });
    await widget.onReorderTracks!(List<ProjectTrack>.unmodifiable(_tracks));
  }
}

/// 卡片只将编号徽章和错误身份绑定到粗粒度轨道状态；内部提供的进度、传输
/// 和音量控件分别订阅各自的状态流。
/// 轨道卡片的页面级绑定；静态身份与高频控制区域使用不同订阅节奏。
final class _ProjectTrackCard extends StatefulWidget {
  const _ProjectTrackCard({
    required this.session,
    required this.track,
    required this.asset,
    required this.filenameCoordinator,
    required this.onRemove,
    this.reorderIndex,
    this.onMoveUp,
    this.onMoveDown,
    this.onReload,
    this.onKeepPaused,
    this.onBuildRegion,
  });

  final MixSessionController session;
  final ProjectTrack track;
  final MediaAsset? asset;
  final OverflowFilenameCoordinator filenameCoordinator;
  final Future<void> Function() onRemove;
  final int? reorderIndex;
  final Future<void> Function()? onMoveUp;
  final Future<void> Function()? onMoveDown;
  final Future<void> Function()? onReload;
  final Future<void> Function()? onKeepPaused;
  final void Function(String region)? onBuildRegion;

  @override
  State<_ProjectTrackCard> createState() => _ProjectTrackCardState();
}

final class _ProjectTrackCardState extends State<_ProjectTrackCard> {
  late TrackControllerState _state;
  StreamSubscription<TrackControllerState>? _subscription;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(covariant _ProjectTrackCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session ||
        oldWidget.track.id != widget.track.id) {
      _disconnect();
      _connect();
    }
  }

  void _connect() {
    _state = widget.session.trackState(widget.track.id);
    _subscription = widget.session.trackStates(widget.track.id).listen((next) {
      if (_cardIdentityChanged(_state, next) && mounted) {
        setState(() => _state = next);
      } else {
        _state = next;
      }
    });
  }

  void _disconnect() {
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
  }

  @override
  void dispose() {
    _disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    widget.onBuildRegion?.call('track-static:${widget.track.id.value}');
    final filename = widget.asset?.originalName ?? '媒体资产缺失';
    return TrackCard(
      trackId: widget.track.id.value,
      order: widget.track.order,
      originalFilename: filename,
      visualState: _visualState(_state),
      filename: OverflowFilenameText(
        key: ValueKey<String>('track-filename-${widget.track.id.value}'),
        filename: filename,
        trackId: widget.track.id,
        coordinator: widget.filenameCoordinator,
        style: Theme.of(context).textTheme.titleMedium,
        onMotionStarted: () => widget.onBuildRegion?.call(
          'filename-motion:${widget.track.id.value}',
        ),
      ),
      progress: TrackProgressControl(
        session: widget.session,
        trackId: widget.track.id,
        onBuildRegion: widget.onBuildRegion,
      ),
      transport: TrackTransportControls(
        session: widget.session,
        trackId: widget.track.id,
        onRetry: widget.onReload,
        onBuildRegion: widget.onBuildRegion,
      ),
      volume: TrackVolumeControl(
        session: widget.session,
        trackId: widget.track.id,
        onBuildRegion: widget.onBuildRegion,
      ),
      onReload: widget.onReload,
      onRemove: widget.onRemove,
      onKeepPaused: widget.onKeepPaused,
      onShowDiagnostics: () => _showDiagnostics(context),
      reorderIndex: widget.reorderIndex,
      onMoveUp: widget.onMoveUp,
      onMoveDown: widget.onMoveDown,
      onBuildRegion: widget.onBuildRegion,
    );
  }

  Future<void> _showDiagnostics(BuildContext context) async {
    final failure = widget.session.trackState(widget.track.id).snapshot.failure;
    final details = failure == null
        ? '当前轨道没有诊断信息。'
        : failure.diagnosticMetadata.entries
              .map((entry) => '${entry.key}: ${entry.value}')
              .join('\n');
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('轨道诊断'),
        content: SelectableText(details.isEmpty ? '没有额外诊断信息。' : details),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }
}

bool _cardIdentityChanged(
  TrackControllerState previous,
  TrackControllerState next,
) {
  return previous.snapshot.phase != next.snapshot.phase ||
      previous.snapshot.playRequested != next.snapshot.playRequested ||
      previous.snapshot.failure?.code != next.snapshot.failure?.code;
}

TrackCardVisualState _visualState(TrackControllerState state) {
  final phase = state.snapshot.phase;
  if (phase == TrackPlaybackPhase.failed) {
    return TrackCardVisualState.failed;
  }
  if (phase == TrackPlaybackPhase.disposed ||
      phase == TrackPlaybackPhase.idle) {
    return TrackCardVisualState.disabled;
  }
  return state.snapshot.countsAsPlaying
      ? TrackCardVisualState.playing
      : TrackCardVisualState.normal;
}
