import 'package:flutter/material.dart';
import 'package:layered_audio/app/theme/app_colors.dart';
import 'package:layered_audio/app/theme/app_spacing.dart';

/// 紧凑播放器的身份区域和项目上下文操作入口。
///
/// 此组件有意不持有播放状态或文件名滚动状态。调用方提供当前项目标题并
/// 打开项目菜单，使重命名、清理等次要项目行为留在持久化头部之外。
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

  /// 当前真实项目标题，不使用产品示例数据替代。
  final String projectTitle;

  /// 打开重命名、清理或停止等项目上下文操作。
  final VoidCallback onMenuPressed;

  /// 没有可执行回调时不显示设置入口，避免出现无效控件。
  final VoidCallback? onSettingsPressed;

  /// 可选的、仅用于界面重建诊断的埋点回调。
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
