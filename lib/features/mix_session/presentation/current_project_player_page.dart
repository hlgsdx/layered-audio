import 'dart:async';

import 'package:flutter/material.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/application/track_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';

/// 当前项目播放器页面的依赖；项目浏览、持久化和导入由调用方应用服务提供。
final class CurrentProjectPlayerPage extends StatelessWidget {
  const CurrentProjectPlayerPage({
    required this.session,
    required this.project,
    required this.tracks,
    this.capabilities = PlatformCapabilities.native,
    this.assets = const <MediaAssetId, MediaAsset>{},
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

  final MixSessionController session;
  final MixProject project;
  final List<ProjectTrack> tracks;
  final PlatformCapabilities capabilities;
  final Map<MediaAssetId, MediaAsset> assets;
  final Future<void> Function(String title)? onRenameProject;
  final Future<void> Function()? onImport;
  final Future<void> Function(ProjectTrack track)? onRemoveTrack;
  final Future<void> Function(ProjectTrack track)? onReloadTrack;
  final Future<void> Function(ProjectTrack track)? onKeepTrackPaused;
  final Future<void> Function(List<ProjectTrack> tracks)? onReorderTracks;
  final Future<void> Function()? onCleanupUnusedMedia;
  final void Function(String region)? onBuildRegion;

  @override
  Widget build(BuildContext context) {
    onBuildRegion?.call('page');
    return Scaffold(
      key: const ValueKey<String>('current-project-player-page'),
      appBar: AppBar(
        title: Text(project.title),
        actions: <Widget>[
          IconButton(
            key: const ValueKey<String>('rename-current-project'),
            onPressed: onRenameProject == null
                ? null
                : () => _showRenameDialog(context),
            tooltip: '重命名当前项目',
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            key: const ValueKey<String>('cleanup-unused-media'),
            onPressed: onCleanupUnusedMedia == null
                ? null
                : () => unawaited(onCleanupUnusedMedia!()),
            tooltip: '清理未使用媒体',
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final desktop = constraints.maxWidth >= 840;
          final content = _PlayerContent(
            session: session,
            project: project,
            tracks: tracks,
            capabilities: capabilities,
            assets: assets,
            onImport: onImport,
            onRemoveTrack: onRemoveTrack,
            onReloadTrack: onReloadTrack,
            onKeepTrackPaused: onKeepTrackPaused,
            onReorderTracks: onReorderTracks,
            onBuildRegion: onBuildRegion,
          );
          if (!desktop) {
            return SizedBox.expand(child: content);
          }
          return SizedBox.expand(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SizedBox(
                  width: 220,
                  child: _DesktopSidebar(onImport: onImport),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: content),
              ],
            ),
          );
        },
      ),
      bottomNavigationBar: _AggregateControlBar(
        session: session,
        onBuildRegion: onBuildRegion,
      ),
    );
  }

  Future<void> _showRenameDialog(BuildContext context) async {
    final controller = TextEditingController(text: project.title);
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
    if (title != null && title.trim().isNotEmpty) {
      await onRenameProject?.call(title.trim());
    }
  }
}

/// 项目标题、导入入口和有序轨道区域组成的主内容。
final class _PlayerContent extends StatelessWidget {
  const _PlayerContent({
    required this.session,
    required this.project,
    required this.tracks,
    required this.capabilities,
    required this.assets,
    this.onImport,
    this.onRemoveTrack,
    this.onReorderTracks,
    this.onReloadTrack,
    this.onKeepTrackPaused,
    this.onBuildRegion,
  });

  final MixSessionController session;
  final MixProject project;
  final List<ProjectTrack> tracks;
  final PlatformCapabilities capabilities;
  final Map<MediaAssetId, MediaAsset> assets;
  final Future<void> Function()? onImport;
  final Future<void> Function(ProjectTrack track)? onRemoveTrack;
  final Future<void> Function(ProjectTrack track)? onReloadTrack;
  final Future<void> Function(ProjectTrack track)? onKeepTrackPaused;
  final Future<void> Function(List<ProjectTrack> tracks)? onReorderTracks;
  final void Function(String region)? onBuildRegion;

