import 'package:flutter/material.dart';
import 'package:layered_audio/app/theme/app_colors.dart';
import 'package:layered_audio/app/theme/app_radii.dart';
import 'package:layered_audio/app/theme/app_spacing.dart';
import 'package:layered_audio/app/theme/app_typography.dart';
import 'package:layered_audio/app/theme/player_theme_extension.dart';

/// 紧凑播放器唯一使用的深色 Material 主题。
///
/// 这里同时注册 Material 的通用主题和播放器专属扩展，界面组件不需要
/// 自行创建颜色、圆角或滑块样式。
abstract final class AppTheme {
  static ThemeData dark() {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.primary,
      onPrimary: AppColors.background,
      primaryContainer: AppColors.primaryMuted,
      onPrimaryContainer: AppColors.background,
      secondary: AppColors.primaryMuted,
      onSecondary: AppColors.background,
      secondaryContainer: AppColors.surfaceElevated,
      onSecondaryContainer: AppColors.textPrimary,
      error: AppColors.danger,
      onError: AppColors.background,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      surfaceContainerHighest: AppColors.surfaceElevated,
      onSurfaceVariant: AppColors.textSecondary,
      outline: AppColors.surfaceBorder,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: AppColors.textPrimary,
      onInverseSurface: AppColors.background,
      inversePrimary: AppColors.primaryMuted,
    );
    const playerTokens = PlayerThemeExtension.dark();
    const inputBorder = OutlineInputBorder(
      borderRadius: AppRadii.control,
      borderSide: BorderSide(color: AppColors.surfaceBorder),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.background,
      canvasColor: AppColors.background,
      textTheme: AppTypography.darkTextTheme,
      extensions: const <ThemeExtension<dynamic>>[playerTokens],
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: const CardThemeData(
        color: AppColors.surfaceElevated,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadii.card,
          side: BorderSide(color: AppColors.surfaceBorder),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.surfaceBorder,
        space: 1,
        thickness: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.background,
          minimumSize: const Size(0, AppSpacing.minimumInteractiveDimension),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.large,
            vertical: AppSpacing.medium,
          ),
          shape: const RoundedRectangleBorder(borderRadius: AppRadii.capsule),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(0, AppSpacing.minimumInteractiveDimension),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.large,
            vertical: AppSpacing.medium,
          ),
          side: const BorderSide(color: AppColors.primaryMuted),
          shape: const RoundedRectangleBorder(borderRadius: AppRadii.capsule),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          minimumSize: const Size.square(
            AppSpacing.minimumInteractiveDimension,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceElevated,
        labelStyle: const TextStyle(color: AppColors.textSecondary),
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: AppColors.primary,
        inactiveTrackColor: AppColors.textMuted,
        disabledActiveTrackColor: AppColors.textMuted,
        disabledInactiveTrackColor: AppColors.surfaceBorder,
        thumbColor: AppColors.primary,
        disabledThumbColor: AppColors.textMuted,
        overlayColor: Color(0x29F1C46F),
        trackHeight: 4,
        thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: RoundSliderOverlayShape(overlayRadius: 20),
      ),
    );
  }
}
