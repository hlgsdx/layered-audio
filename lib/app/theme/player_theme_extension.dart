import 'package:flutter/material.dart';
import 'package:layered_audio/app/theme/app_colors.dart';

/// 无法直接映射到 [ColorScheme] 的播放器专属视觉令牌。
///
/// 轨道编号、状态色以及局部控件颜色都从此扩展读取，避免组件自带一套
/// 与应用主题脱节的颜色系统。
@immutable
final class PlayerThemeExtension extends ThemeExtension<PlayerThemeExtension> {
  const PlayerThemeExtension({
    required this.surfaceBorder,
    required this.controlSurface,
    required this.controlDisabled,
    required this.sliderActive,
    required this.sliderInactive,
    required this.statusActive,
    required this.statusDisabled,
    required this.badgeColors,
  });

  const PlayerThemeExtension.dark()
    : surfaceBorder = AppColors.surfaceBorder,
      controlSurface = AppColors.surfaceElevated,
      controlDisabled = AppColors.textMuted,
      sliderActive = AppColors.primary,
      sliderInactive = AppColors.textMuted,
      statusActive = AppColors.primary,
      statusDisabled = AppColors.textMuted,
      badgeColors = const <Color>[
        AppColors.primary,
        Color(0xFFD77A9A),
        Color(0xFF72B8D9),
        Color(0xFF65B9A7),
      ];

  final Color surfaceBorder;
  final Color controlSurface;
  final Color controlDisabled;
  final Color sliderActive;
  final Color sliderInactive;
  final Color statusActive;
  final Color statusDisabled;
  final List<Color> badgeColors;

  @override
  PlayerThemeExtension copyWith({
    Color? surfaceBorder,
    Color? controlSurface,
    Color? controlDisabled,
    Color? sliderActive,
    Color? sliderInactive,
    Color? statusActive,
    Color? statusDisabled,
    List<Color>? badgeColors,
  }) {
    return PlayerThemeExtension(
      surfaceBorder: surfaceBorder ?? this.surfaceBorder,
      controlSurface: controlSurface ?? this.controlSurface,
      controlDisabled: controlDisabled ?? this.controlDisabled,
      sliderActive: sliderActive ?? this.sliderActive,
      sliderInactive: sliderInactive ?? this.sliderInactive,
      statusActive: statusActive ?? this.statusActive,
      statusDisabled: statusDisabled ?? this.statusDisabled,
      badgeColors: badgeColors ?? this.badgeColors,
    );
  }

  @override
  PlayerThemeExtension lerp(covariant PlayerThemeExtension? other, double t) {
    if (other == null) {
      return this;
    }
    return PlayerThemeExtension(
      surfaceBorder: Color.lerp(surfaceBorder, other.surfaceBorder, t)!,
      controlSurface: Color.lerp(controlSurface, other.controlSurface, t)!,
      controlDisabled: Color.lerp(controlDisabled, other.controlDisabled, t)!,
      sliderActive: Color.lerp(sliderActive, other.sliderActive, t)!,
      sliderInactive: Color.lerp(sliderInactive, other.sliderInactive, t)!,
      statusActive: Color.lerp(statusActive, other.statusActive, t)!,
      statusDisabled: Color.lerp(statusDisabled, other.statusDisabled, t)!,
      badgeColors: List<Color>.generate(
        badgeColors.length,
        (index) => Color.lerp(
          badgeColors[index],
          other.badgeColors[index % other.badgeColors.length],
          t,
        )!,
        growable: false,
      ),
    );
  }
}
