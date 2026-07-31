import 'dart:async';

import 'package:flutter/material.dart';
import 'package:layered_audio/app/theme/app_colors.dart';
import 'package:layered_audio/app/theme/app_radii.dart';
import 'package:layered_audio/app/theme/app_spacing.dart';
import 'package:layered_audio/app/theme/player_theme_extension.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/long_press_reorder_surface.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/track_number_badge.dart';

/// 单条轨道的紧凑界面容器。
///
/// 此组件只组合视觉身份和调用方提供的单轨控制区域，不拥有会话或播放器，
/// 从而让进度、传输控制和音量区域保持各自独立的更新频率。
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

  /// 仅用于生成稳定 Widget 与操作 key 的界面标识。
  final String trackId;

  /// 从零开始的项目顺序，由 [TrackNumberBadge] 显示时转换为人类序号。
  final int order;

  /// 精确的 `MediaAsset.originalName`，此值不会被清洗或重新推导。
  final String originalFilename;

  /// 通常由页面提供的 `OverflowFilenameText` 文件名组件。
  final Widget filename;

  final TrackCardVisualState visualState;

  /// 由专用组件提供、各自独立更新的高频界面区域。
  final Widget? progress;
  final Widget? transport;
  final Widget? volume;

  final FutureOr<void> Function()? onReload;
  final FutureOr<void> Function()? onRemove;
  final FutureOr<void> Function()? onKeepPaused;
  final FutureOr<void> Function()? onShowDiagnostics;

  /// 只允许从非交互的编号徽章区域开始指针排序拖拽。
  final int? reorderIndex;

  /// 面向无障碍和非指针输入的排序替代操作。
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

/// [TrackCard] 的身份行，包含可伸缩文件名区域和有界的更多操作区域。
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

/// 位于末尾且尺寸受控的溢出菜单，承载已有的次级轨道操作。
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
