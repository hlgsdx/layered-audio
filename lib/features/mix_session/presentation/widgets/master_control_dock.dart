import 'dart:async';

import 'package:flutter/material.dart';
import 'package:layered_audio/app/theme/app_colors.dart';
import 'package:layered_audio/app/theme/app_radii.dart';
import 'package:layered_audio/app/theme/app_spacing.dart';
import 'package:layered_audio/app/theme/app_typography.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';

/// Fixed aggregate controls for a [MixSessionController].
///
/// This is deliberately a narrow presentation binding: it reads only the
/// controller's published aggregate state and delegates aggregate commands
/// unchanged. It does not access player instances, infer resume sets, or
/// construct a global progress timeline.
final class MasterControlDock extends StatelessWidget {
  const MasterControlDock({
    required this.session,
    this.showStopAction = false,
    this.onBuildRegion,
    super.key,
  });

  final MixSessionController session;

  /// Stop is intentionally opt-in and rendered in secondary overflow, never as
  /// a peer of the aggregate play/pause primary action.
  final bool showStopAction;
  final void Function(String region)? onBuildRegion;

  @override
  Widget build(BuildContext context) {
    final aggregateStates = session.states
        .map(_MasterControlDockState.fromSessionState)
        .distinct();
    return StreamBuilder<_MasterControlDockState>(
      stream: aggregateStates,
      initialData: _MasterControlDockState.fromSessionState(session.state),
      builder: (context, snapshot) {
        final state =
            snapshot.data ??
            _MasterControlDockState.fromSessionState(session.state);
        return _MasterControlDockContents(
          state: state,
          showStopAction: showStopAction,
          onBuildRegion: onBuildRegion,
          onPlayPause: () => unawaited(
            _isAggregatePlaying(state.masterPlaybackState)
                ? session.pauseAll()
                : session.playAll(),
          ),
          onStop: showStopAction ? () => unawaited(session.stopAll()) : null,
          onSetVolume: (value) =>
              unawaited(session.setMasterVolume(Volume(value))),
        );
      },
    );
  }
}

final class _MasterControlDockContents extends StatelessWidget {
  const _MasterControlDockContents({
    required this.state,
    required this.showStopAction,
    required this.onPlayPause,
    required this.onStop,
    required this.onSetVolume,
    this.onBuildRegion,
  });

  final _MasterControlDockState state;
  final bool showStopAction;
  final VoidCallback onPlayPause;
  final VoidCallback? onStop;
  final ValueChanged<double> onSetVolume;
  final void Function(String region)? onBuildRegion;

