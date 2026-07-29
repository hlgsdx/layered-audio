import 'package:flutter/material.dart';
import 'package:layered_audio/app/theme/app_colors.dart';
import 'package:layered_audio/app/theme/player_theme_extension.dart';

/// The non-interactive identity state rendered by [TrackNumberBadge].
///
/// Playback ownership deliberately remains outside presentation. Consumers map
/// their existing track state to this small visual state at the composition
/// boundary.
enum TrackCardVisualState { normal, playing, failed, disabled }

/// Ordered visual identity for a track without artwork.
///
/// The palette is provided by [PlayerThemeExtension] so badges remain part of
/// the shared player language rather than carrying their own color system.
final class TrackNumberBadge extends StatelessWidget {
  const TrackNumberBadge({
    required this.order,
    this.state = TrackCardVisualState.normal,
    this.regionId,
    this.onBuildRegion,
    super.key,
  }) : assert(order >= 0);

  final int order;
  final TrackCardVisualState state;
  final String? regionId;
  final void Function(String region)? onBuildRegion;

  static const double size = 38;

  @override
  Widget build(BuildContext context) {
    onBuildRegion?.call('badge:${regionId ?? order + 1}');
    final tokens =
        Theme.of(context).extension<PlayerThemeExtension>() ??
        const PlayerThemeExtension.dark();
    final paletteColor = tokens.badgeColors[order % tokens.badgeColors.length];
    final isFailed = state == TrackCardVisualState.failed;
    final color = isFailed ? AppColors.danger : paletteColor;
    final opacity = switch (state) {
      TrackCardVisualState.playing => 1.0,
      TrackCardVisualState.disabled => 0.42,
      TrackCardVisualState.normal || TrackCardVisualState.failed => 0.72,
    };
    final semanticState = switch (state) {
      TrackCardVisualState.normal => '正常',
      TrackCardVisualState.playing => '正在播放',
      TrackCardVisualState.failed => '播放失败',
      TrackCardVisualState.disabled => '不可用',
    };

    return Semantics(
      container: true,
      label: '轨道 ${order + 1}，$semanticState',
      child: ExcludeSemantics(
        child: Opacity(
          opacity: opacity,
          child: Container(
            key: ValueKey<String>('track-number-badge-${order + 1}'),
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(
                alpha: state == TrackCardVisualState.playing ? 0.30 : 0.20,
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withValues(alpha: 0.72)),
            ),
            child: isFailed
                ? const Icon(
                    Icons.error_outline,
                    color: AppColors.danger,
                    semanticLabel: '播放失败',
                  )
                : Text(
                    '${order + 1}',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