  @override
  Widget build(BuildContext context) {
    onBuildRegion?.call('header');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '当前项目 · ${tracks.length} 条轨道',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              FilledButton.icon(
                key: const ValueKey<String>('import-audio'),
                onPressed: onImport == null ? null : () => onImport!(),
                icon: const Icon(Icons.library_add_outlined),
                label: const Text('导入音频'),
              ),
            ],
          ),
        ),
        if (!capabilities.durableManagedImport)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              capabilities.sessionOnlyFilePlayback
                  ? 'Web 实验模式：本地播放仅限当前会话，不保证重启后恢复。'
                  : '当前平台暂不支持托管本地音频导入。',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        Expanded(
          child: _ReorderableTrackList(
            session: session,
            tracks: tracks,
            assets: assets,
            onRemoveTrack: onRemoveTrack,
            onReloadTrack: onReloadTrack,
            onKeepTrackPaused: onKeepTrackPaused,
            onReorderTracks: onReorderTracks,
            onBuildRegion: onBuildRegion,
          ),
        ),
      ],
    );
  }
}

/// 通过可访问的 ReorderableListView 保持轨道顺序，页面不限制轨道数量。
final class _ReorderableTrackList extends StatefulWidget {
  const _ReorderableTrackList({
    required this.session,
    required this.tracks,
    required this.assets,
    this.onRemoveTrack,
    this.onReorderTracks,
    this.onReloadTrack,
    this.onKeepTrackPaused,
    this.onBuildRegion,
  });

