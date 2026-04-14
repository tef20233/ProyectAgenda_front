import 'dart:math' as math;

import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

class AppNotFoundPage extends StatelessWidget {
  const AppNotFoundPage({
    super.key,
    this.title = 'No encontramos esta ruta',
    this.description =
        'La vista que pediste no existe, cambió de lugar o el backend respondió 404.',
    this.actionLabel = 'Volver al inicio',
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const _NotFoundBackground(),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: AppNotFoundView(
                    title: title,
                    description: description,
                    actionLabel: actionLabel,
                    onAction: onAction,
                    secondaryActionLabel: secondaryActionLabel,
                    onSecondaryAction: onSecondaryAction,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class AppNotFoundView extends StatelessWidget {
  const AppNotFoundView({
    super.key,
    this.eyebrow = 'Error 404',
    this.title = 'No encontramos lo que buscas',
    this.description =
        'La ruta o recurso no está disponible. Revisa si cambió el endpoint, la URL o el identificador del registro.',
    this.actionLabel = 'Reintentar',
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.compact = false,
  });

  final String eyebrow;
  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final titleStyle = compact
        ? Theme.of(context).textTheme.headlineSmall
        : Theme.of(context).textTheme.headlineMedium;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(compact ? 28 : 34),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF121512), Color(0xFF171B15), Color(0xFF0D100D)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x55000000),
            blurRadius: 36,
            offset: Offset(0, 20),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(compact ? 28 : 34),
        child: Stack(
          children: [
            const Positioned(
              top: -72,
              right: -42,
              child: _GlowOrb(
                size: 190,
                color: AppTheme.brandPrimary,
                opacity: 0.18,
              ),
            ),
            const Positioned(
              bottom: -88,
              left: -48,
              child: _GlowOrb(
                size: 220,
                color: Color(0xFF9BFF3C),
                opacity: 0.12,
              ),
            ),
            Padding(
              padding: EdgeInsets.all(compact ? 20 : 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Text(
                      eyebrow,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppTheme.brandPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  SizedBox(height: compact ? 18 : 22),
                  _NotFoundIllustration(compact: compact),
                  SizedBox(height: compact ? 22 : 28),
                  Text(
                    title,
                    style: titleStyle?.copyWith(
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    description,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFFCBD5E1),
                      height: 1.6,
                    ),
                  ),
                  SizedBox(height: compact ? 20 : 24),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.icon(
                        onPressed: onAction,
                        icon: const Icon(Icons.arrow_outward_rounded),
                        label: Text(actionLabel),
                      ),
                      if (secondaryActionLabel != null && onSecondaryAction != null)
                        OutlinedButton.icon(
                          onPressed: onSecondaryAction,
                          icon: const Icon(Icons.north_west_rounded),
                          label: Text(secondaryActionLabel!),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotFoundIllustration extends StatelessWidget {
  const _NotFoundIllustration({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final digitSize = compact ? 82.0 : 108.0;
    final orbitSize = compact ? 96.0 : 120.0;

    return AspectRatio(
      aspectRatio: compact ? 1.3 : 1.5,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(compact ? 24 : 30),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0x1CC8FF2E), Color(0x0FF5F7FB), Color(0x08C8FF2E)],
          ),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Stack(
          children: [
            const Positioned(
              top: 18,
              left: 18,
              child: _MiniStar(size: 14),
            ),
            const Positioned(
              right: 22,
              top: 30,
              child: _MiniStar(size: 10),
            ),
            Positioned(
              left: compact ? 18 : 30,
              bottom: compact ? 18 : 24,
              child: _OrbitChip(
                icon: Icons.route_rounded,
                label: 'Ruta perdida',
              ),
            ),
            Positioned.fill(
              child: Center(
                child: FittedBox(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _NotFoundDigit(
                        label: '4',
                        size: digitSize,
                        accent: AppTheme.brandPrimary,
                      ),
                      SizedBox(width: compact ? 8 : 14),
                      _OrbitCore(size: orbitSize),
                      SizedBox(width: compact ? 8 : 14),
                      _NotFoundDigit(
                        label: '4',
                        size: digitSize,
                        accent: const Color(0xFFE7FF7A),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotFoundDigit extends StatelessWidget {
  const _NotFoundDigit({
    required this.label,
    required this.size,
    required this.accent,
  });

  final String label;
  final double size;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(context).textTheme.displayLarge?.copyWith(
        fontSize: size,
        fontWeight: FontWeight.w800,
        height: 0.9,
        color: accent,
        shadows: [
          Shadow(
            color: accent.withValues(alpha: 0.34),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
    );
  }
}

class _OrbitCore extends StatelessWidget {
  const _OrbitCore({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Transform.rotate(
            angle: -math.pi / 8,
            child: Container(
              width: size,
              height: size * 0.56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size),
                border: Border.all(
                  color: AppTheme.brandPrimary.withValues(alpha: 0.55),
                  width: 2,
                ),
              ),
            ),
          ),
          Transform.rotate(
            angle: math.pi / 6,
            child: Container(
              width: size,
              height: size * 0.56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.2),
                  width: 1.6,
                ),
              ),
            ),
          ),
          Container(
            width: size * 0.52,
            height: size * 0.52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppTheme.brandPrimary, AppTheme.brandGradientEnd],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.brandPrimary.withValues(alpha: 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(
              Icons.search_off_rounded,
              color: AppTheme.brandPrimaryDark,
            ),
          ),
          Positioned(
            top: size * 0.14,
            right: size * 0.16,
            child: Container(
              width: size * 0.12,
              height: size * 0.12,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrbitChip extends StatelessWidget {
  const _OrbitChip({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppTheme.brandPrimary),
          const SizedBox(width: 8),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStar extends StatelessWidget {
  const _MiniStar({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.auto_awesome_rounded,
      size: size,
      color: AppTheme.brandPrimary,
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({
    required this.size,
    required this.color,
    required this.opacity,
  });

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }
}

class _NotFoundBackground extends StatelessWidget {
  const _NotFoundBackground();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppTheme.background,
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0E100D), AppTheme.background, Color(0xFF0B0C0A)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -120,
            left: -60,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppTheme.brandPrimary.withValues(alpha: 0.16),
                    AppTheme.brandPrimary.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -140,
            right: -80,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  colors: [Color(0x22E7FF7A), Color(0x00111510)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
