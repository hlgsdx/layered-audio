import 'dart:async';

import 'package:flutter/material.dart';
import 'package:layered_audio/app/theme/app_colors.dart';
import 'package:layered_audio/app/theme/app_radii.dart';
import 'package:layered_audio/app/theme/app_spacing.dart';
import 'package:layered_audio/app/theme/player_theme_extension.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/long_press_reorder_surface.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/track_number_badge.dart';

/// Compact presentation container for one track.
///
/// This component composes only visual identity and supplied per-track control
/// regions. It owns neither a session nor a player, allowing the progress,
/// transport, and volume regions to retain their independent update cadence.
final class TrackCard extends StatelessWidget {
  const TrackCard({
    required this.trackId,
    required this.order,
    required this.originalFilename,
    required this.filename,
    required this.visualState,
    this.progress,
    this.transport,
    this.volume,
    this.onReload,
    this.onRemove,
    this.onKeepPaused,
    this.onShowDiagnostics,
    this.reorderIndex,
    this.onMoveUp,
    this.onMoveDown,
    this.onReorder,
    this.onBuildRegion,
    super.key,
  }) : assert(trackId != '');

  /// Presentation identifier used only for stable widget and action keys.
  final String trackId;

  /// Zero-based project order, displayed by [TrackNumberBadge].
  final int order;

  /// Exact `MediaAsset.originalName`; this value is never cleaned or derived.
  final String originalFilename;

  /// Usually an `OverflowFilenameText` supplied by the page.
  final Widget filename;

  final TrackCardVisualState visualState;

  /// Independent high-frequency regions, supplied by dedicated components.
  final Widget? progress;
  final Widget? transport;
  final Widget? volume;

  final FutureOr<void> Function()? onReload;
  final FutureOr<void> Function()? onRemove;
  final FutureOr<void> Function()? onKeepPaused;
  final FutureOr<void> Function()? onShowDiagnostics;

  /// Starts a pointer reorder only from the non-interactive badge surface.
  final int? reorderIndex;

  /// Accessible non-pointer reorder alternatives.
  final FutureOr<void> Function()? onMoveUp;
  final FutureOr<void> Function()? onMoveDown;
  final FutureOr<void> Function()? onReorder;
  final void Function(String region)? onBuildRegion;

  @override
  Widget build(BuildContext context) {
    onBuildRegion?.call('card:$trackId');
    final tokens =
        Theme.of(context).extension<PlayerThemeExtension>() ??
        const PlayerThemeExtension.dark();

    return DecoratedBox(
      key: ValueKey<String>('track-card-$trackId'),
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        borderRadius: AppRadii.card,
        border: Border.all(color: tokens.surfaceBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.medium),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TrackHeader(
              trackId: trackId,
              order: order,
              originalFilename: originalFilename,
              filename: filename,
              visualState: visualState,
              onReload: onReload,
              onRemove: onRemove,
              onKeepPaused: onKeepPaused,
              onShowDiagnostics: onShowDiagnostics,
              reorderIndex: reorderIndex,
              onMoveUp: onMoveUp,
              onMoveDown: onMoveDown,
              onReorder: onReorder,
              onBuildRegion: onBuildRegion,
            ),
            if (progress != null) ...<Widget>[
              const SizedBox(height: AppSpacing.small),
              progress!,
            ],
            if (transport != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xSmall),
              transport!,
            ],
            if (volume != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xSmall),
              volume!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Identity row for [TrackCard], with a flexible filename region and bounded
/// more-actions region.
final class TrackHeader extends StatelessWidget {
  const TrackHeader({
    required this.trackId,
    required this.order,
    required this.originalFilename,
    required this.filename,
    required this.visualState,
    this.onReload,
    this.onRemove,
    this.onKeepPaused,
    this.onShowDiagnostics,
    this.reorderIndex,
    this.onMoveUp,
    this.onMoveDown,
    this.onReorder,
    this.onBuildRegion,
    super.key,
  });

  final String trackId;
  final int order;
  final String originalFilename;
  final Widget filename;
  final TrackCardVisualState visualState;
  final FutureOr<void> Function()? onReload;
  final FutureOr<void> Function()? onRemove;
  final FutureOr<void> Function()? onKeepPaused;
  final FutureOr<void> Function()? onShowDiagnostics;
  final int? reorderIndex;
  final FutureOr<void> Function()? onMoveUp;
  final FutureOr<void> Function()? onMoveDown;
  final FutureOr<void> Function()? onReorder;
  final void Function(String region)? onBuildRegion;

  @override
  Widget build(BuildContext context) {
    onBuildRegion?.call('header:$trackId');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        _reorderSurface(context),
        const SizedBox(width: AppSpacing.small),
        Expanded(
          child: Semantics(
            label: originalFilename,
            child: RepaintBoundary(child: filename),
          ),
        ),
        const SizedBox(width: AppSpacing.xSmall),
        MoreButton(
          trackId: trackId,
          onReload: onReload,
          onRemove: onRemove,
          onKeepPaused: onKeepPaused,
          onShowDiagnostics: onShowDiagnostics,
          onMoveUp: onMoveUp,
          onMoveDown: onMoveDown,
          onReorder: onReorder,
          onBuildRegion: onBuildRegion,
        ),
      ],
    );
  }