  @override
  Widget build(BuildContext context) {
    onBuildRegion?.call('dock');
    return Material(
      color: Colors.transparent,
      child: DecoratedBox(
        key: const ValueKey<String>('master-control-dock'),
        decoration: const BoxDecoration(
          color: AppColors.surfaceElevated,
          borderRadius: AppRadii.dock,
          border: Border(top: BorderSide(color: AppColors.surfaceBorder)),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 10,
              offset: Offset(0, -2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageHorizontal,
            AppSpacing.small,
            AppSpacing.pageHorizontal,
            AppSpacing.medium,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return _inline(context);
            },
          ),
        ),
      ),
    );
  }

  Widget _inline(BuildContext context) {
    return Row(
      key: const ValueKey<String>('master-control-row'),
      children: <Widget>[
        _primaryControl(context),
        const SizedBox(width: AppSpacing.small),
        Flexible(
          flex: 0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 72),
            child: _stateText(context),
          ),
        ),
        const SizedBox(width: AppSpacing.small),
        _volumeIcon(context),
        const SizedBox(width: AppSpacing.xSmall),
        Expanded(child: _volumeSlider(context)),
        const SizedBox(width: AppSpacing.small),
        _volumePercentage(context),
        if (showStopAction && onStop != null) _stopMenu(),
      ],
    );
  }

  Widget _primaryControl(BuildContext context) {
    final playing = _isAggregatePlaying(state.masterPlaybackState);
    final status = masterPlaybackStateLabel(state.masterPlaybackState);
    final label = playing ? '暂停全部轨道' : '播放全部轨道';
    final counts = '${state.playingCount} / ${state.trackCount}';
    return Semantics(
      button: true,
      enabled: true,
      label: label,
      value: '状态：$status，播放中 $counts 条轨道',
      hint: playing ? '激活以暂停全部轨道' : '激活以播放全部轨道',
      child: IconButton.filled(
        key: const ValueKey<String>('aggregate-play-pause'),
        onPressed: onPlayPause,
        tooltip: label,
        style: IconButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.background,
          minimumSize: const Size.square(
            AppSpacing.minimumInteractiveDimension,
          ),
        ),
        icon: Icon(playing ? Icons.pause : Icons.play_arrow),
      ),
    );
  }

  Widget _stateText(BuildContext context) {
    final status = masterPlaybackStateLabel(state.masterPlaybackState);
    final counts = '${state.playingCount} / ${state.trackCount}';
    return Semantics(
      container: true,
      label: '混音状态',
      value: '状态：$status，播放中 $counts 条轨道',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            counts,
            key: const ValueKey<String>('master-track-count'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: AppColors.primary,
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
          Text(
            status,
            key: const ValueKey<String>('master-playback-state'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }

  Widget _volumeIcon(BuildContext context) {
    final volume = state.masterVolume.value;
    final percent = (volume * 100).round();
    final muted = volume == 0;
    final icon = muted ? Icons.volume_off_outlined : Icons.volume_up_outlined;
    return Semantics(
      label: muted ? '主音量，已静音 0%' : '主音量 $percent%',
      child: Icon(icon, size: 20, color: AppColors.textSecondary),
    );
  }

  Widget _volumeSlider(BuildContext context) {
    final volume = state.masterVolume.value;
    final percent = (volume * 100).round();
    return Semantics(
      label: '主音量',
      hint: '使用滑块调整主音量',
      child: SizedBox(
        height: AppSpacing.minimumInteractiveDimension,
        child: Slider(
          key: const ValueKey<String>('master-volume'),
          min: 0,
          max: 1,
          value: volume,
          label: '主音量 $percent%',
          semanticFormatterCallback: (value) {
            final percent = (value * 100).round();
            return value == 0 ? '主音量，已静音 0%' : '主音量 $percent%';
          },
          onChanged: onSetVolume,
        ),
      ),
    );
  }

  Widget _volumePercentage(BuildContext context) {
    final percent = (state.masterVolume.value * 100).round();
    return Semantics(
      label: '主音量当前值',
      value: '$percent%',
      child: SizedBox(
        width: 42,
        child: Text(
          '$percent%',
          key: const ValueKey<String>('master-volume-percentage'),
          textAlign: TextAlign.end,
          maxLines: 1,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            fontFeatures: AppTypography.tabularFigures,
          ),
        ),
      ),
    );
  }

  Widget _stopMenu() {
    return PopupMenuButton<_DockAction>(
      key: const ValueKey<String>('aggregate-secondary-actions'),
      tooltip: '混音操作',
      icon: const Icon(Icons.more_horiz),
      onSelected: (action) {
        if (action == _DockAction.stop) {
          onStop?.call();
        }
      },
      itemBuilder: (context) => <PopupMenuEntry<_DockAction>>[
        const PopupMenuItem<_DockAction>(
          key: ValueKey<String>('aggregate-stop'),
          value: _DockAction.stop,
          child: Text('停止全部轨道'),
        ),
      ],
    );
  }
}

final class _MasterControlDockState {
  const _MasterControlDockState({
    required this.masterPlaybackState,
    required this.playingCount,
    required this.trackCount,
    required this.masterVolume,
  });

  factory _MasterControlDockState.fromSessionState(MixSessionState state) {
    return _MasterControlDockState(
      masterPlaybackState: state.masterPlaybackState,
      playingCount: state.playingCount,
      trackCount: state.trackStates.length,
      masterVolume: state.masterVolume,
    );
  }

  final MasterPlaybackState masterPlaybackState;
  final int playingCount;
  final int trackCount;
  final Volume masterVolume;

  @override
  bool operator ==(Object other) {
    return other is _MasterControlDockState &&
        other.masterPlaybackState == masterPlaybackState &&
        other.playingCount == playingCount &&
        other.trackCount == trackCount &&
        other.masterVolume == masterVolume;
  }

  @override
  int get hashCode =>
      Object.hash(masterPlaybackState, playingCount, trackCount, masterVolume);
}

bool _isAggregatePlaying(MasterPlaybackState state) =>
    state == MasterPlaybackState.playing || state == MasterPlaybackState.mixed;

/// Localized display text for the existing aggregate-state model.
String masterPlaybackStateLabel(MasterPlaybackState state) {
  return switch (state) {
    MasterPlaybackState.idle => '待机',
    MasterPlaybackState.playing => '同步播放',
    MasterPlaybackState.mixed => '混合播放',
    MasterPlaybackState.pausedByMaster => '主控暂停',
    MasterPlaybackState.pausedByInterruption => '中断暂停',
    MasterPlaybackState.stopped => '已停止',
    MasterPlaybackState.degraded => '部分失败',
  };
}

enum _DockAction { stop }
