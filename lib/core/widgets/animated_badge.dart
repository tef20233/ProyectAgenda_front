import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:electiva_movil/core/theme/app_colors.dart';
import 'package:electiva_movil/core/theme/app_text_styles.dart';

enum BadgeType { trending, urgent, newItem, category, success, info }

class AnimatedBadge extends StatelessWidget {
  const AnimatedBadge({
    super.key,
    required this.label,
    this.type = BadgeType.category,
    this.icon,
    this.animate = true,
  });

  final String label;
  final BadgeType type;
  final IconData? icon;
  final bool animate;

  _BadgeStyle get _style => switch (type) {
        BadgeType.trending => _BadgeStyle(
            bg: AppColors.accent.withValues(alpha: 0.15),
            border: AppColors.accent.withValues(alpha: 0.5),
            text: AppColors.accent,
            defaultIcon: Icons.local_fire_department_rounded,
          ),
        BadgeType.urgent => _BadgeStyle(
            bg: AppColors.error.withValues(alpha: 0.15),
            border: AppColors.error.withValues(alpha: 0.5),
            text: AppColors.error,
            defaultIcon: Icons.bolt_rounded,
          ),
        BadgeType.newItem => _BadgeStyle(
            bg: AppColors.primary.withValues(alpha: 0.15),
            border: AppColors.primary.withValues(alpha: 0.5),
            text: AppColors.primary,
            defaultIcon: Icons.auto_awesome_rounded,
          ),
        BadgeType.success => _BadgeStyle(
            bg: AppColors.success.withValues(alpha: 0.15),
            border: AppColors.success.withValues(alpha: 0.5),
            text: AppColors.success,
            defaultIcon: Icons.check_circle_outline_rounded,
          ),
        BadgeType.info => _BadgeStyle(
            bg: AppColors.secondary.withValues(alpha: 0.15),
            border: AppColors.secondary.withValues(alpha: 0.5),
            text: AppColors.secondary,
            defaultIcon: Icons.info_outline_rounded,
          ),
        BadgeType.category => _BadgeStyle(
            bg: AppColors.surfaceLight,
            border: AppColors.border,
            text: AppColors.textSecondary,
            defaultIcon: null,
          ),
      };

  @override
  Widget build(BuildContext context) {
    final s = _style;
    final effectiveIcon = icon ?? s.defaultIcon;

    Widget badge = Container(
      padding: EdgeInsets.symmetric(
        horizontal: effectiveIcon != null ? 8 : 10,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: s.bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: s.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (effectiveIcon != null) ...[
            Icon(effectiveIcon, size: 12, color: s.text),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: s.text,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    if (!animate) return badge;

    return badge
        .animate()
        .fadeIn(duration: 300.ms, curve: Curves.easeOut)
        .scaleXY(
          begin: 0.7,
          end: 1.0,
          duration: 350.ms,
          curve: Curves.elasticOut,
        );
  }
}

class _BadgeStyle {
  const _BadgeStyle({
    required this.bg,
    required this.border,
    required this.text,
    required this.defaultIcon,
  });

  final Color bg;
  final Color border;
  final Color text;
  final IconData? defaultIcon;
}
