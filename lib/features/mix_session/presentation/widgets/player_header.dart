import 'package:flutter/material.dart';
import 'package:layered_audio/app/theme/app_colors.dart';
import 'package:layered_audio/app/theme/app_spacing.dart';

/// The compact player identity and contextual project entry point.
///
/// This deliberately has no playback state or filename-motion state. The
/// caller supplies the current project title and opens the contextual project
/// menu, keeping secondary project behavior outside the persistent header.
final class PlayerHeader extends StatelessWidget {
  const PlayerHeader({
    required this.projectTitle,
    required this.onMenuPressed,
    this.onSettingsPressed,
    this.onBuildRegion,
    super.key,
  });

  static const menuButtonKey = ValueKey<String>('player-header-menu');
  static const settingsButtonKey = ValueKey<String>('player-header-settings');
  static const titleKey = ValueKey<String>('player-header-product-title');
  static const subtitleKey = ValueKey<String>('player-header-project-title');

  /// The real project title; it is never replaced with a product fixture.
  final String projectTitle;

  /// Opens contextual project actions such as rename, cleanup, or stop.
  final VoidCallback onMenuPressed;

  /// Settings are intentionally absent when no functional action is supplied.
  final VoidCallback? onSettingsPressed;

  /// Optional presentation-only rebuild instrumentation.
  final void Function(String region)? onBuildRegion;

  @override
  Widget build(BuildContext context) {
    onBuildRegion?.call('header');
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      label: '播放器页眉',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.small,
          AppSpacing.medium,
          AppSpacing.small,
          AppSpacing.small,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Semantics(
                button: true,
                enabled: true,
                label: '项目操作',
                value: '可用',
                hint: '打开项目操作菜单',
                child: IconButton(
                  key: menuButtonKey,
                  tooltip: '项目操作',
                  onPressed: onMenuPressed,
                  icon: const Icon(Icons.menu_rounded),
                ),
              ),
              const SizedBox(width: AppSpacing.small),
              Expanded(
                child: Semantics(
                  label: '当前项目：$projectTitle',
                  value: projectTitle,
                  child: Tooltip(
                    message: projectTitle,
                    child: ExcludeSemantics(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '叠声',
                            key: titleKey,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleLarge?.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            projectTitle,
                            key: subtitleKey,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.small),
              if (onSettingsPressed case final callback?)
                Semantics(
                  button: true,
                  enabled: true,
                  label: '设置',
                  value: '可用',
                  hint: '打开设置',
                  child: IconButton(
                    key: settingsButtonKey,
                    tooltip: '设置',
                    onPressed: callback,
                    icon: const Icon(Icons.settings_outlined),
                  ),
                )
              else
                const SizedBox.square(
                  dimension: AppSpacing.minimumInteractiveDimension,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
