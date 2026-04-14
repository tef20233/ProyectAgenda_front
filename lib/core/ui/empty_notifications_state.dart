import 'dart:math' as math;

import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

class AppEmptyNotificationsView extends StatelessWidget {
  const AppEmptyNotificationsView({
    super.key,
    this.eyebrow = 'Pulse Center',
    this.title = 'Todo al dia',
    this.description =
        'No hay alertas por ahora. Cuando llegue algo nuevo, aparecera aqui sin que tengas que buscarlo.',
    this.actionLabel = 'Actualizar',
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.tags = const <String>['Sin alertas', 'Todo al dia', 'Bandeja limpia'],
    this.compact = false,
  });

  final String eyebrow;
  final String title;
  final String description;
  final String actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;
  final List<String> tags;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final titleStyle = compact
        ? Theme.of(context).textTheme.headlineSmall
        : Theme.of(context).textTheme.headlineMedium;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(compact ? 28 : 32),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF131716), Color(0xFF181D1A), Color(0xFF101310)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 28,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(compact ? 28 : 32),
        child: Stack(
          children: [
            const Positioned(
              top: -44,
              right: -24,
              child: _NotificationGlow(
                size: 160,
                color: AppTheme.brandPrimary,
                opacity: 0.12,
              ),
            ),
            const Positioned(
              bottom: -70,
              left: -36,
              child: _NotificationGlow(
                size: 180,
                color: Color(0xFFF3FF77),
                opacity: 0.08,
              ),
            ),
            Padding(
              padding: EdgeInsets.all(compact ? 20 : 24),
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
                  _SleepingNotificationIllustration(compact: compact),
                  SizedBox(height: compact ? 18 : 22),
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
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: tags
                        .map((tag) => _NotificationTag(label: tag))
                        .toList(growable: false),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.icon(
                        onPressed: onAction,
                        icon: const Icon(Icons.refresh_rounded),
                        label: Text(actionLabel),
                      ),
                      if (secondaryActionLabel != null && onSecondaryAction != null)
                        OutlinedButton.icon(
                          onPressed: onSecondaryAction,
                          icon: const Icon(Icons.notifications_active_outlined),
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

class _SleepingNotificationIllustration extends StatelessWidget {
  const _SleepingNotificationIllustration({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final stageHeight = compact ? 188.0 : 228.0;

    return Container(
      height: stageHeight,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(compact ? 24 : 28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x1CC8FF2E), Color(0x08FFFFFF), Color(0x14C8FF2E)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.1, 0.25),
                  radius: 0.92,
                  colors: [
                    AppTheme.brandPrimary.withValues(alpha: 0.06),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: compact ? 34 : 44,
            top: compact ? 20 : 24,
            child: Container(
              width: compact ? 64 : 78,
              height: compact ? 64 : 78,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Icon(
                Icons.nightlight_round,
                size: compact ? 28 : 34,
                color: AppTheme.brandPrimary.withValues(alpha: 0.88),
              ),
            ),
          ),
          Positioned(
            left: compact ? 20 : 24,
            right: compact ? 20 : 24,
            bottom: compact ? 38 : 44,
            child: Container(
              height: 2,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: LinearGradient(
                  colors: [
                    Colors.white.withValues(alpha: 0),
                    Colors.white.withValues(alpha: 0.18),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: compact ? 28 : 36,
            bottom: compact ? 32 : 38,
            child: _SleepingPulseBuddy(compact: compact),
          ),
          Positioned(
            top: compact ? 60 : 72,
            right: compact ? 68 : 84,
            child: _SleepGlyph(label: 'z', size: compact ? 16 : 18),
          ),
          Positioned(
            top: compact ? 42 : 50,
            right: compact ? 46 : 58,
            child: _SleepGlyph(label: 'z', size: compact ? 20 : 24),
          ),
          Positioned(
            top: compact ? 24 : 28,
            right: compact ? 24 : 34,
            child: _SleepGlyph(label: 'Z', size: compact ? 24 : 28),
          ),
          Positioned(
            left: compact ? 20 : 24,
            top: compact ? 18 : 22,
            child: Icon(
              Icons.auto_awesome_rounded,
              size: compact ? 16 : 18,
              color: AppTheme.brandPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SleepingPulseBuddy extends StatelessWidget {
  const _SleepingPulseBuddy({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final width = compact ? 198.0 : 248.0;
    final height = compact ? 116.0 : 142.0;
    final pillowWidth = compact ? 76.0 : 94.0;
    final pillowHeight = compact ? 22.0 : 26.0;
    final headWidth = compact ? 74.0 : 88.0;
    final headHeight = compact ? 58.0 : 70.0;
    final bodyWidth = compact ? 108.0 : 132.0;
    final bodyHeight = compact ? 72.0 : 86.0;
    final legWidth = compact ? 14.0 : 16.0;
    final legHeight = compact ? 24.0 : 28.0;

    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            bottom: compact ? 18 : 22,
            child: Container(
              width: pillowWidth,
              height: pillowHeight,
              decoration: BoxDecoration(
                color: const Color(0x14F5F7FB),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              ),
            ),
          ),
          Positioned(
            left: compact ? 18 : 22,
            bottom: compact ? 40 : 48,
            child: Container(
              width: headWidth,
              height: headHeight,
              decoration: BoxDecoration(
                color: const Color(0xFFEAEAEA),
                borderRadius: BorderRadius.circular(compact ? 28 : 34),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.14),
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x16000000),
                    blurRadius: 14,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: compact ? 38 : 48,
            bottom: compact ? 84 : 100,
            child: Container(
              width: compact ? 26 : 32,
              height: compact ? 26 : 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFE2E2E2),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
              ),
            ),
          ),
          Positioned(
            left: compact ? 66 : 82,
            bottom: compact ? 86 : 104,
            child: Container(
              width: compact ? 18 : 22,
              height: compact ? 18 : 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFCBCFD2),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
              ),
            ),
          ),
          Positioned(
            left: compact ? 74 : 90,
            bottom: compact ? 32 : 38,
            child: Container(
              width: bodyWidth,
              height: bodyHeight,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFD7D7D7), Color(0xFFBFC2C7)],
                ),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(compact ? 30 : 36),
                  topRight: Radius.circular(compact ? 30 : 36),
                  bottomLeft: Radius.circular(compact ? 26 : 30),
                  bottomRight: Radius.circular(compact ? 30 : 36),
                ),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x18000000),
                    blurRadius: 16,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: compact ? 148 : 178,
            bottom: compact ? 76 : 92,
            child: Container(
              width: compact ? 20 : 24,
              height: compact ? 20 : 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFCDD0D4),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
            ),
          ),
          Positioned(
            left: compact ? 106 : 130,
            bottom: compact ? 56 : 68,
            child: Transform.rotate(
              angle: -math.pi / 20,
              child: Icon(
                Icons.notifications_none_rounded,
                size: compact ? 24 : 30,
                color: AppTheme.brandPrimaryDark.withValues(alpha: 0.46),
              ),
            ),
          ),
          for (final left in <double>[
            compact ? 84 : 100,
            compact ? 114 : 136,
            compact ? 148 : 176,
            compact ? 178 : 212,
          ])
            Positioned(
              left: left,
              bottom: 0,
              child: Container(
                width: legWidth,
                height: legHeight,
                decoration: BoxDecoration(
                  color: const Color(0xFFC9CCD1),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                ),
              ),
            ),
          Positioned(
            left: compact ? 26 : 32,
            bottom: compact ? 62 : 74,
            child: _SleepFace(compact: compact),
          ),
        ],
      ),
    );
  }
}

