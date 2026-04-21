import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Backgrounds
  static const Color background = Color(0xFF0A0A0F);
  static const Color surface = Color(0xFF16161E);
  static const Color surfaceLight = Color(0xFF1E1E2E);

  // Brand
  static const Color primary = Color(0xFF8B5CF6);
  static const Color secondary = Color(0xFF06B6D4);
  static const Color accent = Color(0xFFEC4899);

  // Semantic
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);

  // Text
  static const Color textPrimary = Color(0xFFF8F8FF);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textDisabled = Color(0xFF475569);

  // Borders & dividers
  static const Color border = Color(0xFF2D2D3D);
  static const Color divider = Color(0xFF1E1E2E);

  // Gradients
  static const List<Color> gradientPrimary = [
    Color(0xFF8B5CF6),
    Color(0xFF06B6D4),
  ];
  static const List<Color> gradientAccent = [
    Color(0xFFEC4899),
    Color(0xFF8B5CF6),
  ];
  static const List<Color> gradientCard = [
    Color(0xFF16161E),
    Color(0xFF1E1E2E),
  ];
  static const List<Color> gradientHero = [
    Color(0xFF0A0A0F),
    Color(0xFF1A0B2E),
    Color(0xFF16161E),
  ];

  // Overlay / glow helpers
  static Color primaryGlow(double opacity) =>
      primary.withValues(alpha: opacity);
  static Color accentGlow(double opacity) =>
      accent.withValues(alpha: opacity);
  static Color secondaryGlow(double opacity) =>
      secondary.withValues(alpha: opacity);
}