  Widget _reorderSurface(BuildContext context) {
    final badge = TrackNumberBadge(
      order: order,
      state: visualState,
      regionId: trackId,
      onBuildRegion: onBuildRegion,
    );
    final reorderIndex = this.reorderIndex;
    if (reorderIndex == null) {
      return badge;
    }
    return LongPressReorderSurface(
      key: ValueKey<String>('reorder-surface-$trackId'),
      index: reorderIndex,
      child: badge,
    );
  }
}

/// Bounded trailing overflow menu for existing secondary track behavior.
final class MoreButton extends StatelessWidget {
  const MoreButton({
    required this.trackId,
    this.onReload,
    this.onRemove,
    this.onKeepPaused,
    this.onShowDiagnostics,
    this.onMoveUp,
    this.onMoveDown,
    this.onReorder,
    this.onBuildRegion,
    super.key,
  });

  final String trackId;
  final FutureOr<void> Function()? onReload;
  final FutureOr<void> Function()? onRemove;
  final FutureOr<void> Function()? onKeepPaused;
  final FutureOr<void> Function()? onShowDiagnostics;
  final FutureOr<void> Function()? onMoveUp;
  final FutureOr<void> Function()? onMoveDown;
  final FutureOr<void> Function()? onReorder;
  final void Function(String region)? onBuildRegion;

  @override
  Widget build(BuildContext context) {
    onBuildRegion?.call('more:$trackId');
    return SizedBox(
      width: AppSpacing.minimumInteractiveDimension,
      height: AppSpacing.minimumInteractiveDimension,
      child: Semantics(
        label: '轨道操作',
        button: true,
        child: PopupMenuButton<_TrackMenuAction>(
          key: ValueKey<String>('track-menu-$trackId'),
          tooltip: '轨道操作',
          icon: const Icon(Icons.more_horiz),
          onSelected: _runAction,
          itemBuilder: (context) => <PopupMenuEntry<_TrackMenuAction>>[
            if (onReload != null)
              _menuItem(_TrackMenuAction.reload, '重新加载', Icons.refresh),
            if (onKeepPaused != null)
              _menuItem(
                _TrackMenuAction.keepPaused,
                '中断后保持暂停',
                Icons.pause_circle_outline,
              ),
            if (onShowDiagnostics != null)
              _menuItem(
                _TrackMenuAction.diagnostics,
                '查看诊断信息',
                Icons.info_outline,
              ),
            if (onMoveUp != null)
              _menuItem(_TrackMenuAction.moveUp, '上移轨道', Icons.arrow_upward),
            if (onMoveDown != null)
              _menuItem(
                _TrackMenuAction.moveDown,
                '下移轨道',
                Icons.arrow_downward,
              ),
            if (onReorder != null)
              _menuItem(_TrackMenuAction.reorder, '重新排序', Icons.drag_handle),
            if (onRemove != null)
              _menuItem(_TrackMenuAction.remove, '移除轨道', Icons.delete_outline),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<_TrackMenuAction> _menuItem(
    _TrackMenuAction action,
    String label,
    IconData icon,
  ) {
    return PopupMenuItem<_TrackMenuAction>(
      key: ValueKey<String>('track-${action.name}-$trackId'),
      value: action,
      child: Row(
        children: <Widget>[
          Icon(icon, size: 18),
          const SizedBox(width: AppSpacing.small),
          Text(label),
        ],
      ),
    );
  }

  void _runAction(_TrackMenuAction action) {
    final callback = switch (action) {
      _TrackMenuAction.reload => onReload,
      _TrackMenuAction.remove => onRemove,
      _TrackMenuAction.keepPaused => onKeepPaused,
      _TrackMenuAction.diagnostics => onShowDiagnostics,
      _TrackMenuAction.moveUp => onMoveUp,
      _TrackMenuAction.moveDown => onMoveDown,
      _TrackMenuAction.reorder => onReorder,
    };
    if (callback != null) {
      unawaited(Future<void>.sync(callback));
    }
  }
}

enum _TrackMenuAction {
  reload,
  remove,
  keepPaused,
  diagnostics,
  moveUp,
  moveDown,
  reorder,
}
