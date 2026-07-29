import 'dart:async';

import 'package:flutter/material.dart';
import 'package:layered_audio/app/theme/app_colors.dart';
import 'package:layered_audio/app/theme/app_radii.dart';
import 'package:layered_audio/app/theme/app_spacing.dart';
import 'package:layered_audio/app/theme/player_theme_extension.dart';

/// Compact status and import row for the current project.
///
/// Project identity belongs to [PlayerHeader], so this widget intentionally
/// receives counts only and never renders a project title.
final class ProjectStatusBar extends StatelessWidget {
  const ProjectStatusBar({
    required this.trackCount,
    required this.playingCount,
    this.onImport,
    super.key,
  }) : assert(trackCount >= 0),
       assert(playingCount >= 0),
       assert(playingCount <= trackCount);

  static const importButtonKey = ValueKey<String>('import-audio');

  final int trackCount;
  final int playingCount;
  final FutureOr<void> Function()? onImport;

  @override
  Widget build(BuildContext context) {
    final playerTheme =
        Theme.of(context).extension<PlayerThemeExtension>() ??
        const PlayerThemeExtension.dark();
    final textTheme = Theme.of(context).textTheme;
    final summary = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.xSmall,
      runSpacing: AppSpacing.xSmall,
      children: <Widget>[
        Icon(
          Icons.graphic_eq_rounded,
          size: 18,
          color: playerTheme.statusDisabled,
          semanticLabel: '音频状态',
        ),
        const SizedBox(width: AppSpacing.xSmall),
        Text('$trackCount 条轨道', style: textTheme.labelLarge),
        Text('·', style: textTheme.labelLarge),
        Text(
          '$playingCount 正在播放',
          style: textTheme.labelLarge?.copyWith(
            color: playerTheme.statusActive,
          ),
        ),
      ],
    );
    final importButton = Semantics(
      button: true,
      label: '导入音频',
      enabled: onImport != null,
      child: OutlinedButton.icon(
        key: importButtonKey,
        onPressed: onImport == null
            ? null
            : () {
                final result = onImport!();
                if (result is Future<void>) {
                  unawaited(result);
                }
              },
        icon: const Icon(Icons.library_add_outlined, size: 18),
        label: const Text('导入音频'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primaryMuted),
          shape: const RoundedRectangleBorder(borderRadius: AppRadii.capsule),
        ),
      ),
    );

    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageHorizontal,
        0,
        AppSpacing.pageHorizontal,
        AppSpacing.small,
      ),
      child: Semantics(
        container: true,
        label: '项目状态',
        child: largeText
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  summary,
                  const SizedBox(height: AppSpacing.small),
                  Align(alignment: Alignment.centerRight, child: importButton),
                ],
              )
            : Row(
                children: <Widget>[
                  Expanded(child: summary),
                  const SizedBox(width: AppSpacing.medium),
                  importButton,
                ],
              ),
      ),
    );
  }
}

/// A capability disclosure intentionally kept outside [ProjectStatusBar].
final class ProjectCapabilityNotice extends StatelessWidget {
  const ProjectCapabilityNotice({
    required this.durableManagedImport,
    required this.sessionOnlyFilePlayback,
    super.key,
  });

  final bool durableManagedImport;
  final bool sessionOnlyFilePlayback;

  @override
  Widget build(BuildContext context) {
    if (durableManagedImport) {
      return const SizedBox.shrink();
    }
    final message = sessionOnlyFilePlayback
        ? 'Web 实验模式：本地播放仅限当前会话，不保证重启后恢复。'
        : '当前平台暂不支持托管本地音频导入。';
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.pageHorizontal,
        0,
        AppSpacing.pageHorizontal,
        AppSpacing.small,
      ),
      child: Semantics(
        liveRegion: true,
        label: message,
        child: Text(
          message,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
        ),
      ),
    );
  }
}