class _SleepFace extends StatelessWidget {
  const _SleepFace({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final eyeWidth = compact ? 12.0 : 14.0;
    final eyeHeight = compact ? 2.2 : 2.6;

    return SizedBox(
      width: compact ? 42 : 52,
      height: compact ? 24 : 30,
      child: Stack(
        children: [
          Positioned(
            left: 2,
            top: compact ? 8 : 10,
            child: Transform.rotate(
              angle: -math.pi / 10,
              child: Container(
                width: eyeWidth,
                height: eyeHeight,
                decoration: BoxDecoration(
                  color: AppTheme.brandPrimaryDark.withValues(alpha: 0.86),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
          Positioned(
            left: compact ? 18 : 24,
            top: compact ? 8 : 10,
            child: Transform.rotate(
              angle: math.pi / 10,
              child: Container(
                width: eyeWidth,
                height: eyeHeight,
                decoration: BoxDecoration(
                  color: AppTheme.brandPrimaryDark.withValues(alpha: 0.86),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
          Positioned(
            left: compact ? 14 : 18,
            top: compact ? 14 : 18,
            child: Container(
              width: compact ? 9 : 11,
              height: compact ? 6 : 7,
              decoration: BoxDecoration(
                color: AppTheme.brandPrimaryDark.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationTag extends StatelessWidget {
  const _NotificationTag({required this.label});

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
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: AppTheme.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _SleepGlyph extends StatelessWidget {
  const _SleepGlyph({
    required this.label,
    required this.size,
  });

  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
        fontSize: size,
        color: Colors.white.withValues(alpha: 0.7),
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _NotificationGlow extends StatelessWidget {
  const _NotificationGlow({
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
