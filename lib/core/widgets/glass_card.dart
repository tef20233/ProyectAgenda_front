import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:electiva_movil/core/theme/app_colors.dart';
import 'package:electiva_movil/core/theme/app_shadows.dart';

class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.gradient,
    this.blurSigma = 12.0,
    this.borderRadius = 20.0,
    this.padding,
    this.backgroundColor,
    this.borderColor,
    this.showGradientBorder = false,
    this.shadows,
    this.width,
    this.height,
    this.onTap,
    this.margin,
  });

  /// Glass card with gradient border (purple → cyan)
  const GlassCard.accent({
    super.key,
    required this.child,
    this.blurSigma = 14.0,
    this.borderRadius = 20.0,
    this.padding,
    this.backgroundColor,
    this.width,
    this.height,
    this.onTap,
    this.margin,
  })  : gradient = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.gradientPrimary,
        ),
        showGradientBorder = true,
        borderColor = null,
        shadows = null;

  /// Glass card with pink accent border
  const GlassCard.pink({
    super.key,
    required this.child,
    this.blurSigma = 14.0,
    this.borderRadius = 20.0,
    this.padding,
    this.backgroundColor,
    this.width,
    this.height,
    this.onTap,
    this.margin,
  })  : gradient = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.gradientAccent,
        ),
        showGradientBorder = true,
        borderColor = null,
        shadows = null;

  final Widget child;
  final LinearGradient? gradient;
  final double blurSigma;
  final double borderRadius;
  final EdgeInsets? padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final bool showGradientBorder;
  final List<BoxShadow>? shadows;
  final double? width;
  final double? height;
  final VoidCallback? onTap;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) {
    final bgColor =
        backgroundColor ?? AppColors.surface.withValues(alpha: 0.7);
    final effectiveBorderColor = borderColor ?? AppColors.border;

    Widget content = ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          width: width,
          height: height,
          padding: padding,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(borderRadius),
          ),
          child: child,
        ),
      ),
    );

    // Gradient border wraps the blurred content
    Widget bordered = showGradientBorder && gradient != null
        ? _GradientBorderContainer(
            gradient: gradient!,
            borderRadius: borderRadius,
            borderWidth: 1.5,
            child: content,
          )
        : Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(color: effectiveBorderColor),
              boxShadow: shadows ?? AppShadows.card(),
            ),
            child: content,
          );

    if (showGradientBorder) {
      bordered = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          boxShadow: shadows ?? AppShadows.card(),
        ),
        child: bordered,
      );
    }

    if (margin != null) {
      bordered = Padding(padding: margin!, child: bordered);
    }

    if (onTap != null) {
      return GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap!();
        },
        child: bordered,
      );
    }

    return bordered;
  }
}

class _GradientBorderContainer extends StatelessWidget {
  const _GradientBorderContainer({
    required this.child,
    required this.gradient,
    required this.borderRadius,
    required this.borderWidth,
  });

  final Widget child;
  final LinearGradient gradient;
  final double borderRadius;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _GradientBorderPainter(
        gradient: gradient,
        borderRadius: borderRadius,
        borderWidth: borderWidth,
      ),
      child: child,
    );
  }
}

class _GradientBorderPainter extends CustomPainter {
  const _GradientBorderPainter({
    required this.gradient,
    required this.borderRadius,
    required this.borderWidth,
  });

  final LinearGradient gradient;
  final double borderRadius;
  final double borderWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(borderWidth / 2),
      Radius.circular(borderRadius),
    );
    final paint = Paint()
      ..shader = gradient.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth;
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_GradientBorderPainter old) =>
      old.gradient != gradient ||
      old.borderRadius != borderRadius ||
      old.borderWidth != borderWidth;
}
