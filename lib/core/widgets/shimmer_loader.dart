import 'package:flutter/material.dart';
import 'package:electiva_movil/core/theme/app_colors.dart';

enum ShimmerVariant { card, text, avatar, circle, line }

class ShimmerLoader extends StatefulWidget {
  const ShimmerLoader({
    super.key,
    this.width,
    this.height,
    this.borderRadius,
    this.variant = ShimmerVariant.card,
  });

  /// Preset: rounded card block
  const ShimmerLoader.card({
    super.key,
    this.width,
    this.height = 180,
    this.borderRadius = 20,
  }) : variant = ShimmerVariant.card;

  /// Preset: single text line
  const ShimmerLoader.text({
    super.key,
    this.width,
    this.height = 14,
    this.borderRadius = 8,
  }) : variant = ShimmerVariant.text;

  /// Preset: small circular avatar
  const ShimmerLoader.avatar({
    super.key,
    double size = 44,
  })  : width = size,
        height = size,
        borderRadius = null,
        variant = ShimmerVariant.avatar;

  /// Preset: large circle (e.g. profile image)
  const ShimmerLoader.circle({
    super.key,
    double size = 80,
  })  : width = size,
        height = size,
        borderRadius = null,
        variant = ShimmerVariant.circle;

  final double? width;
  final double? height;
  final double? borderRadius;
  final ShimmerVariant variant;

  @override
  State<ShimmerLoader> createState() => _ShimmerLoaderState();
}

class _ShimmerLoaderState extends State<ShimmerLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  static const _base = AppColors.surface;
  static const _highlight = AppColors.surfaceLight;
  static const _shimmerColor = Color(0xFF2A2A3C);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  BorderRadius get _radius {
    final isCircular = widget.variant == ShimmerVariant.avatar ||
        widget.variant == ShimmerVariant.circle;
    if (isCircular) return BorderRadius.circular(999);
    final r = widget.borderRadius;
    if (r != null) return BorderRadius.circular(r);
    switch (widget.variant) {
      case ShimmerVariant.text:
      case ShimmerVariant.line:
        return BorderRadius.circular(8);
      case ShimmerVariant.card:
        return BorderRadius.circular(20);
      default:
        return BorderRadius.circular(12);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, _) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: _radius,
            gradient: LinearGradient(
              begin: Alignment(-1.5 + _animation.value * 3, 0),
              end: Alignment(-0.5 + _animation.value * 3, 0),
              colors: const [_base, _highlight, _shimmerColor, _highlight, _base],
              stops: const [0.0, 0.3, 0.5, 0.7, 1.0],
            ),
          ),
        );
      },
    );
  }
}

/// Convenience: a column of shimmer lines that mimics a text block.
class ShimmerTextBlock extends StatelessWidget {
  const ShimmerTextBlock({
    super.key,
    this.lines = 3,
    this.spacing = 10,
  });

  final int lines;
  final double spacing;

  static const _widths = [1.0, 0.75, 0.55, 0.85, 0.65, 0.9];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: List.generate(lines, (i) {
            final frac = _widths[i % _widths.length];
            return Padding(
              padding: EdgeInsets.only(bottom: i < lines - 1 ? spacing : 0),
              child: ShimmerLoader.text(
                width: constraints.maxWidth * frac,
              ),
            );
          }),
        );
      },
    );
  }
}

/// Convenience: a full event-card shaped skeleton.
class ShimmerEventCard extends StatelessWidget {
  const ShimmerEventCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ShimmerLoader.card(height: 140, borderRadius: 0),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ShimmerLoader.text(height: 16),
                const SizedBox(height: 8),
                const ShimmerTextBlock(lines: 2, spacing: 6),
                const SizedBox(height: 12),
                Row(
                  children: [
                    ShimmerLoader.avatar(size: 28),
                    const SizedBox(width: 8),
                    const ShimmerLoader.text(width: 80, height: 12),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
