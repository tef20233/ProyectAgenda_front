import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:electiva_movil/core/theme/app_colors.dart';

// ClashDisplay → SpaceGrotesk (geometric display font, same visual weight)
// Manrope  → GoogleFonts.manrope
// Inter    → GoogleFonts.inter

class AppTextStyles {
  AppTextStyles._();

  // ── Display ────────────────────────────────────────────────────────────────

  static TextStyle get displayLarge => GoogleFonts.spaceGrotesk(
        fontWeight: FontWeight.w700,
        fontSize: 36,
        letterSpacing: -1.0,
        color: AppColors.textPrimary,
      );

  static TextStyle get displayMedium => GoogleFonts.spaceGrotesk(
        fontWeight: FontWeight.w700,
        fontSize: 32,
        letterSpacing: -0.5,
        color: AppColors.textPrimary,
      );

  static TextStyle get displaySmall => GoogleFonts.spaceGrotesk(
        fontWeight: FontWeight.w600,
        fontSize: 28,
        letterSpacing: -0.3,
        color: AppColors.textPrimary,
      );

  // ── Titles ─────────────────────────────────────────────────────────────────

  static TextStyle get titleLarge => GoogleFonts.manrope(
        fontWeight: FontWeight.w700,
        fontSize: 24,
        letterSpacing: -0.3,
        color: AppColors.textPrimary,
      );

  static TextStyle get titleMedium => GoogleFonts.manrope(
        fontWeight: FontWeight.w600,
        fontSize: 18,
        letterSpacing: -0.1,
        color: AppColors.textPrimary,
      );

  static TextStyle get titleSmall => GoogleFonts.manrope(
        fontWeight: FontWeight.w600,
        fontSize: 15,
        color: AppColors.textPrimary,
      );

  // ── Body ───────────────────────────────────────────────────────────────────

  static TextStyle get bodyLarge => GoogleFonts.inter(
        fontWeight: FontWeight.w400,
        fontSize: 16,
        height: 1.5,
        color: AppColors.textPrimary,
      );

  static TextStyle get bodyMedium => GoogleFonts.inter(
        fontWeight: FontWeight.w400,
        fontSize: 14,
        height: 1.4,
        color: AppColors.textPrimary,
      );

  static TextStyle get bodySmall => GoogleFonts.inter(
        fontWeight: FontWeight.w400,
        fontSize: 13,
        height: 1.4,
        color: AppColors.textSecondary,
      );

  // ── Labels ─────────────────────────────────────────────────────────────────

  static TextStyle get labelLarge => GoogleFonts.manrope(
        fontWeight: FontWeight.w700,
        fontSize: 14,
        letterSpacing: 0.1,
        color: AppColors.textPrimary,
      );

  static TextStyle get labelMedium => GoogleFonts.manrope(
        fontWeight: FontWeight.w600,
        fontSize: 12,
        letterSpacing: 0.3,
        color: AppColors.textPrimary,
      );

  static TextStyle get caption => GoogleFonts.inter(
        fontWeight: FontWeight.w500,
        fontSize: 12,
        letterSpacing: 0.5,
        color: AppColors.textSecondary,
      );

  // ── Numeric / Metric ────────────────────────────────────────────────────────

  static TextStyle get metricHero => GoogleFonts.spaceGrotesk(
        fontWeight: FontWeight.w800,
        fontSize: 42,
        letterSpacing: -1.5,
        color: AppColors.textPrimary,
      );

  static TextStyle get metricLarge => GoogleFonts.spaceGrotesk(
        fontWeight: FontWeight.w700,
        fontSize: 28,
        letterSpacing: -0.8,
        color: AppColors.textPrimary,
      );

  // ── Buttons ────────────────────────────────────────────────────────────────

  static TextStyle get buttonLarge => GoogleFonts.manrope(
        fontWeight: FontWeight.w700,
        fontSize: 15,
        letterSpacing: 0.2,
      );

  static TextStyle get buttonMedium => GoogleFonts.manrope(
        fontWeight: FontWeight.w700,
        fontSize: 13,
        letterSpacing: 0.2,
      );

  // ── Convenience: colored variants ──────────────────────────────────────────

  static TextStyle secondary(TextStyle base) =>
      base.copyWith(color: AppColors.textSecondary);

  static TextStyle primary(TextStyle base) =>
      base.copyWith(color: AppColors.primary);

  static TextStyle accent(TextStyle base) =>
      base.copyWith(color: AppColors.accent);
}