  final MixSessionController session;
  final List<ProjectTrack> tracks;
  final Map<MediaAssetId, MediaAsset> assets;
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
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_tracks.isEmpty) {
      return const Center(child: Text('还没有轨道，导入本地音频开始混音。'));
    }
    if (widget.onReorderTracks == null) {
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        itemCount: _tracks.length,
        itemBuilder: _buildItem,
      );
    }
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      buildDefaultDragHandles: false,
      itemCount: _tracks.length,
      onReorder: (oldIndex, newIndex) {
        setState(() {
          if (newIndex > oldIndex) {
            newIndex -= 1;
          }
          final moved = _tracks.removeAt(oldIndex);
          _tracks.insert(newIndex, moved);
        });
        unawaited(
          widget.onReorderTracks?.call(
            List<ProjectTrack>.unmodifiable(_tracks),
          ),
        );
      },
      itemBuilder: _buildItem,
    );
  }

  Widget _buildItem(BuildContext context, int index) {
    final track = _tracks[index];
    return Row(
      key: ValueKey<ProjectTrackId>(track.id),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: _TrackCard(
              session: widget.session,
              track: track,
              asset: widget.assets[track.mediaAssetId],
              onReload: widget.onReloadTrack == null
                  ? null
                  : () => widget.onReloadTrack!(track),
              onKeepPaused: widget.onKeepTrackPaused == null
                  ? null
                  : () => widget.onKeepTrackPaused!(track),
              onBuildRegion: widget.onBuildRegion,
              onRemove: () async {
                setState(
                  () => _tracks.removeWhere((item) => item.id == track.id),
                );
                if (widget.onRemoveTrack != null) {
                  await widget.onRemoveTrack!(track);
                } else {
                  await widget.session.removeTrack(track.id);
                }
              },
            ),
          ),
        ),
        Semantics(
          container: true,
          label: '重新排序 ${track.title}',
          button: true,
          child: ExcludeSemantics(
            child: ReorderableDragStartListener(
              key: ValueKey<String>('reorder-${track.id.value}'),
              index: index,
              child: const Padding(
                padding: EdgeInsets.only(top: 18, left: 4),
                child: Icon(Icons.drag_handle),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 单轨卡片只监听自己的 TrackController 状态，高频位置不会刷新页面其他区域。
final class _TrackCard extends StatelessWidget {
  const _TrackCard({
    required this.session,
    required this.track,
    required this.asset,
    required this.onRemove,
    this.onReload,
    this.onKeepPaused,
    this.onBuildRegion,
  });

  final MixSessionController session;
  final ProjectTrack track;
  final MediaAsset? asset;
  final Future<void> Function() onRemove;
  final Future<void> Function()? onReload;
  final Future<void> Function()? onKeepPaused;
  final void Function(String region)? onBuildRegion;

  @override
  Widget build(BuildContext context) {
    return _TrackCardBody(
      session: session,
      track: track,
      asset: asset,
      onRemove: onRemove,
      onReload: onReload,
      onKeepPaused: onKeepPaused,
      onBuildRegion: onBuildRegion,
    );
  }
}

/// 卡片的拖动值保存在本地，后端位置采样期间滑块不会跳回旧值。
final class _TrackCardBody extends StatefulWidget {
  const _TrackCardBody({
    required this.session,
    required this.track,
    required this.asset,
    required this.onRemove,
    this.onReload,
    this.onKeepPaused,
    this.onBuildRegion,
  });

  final MixSessionController session;
  final ProjectTrack track;
  final MediaAsset? asset;
  final Future<void> Function() onRemove;
  final Future<void> Function()? onReload;
  final Future<void> Function()? onKeepPaused;
  final void Function(String region)? onBuildRegion;

  @override
  State<_TrackCardBody> createState() => _TrackCardBodyState();
}

final class _TrackCardBodyState extends State<_TrackCardBody> {
  late TrackControllerState _controlState;
  late StreamSubscription<TrackControllerState> _subscription;

  @override
  void initState() {
    super.initState();
    _controlState = widget.session.trackState(widget.track.id);
    _subscription = widget.session
        .trackStates(widget.track.id)
        .listen(_handleState);
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }

  void _handleState(TrackControllerState state) {
    if (mounted && _trackControlStateChanged(_controlState, state)) {
      setState(() => _controlState = state);
    }
  }

  @override
  Widget build(BuildContext context) {
    widget.onBuildRegion?.call('track-static:${widget.track.id.value}');
    final snapshot = _controlState.snapshot;
    final isPlaying = snapshot.countsAsPlaying;
    final actionLabel = snapshot.phase == TrackPlaybackPhase.completed
        ? '从头重播'
        : isPlaying
        ? '暂停'
        : '播放';

    return Card(
      key: ValueKey<String>('track-card-${widget.track.id.value}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                CircleAvatar(
                  radius: 17,
                  child: Text('${widget.track.order + 1}'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        widget.asset?.extension.toUpperCase() ?? '本地音频',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Semantics(
                  key: ValueKey<String>('track-play-${widget.track.id.value}'),
                  container: true,
                  label: actionLabel,
                  button: true,
                  child: IconButton(
                    onPressed: () => unawaited(onPlayPause()),
                    tooltip: actionLabel,
                    icon: Icon(
                      snapshot.phase == TrackPlaybackPhase.completed
                          ? Icons.replay
                          : isPlaying
                          ? Icons.pause
                          : Icons.play_arrow,
                    ),
                  ),
                ),
                Semantics(
                  container: true,
                  label: '轨道操作',
                  button: true,
                  child: PopupMenuButton<String>(
                    key: ValueKey<String>(
                      'track-menu-${widget.track.id.value}',
                    ),
                    tooltip: '轨道操作',
                    onSelected: (value) {
                      if (value == 'remove') {
                        unawaited(widget.onRemove());
                      }
                      if (value == 'reload' && widget.onReload != null) {
                        unawaited(widget.onReload!());
                      }
                      if (value == 'keep-paused' &&
                          widget.onKeepPaused != null) {
                        unawaited(widget.onKeepPaused!());
                      }
                    },
                    itemBuilder: (context) => <PopupMenuEntry<String>>[
                      if (widget.onReload != null)
                        PopupMenuItem<String>(
                          key: ValueKey<String>(
                            'track-reload-${widget.track.id.value}',
                          ),
                          value: 'reload',
                          child: Text('重新加载'),
                        ),
                      if (widget.onKeepPaused != null)
                        PopupMenuItem<String>(
                          key: ValueKey<String>(
                            'track-keep-paused-${widget.track.id.value}',
                          ),
                          value: 'keep-paused',
                          child: Text('中断后保持暂停'),
                        ),
                      PopupMenuItem<String>(
                        key: ValueKey<String>(
                          'track-remove-${widget.track.id.value}',
                        ),
                        value: 'remove',
                        child: Text('移除轨道'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _TrackProgress(
              session: widget.session,
              track: widget.track,
              onBuildRegion: widget.onBuildRegion,
            ),
            Row(
              children: <Widget>[
                Semantics(
                  key: ValueKey<String>('track-mute-${widget.track.id.value}'),
                  container: true,
                  label: _controlState.muted ? '取消静音' : '静音',
                  button: true,
                  child: IconButton(
                    onPressed: () => unawaited(
                      widget.session.setTrackMuted(
                        widget.track.id,
                        !_controlState.muted,
                      ),
                    ),
                    tooltip: _controlState.muted ? '取消静音' : '静音',
                    icon: Icon(
                      _controlState.muted ? Icons.volume_off : Icons.volume_up,
                    ),
                  ),
                ),
                Expanded(
                  child: Slider(
                    key: ValueKey<String>(
                      'track-volume-${widget.track.id.value}',
                    ),
                    min: 0,
                    max: 1,
                    value: _controlState.trackVolume.value,
                    label: '轨道音量',
                    onChanged: (value) => unawaited(
                      widget.session.setTrackVolume(
                        widget.track.id,
                        Volume(value),
                      ),
                    ),
                  ),
                ),
                Text(_phaseLabel(snapshot.phase)),
              ],
            ),
            if (snapshot.failure != null)
              _FailureTreatment(failure: snapshot.failure!),
          ],
        ),
      ),
    );
  }

  Future<void> onPlayPause() async {
    if (_controlState.snapshot.countsAsPlaying) {
      await widget.session.pauseTrack(widget.track.id);
    } else {
      await widget.session.playTrack(widget.track.id);
    }
  }
}

/// 位置和拖动预览是独立的高频区域，避免重建卡片标题、菜单和静态控制。
final class _TrackProgress extends StatefulWidget {
  const _TrackProgress({
    required this.session,
    required this.track,
    this.onBuildRegion,
  });

  final MixSessionController session;
  final ProjectTrack track;
  final void Function(String region)? onBuildRegion;

  @override
  State<_TrackProgress> createState() => _TrackProgressState();
}

final class _TrackProgressState extends State<_TrackProgress> {
  static const samplePeriod = Duration(milliseconds: 250);

  late TrackControllerState _sampledState = widget.session.trackState(
    widget.track.id,
  );
  late StreamSubscription<TrackControllerState> _subscription;
  TrackControllerState? _latestState;
  Timer? _sampleTimer;
  double? _dragMilliseconds;

  @override
  void initState() {
    super.initState();
    _subscription = widget.session.trackStates(widget.track.id).listen((state) {
      _latestState = state;
    });
    _sampleTimer = Timer.periodic(samplePeriod, (_) {
      final latest = _latestState;
      if (latest != null && mounted) {
        setState(() => _sampledState = latest);
      }
    });
  }

  @override
  void dispose() {
    _sampleTimer?.cancel();
    unawaited(_subscription.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    widget.onBuildRegion?.call('progress:${widget.track.id.value}');
    final snapshot = _sampledState.snapshot;
    final duration = snapshot.duration;
    final position = _dragMilliseconds == null
        ? snapshot.position
        : Duration(milliseconds: _dragMilliseconds!.round());
    final canSeek = duration != null && duration.inMilliseconds > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (canSeek)
          Slider(
            key: ValueKey<String>('track-seek-${widget.track.id.value}'),
            min: 0,
            max: duration.inMilliseconds.toDouble(),
            value: position.inMilliseconds
                .clamp(0, duration.inMilliseconds)
                .toDouble(),
            label: _formatDuration(position),
            onChanged: (value) => setState(() => _dragMilliseconds = value),
            onChangeEnd: (value) {
              setState(() => _dragMilliseconds = null);
              unawaited(
                widget.session.seekTrack(
                  widget.track.id,
                  Duration(milliseconds: value.round()),
                ),
              );
            },
          )
        else
          const LinearProgressIndicator(),
        Row(
          children: <Widget>[
            Text(_formatDuration(position)),
            const Spacer(),
            Text(duration == null ? '时长未知' : _formatDuration(duration)),
          ],
        ),
      ],
    );
  }
}

/// 结构化失败默认展示用户消息，诊断字段通过展开入口保留。
final class _FailureTreatment extends StatelessWidget {
  const _FailureTreatment({required this.failure});

  final ApplicationFailure failure;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      leading: const Icon(Icons.error_outline),
      title: Text(failure.userMessage),
      children: <Widget>[
        Align(
          alignment: Alignment.centerLeft,
          child: SelectableText(
            failure.diagnosticMetadata.entries
                .map((entry) => '${entry.key}: ${entry.value}')
                .join('\n'),
          ),
        ),
      ],
    );
  }
}

/// 聚合控制条只显示数量、master 音量和混音运输命令，不制造全局时间轴。
final class _AggregateControlBar extends StatelessWidget {
  const _AggregateControlBar({required this.session, this.onBuildRegion});

  final MixSessionController session;
  final void Function(String region)? onBuildRegion;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<MixSessionState>(
      stream: session.states,
      initialData: session.state,
      builder: (context, snapshot) {
        onBuildRegion?.call('aggregate');
        final state = snapshot.data ?? session.state;
        final playing =
            state.masterPlaybackState == MasterPlaybackState.playing ||
            state.masterPlaybackState == MasterPlaybackState.mixed;
        return Material(
          elevation: 8,
          color: Theme.of(context).colorScheme.surfaceContainer,
          child: SizedBox(
            height: 88,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: Row(
                  children: <Widget>[
                    IconButton(
                      key: const ValueKey<String>('aggregate-play-pause'),
                      onPressed: () => unawaited(
                        playing ? session.pauseAll() : session.playAll(),
                      ),
                      tooltip: playing ? '暂停全部轨道' : '播放全部轨道',
                      icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                    ),
                    IconButton(
                      key: const ValueKey<String>('aggregate-stop'),
                      onPressed: () => unawaited(session.stopAll()),
                      tooltip: '停止全部轨道',
                      icon: const Icon(Icons.stop),
                    ),
                    Text('播放中 ${state.playingCount}'),
                    const SizedBox(width: 12),
                    const Icon(Icons.tune, size: 18),
                    Expanded(
                      child: Semantics(
                        label: '主音量',
                        child: Slider(
                          key: const ValueKey<String>('master-volume'),
                          min: 0,
                          max: 1,
                          value: state.masterVolume.value,
                          onChanged: (value) =>
                              unawaited(session.setMasterVolume(Volume(value))),
                        ),
                      ),
                    ),
                    Text(_masterStateLabel(state.masterPlaybackState)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

bool _trackControlStateChanged(
  TrackControllerState previous,
  TrackControllerState next,
) {
  final previousSnapshot = previous.snapshot;
  final nextSnapshot = next.snapshot;
  return previousSnapshot.phase != nextSnapshot.phase ||
      previousSnapshot.playRequested != nextSnapshot.playRequested ||
      previousSnapshot.duration != nextSnapshot.duration ||
      previousSnapshot.effectiveVolume != nextSnapshot.effectiveVolume ||
      previousSnapshot.failure?.code != nextSnapshot.failure?.code ||
      previous.trackVolume != next.trackVolume ||
      previous.muted != next.muted ||
      previous.intent != next.intent;
}

/// 桌面侧栏只提供当前项目、导入和设置入口，不暴露完整项目浏览器。
final class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({this.onImport});

  final Future<void> Function()? onImport;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('叠声', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 20),
          const ListTile(
            leading: Icon(Icons.album_outlined),
            title: Text('当前项目'),
          ),
          ListTile(
            leading: const Icon(Icons.library_add_outlined),
            title: const Text('导入音频'),
            onTap: onImport == null ? null : () => unawaited(onImport!()),
          ),
          const ListTile(
            leading: Icon(Icons.settings_outlined),
            title: Text('设置'),
          ),
        ],
      ),
    );
  }
}

String _formatDuration(Duration duration) {
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  final hours = duration.inHours;
  return hours == 0 ? '$minutes:$seconds' : '$hours:$minutes:$seconds';
}

String _phaseLabel(TrackPlaybackPhase phase) {
  return switch (phase) {
    TrackPlaybackPhase.idle => '未加载',
    TrackPlaybackPhase.loading => '加载中',
    TrackPlaybackPhase.ready => '就绪',
    TrackPlaybackPhase.buffering => '缓冲中',
    TrackPlaybackPhase.playing => '播放中',
    TrackPlaybackPhase.paused => '已暂停',
    TrackPlaybackPhase.completed => '已完成',
    TrackPlaybackPhase.stopped => '已停止',
    TrackPlaybackPhase.failed => '失败',
    TrackPlaybackPhase.disposed => '已释放',
  };
}

String _masterStateLabel(MasterPlaybackState state) {
  return switch (state) {
    MasterPlaybackState.idle => '待机',
    MasterPlaybackState.playing => '同步播放',
    MasterPlaybackState.mixed => '混合状态',
    MasterPlaybackState.pausedByMaster => '主控暂停',
    MasterPlaybackState.pausedByInterruption => '中断暂停',
    MasterPlaybackState.stopped => '已停止',
    MasterPlaybackState.degraded => '部分失败',
  };
}
