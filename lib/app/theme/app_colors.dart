import 'package:flutter/material.dart';

/// 紧凑深色播放器共用的颜色令牌。
///
/// 颜色集中在此处，组件只引用语义化名称，避免各处散落不可追踪的色值。
abstract final class AppColors {
  static const Color background = Color(0xFF080A0C);
  static const Color surface = Color(0xFF111417);
  static const Color surfaceElevated = Color(0xFF171A1E);
  static const Color surfaceBorder = Color(0x1FFFFFFF);

  static const Color primary = Color(0xFFF1C46F);
  static const Color primaryMuted = Color(0xFFB89559);

  static const Color textPrimary = Color(0xFFF5F4F0);
  static const Color textSecondary = Color(0xFFA7A9AE);
  static const Color textMuted = Color(0xFF73767C);

  static const Color danger = Color(0xFFE47777);
}
