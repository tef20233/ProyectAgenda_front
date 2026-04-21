import 'package:flutter/material.dart';
import 'package:electiva_movil/core/theme/app_colors.dart';

class AppShadows {
  AppShadows._();

  static List<BoxShadow> card({double opacity = 0.3}) => [
        BoxShadow(
          color: Colors.black.withValues(alpha: opacity),
          offset: const Offset(0, 8),
          blurRadius: 24,
          spreadRadius: -4,
        ),
      ];

  static List<BoxShadow> elevated({double opacity = 0.4}) => [
        BoxShadow(
          color: Colors.black.withValues(alpha: opacity),
          offset: const Offset(0, 12),
          blurRadius: 32,
          spreadRadius: -2,
        ),
      ];

  static List<BoxShadow> glow(Color color, {double opacity = 0.3}) => [
        BoxShadow(
          color: color.withValues(alpha: opacity),
          offset: Offset.zero,
          blurRadius: 20,
          spreadRadius: 2,
        ),
      ];

  static List<BoxShadow> get primaryGlow =>
      glow(AppColors.primary, opacity: 0.35);

  static List<BoxShadow> get accentGlow =>
      glow(AppColors.accent, opacity: 0.35);

  static List<BoxShadow> get secondaryGlow =>
      glow(AppColors.secondary, opacity: 0.3);

  static List<BoxShadow> get subtle => card(opacity: 0.15);
}
