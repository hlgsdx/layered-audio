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
    super.key,
  });

  final MixSessionController session;

  /// Stop is intentionally opt-in and rendered in secondary overflow, never as
  /// a peer of the aggregate play/pause primary action.
  final bool showStopAction;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<MixSessionState>(
      stream: session.states,
      initialData: session.state,
      builder: (context, snapshot) {
        final state = snapshot.data ?? session.state;
        return _MasterControlDockContents(
          state: state,
          showStopAction: showStopAction,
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
  });

  final MixSessionState state;
  final bool showStopAction;
  final VoidCallback onPlayPause;
  final VoidCallback? onStop;
  final ValueChanged<double> onSetVolume;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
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
              final needsWrap = constraints.maxWidth < 520 || textScale > 1.25;
              return needsWrap ? _stacked(context) : _inline(context);
            },
          ),
        ),
      ),
    );
  }

  Widget _inline(BuildContext context) {
    return Row(
      children: <Widget>[
        _primaryControl(context),
        const SizedBox(width: AppSpacing.small),
        Expanded(child: _stateText(context)),
        const SizedBox(width: AppSpacing.medium),
        SizedBox(width: 250, child: _volumeControl(context)),
      ],
    );
  }

  Widget _stacked(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            _primaryControl(context),
            const SizedBox(width: AppSpacing.small),
            Expanded(child: _stateText(context)),
          ],
        ),
        const SizedBox(height: AppSpacing.xSmall),
        _volumeControl(context),
      ],
    );
  }

  Widget _primaryControl(BuildContext context) {
    final playing = _isAggregatePlaying(state.masterPlaybackState);
    final label = playing ? '暂停全部轨道' : '播放全部轨道';
    return Semantics(
      button: true,
      label: label,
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
    final counts = '${state.playingCount} / ${state.trackStates.length}';
    return Semantics(
      container: true,
      label: '混音状态：$status，播放中 $counts 条轨道',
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

  Widget _volumeControl(BuildContext context) {
    final volume = state.masterVolume.value;
    final percent = (volume * 100).round();
    final icon = volume == 0
        ? Icons.volume_off_outlined
        : Icons.volume_up_outlined;
    return Semantics(
      label: '主音量 $percent%',
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20, color: AppColors.textSecondary),
          const SizedBox(width: AppSpacing.xSmall),
          Expanded(
            child: Slider(
              key: const ValueKey<String>('master-volume'),
              min: 0,
              max: 1,
              value: volume,
              label: '主音量 $percent%',
              onChanged: onSetVolume,
            ),
          ),
          const SizedBox(width: AppSpacing.small),
          SizedBox(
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
          if (showStopAction && onStop != null) _stopMenu(),
        ],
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
