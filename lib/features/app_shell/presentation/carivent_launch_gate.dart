import 'dart:async';
import 'dart:ui';

import 'package:electiva_movil/core/notifications/app_notification_service.dart';
import 'package:electiva_movil/core/session/session_controller.dart';
import 'package:electiva_movil/core/session/session_storage.dart';
import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:electiva_movil/features/app_shell/presentation/app_shell.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';

class CariventLaunchGate extends StatefulWidget {
  const CariventLaunchGate({super.key});

  @override
  State<CariventLaunchGate> createState() => _CariventLaunchGateState();
}

class _CariventLaunchGateState extends State<CariventLaunchGate>
    with SingleTickerProviderStateMixin {
  late final SessionController _sessionController;
  late final AnimationController _controller;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoGlow;
  late final Animation<double> _brandOpacity;
  late final Animation<double> _taglineOpacity;
  late final Animation<double> _loaderOpacity;
  late final Animation<double> _loaderProgress;
  bool _showShell = false;

  @override
  void initState() {
    super.initState();
    _sessionController = SessionController(SessionStorage());
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _logoScale = Tween<double>(begin: 0.82, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.06, 0.48, curve: Curves.easeOutBack),
      ),
    );
    _logoGlow = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.10, 0.72, curve: Curves.easeOutCubic),
    );
    _brandOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.08, 0.46, curve: Curves.easeOutCubic),
    );
    _taglineOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.34, 0.78, curve: Curves.easeOutCubic),
    );
    _loaderOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.50, 1, curve: Curves.easeOutCubic),
    );
    _loaderProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.18, 0.96, curve: Curves.easeOutCubic),
    );

    _controller.forward();
    unawaited(_primeNotifications());
    unawaited(_prepareLaunch());
  }

  Future<void> _primeNotifications() async {
    try {
      await AppNotificationService.ensureInitialized();
    } catch (_) {}
  }

  Future<void> _prepareLaunch() async {
    await Future.wait<void>([
      _sessionController.loadSession(),
      initializeDateFormatting('es'),
      Future<void>.delayed(const Duration(milliseconds: 1850)),
    ]);
    if (!mounted) {
      return;
    }
    setState(() {
      _showShell = true;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _sessionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeOutCubic,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          ),
          child: child,
        );
      },
      child: _showShell
          ? AppShell(
              key: const ValueKey('app-shell'),
              sessionController: _sessionController,
            )
          : AnimatedBuilder(
              key: const ValueKey('carivent-splash'),
              animation: _controller,
              builder: (context, _) {
                return _CariventSplashScene(
                  logoScale: _logoScale.value,
                  glow: _logoGlow.value,
                  brandOpacity: _brandOpacity.value,
                  taglineOpacity: _taglineOpacity.value,
                  loaderOpacity: _loaderOpacity.value,
                  loaderProgress: _loaderProgress.value,
                );
              },
            ),
    );
  }
}

class _CariventSplashScene extends StatelessWidget {
  const _CariventSplashScene({
    required this.logoScale,
    required this.glow,
    required this.brandOpacity,
    required this.taglineOpacity,
    required this.loaderOpacity,
    required this.loaderProgress,
  });

  final double logoScale;
  final double glow;
  final double brandOpacity;
  final double taglineOpacity;
  final double loaderOpacity;
  final double loaderProgress;

  double _rise(double opacity) => (1 - opacity) * 18;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          Positioned.fill(child: _CariventSplashBackground(intensity: glow)),
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Transform.translate(
                      offset: Offset(0, _rise(brandOpacity)),
                      child: Opacity(
                        opacity: brandOpacity,
                        child: _CariventBrandMark(scale: logoScale, glow: glow),
                      ),
                    ),
                    const SizedBox(height: 34),
                    Transform.translate(
                      offset: Offset(0, _rise(taglineOpacity)),
                      child: Opacity(
                        opacity: taglineOpacity,
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceInteractive.withValues(
                                  alpha: 0.84,
                                ),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AppTheme.brandGradientEnd.withValues(
                                    alpha: 0.34,
                                  ),
                                ),
                              ),
                              child: Text(
                                '/// BIENVENIDO A CARIVENT ///',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  color: AppTheme.brandGradientEnd,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              'Luces arriba, plan listo y la noche esperando',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                color: AppTheme.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Entra, explora y encuentra tu proximo momento favorito.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                color: AppTheme.textSecondary,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.2,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    Transform.translate(
                      offset: Offset(0, _rise(loaderOpacity)),
                      child: Opacity(
                        opacity: loaderOpacity,
                        child: _SplashProgressBar(progress: loaderProgress),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CariventSplashBackground extends StatelessWidget {
  const _CariventSplashBackground({required this.intensity});

  final double intensity;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final warmOpacity = 0.26 + (intensity * 0.18);

        return DecoratedBox(
          decoration: const BoxDecoration(
            color: Colors.transparent,
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.58),
                      radius: 1.0,
                      colors: [
                        AppTheme.brandPrimary.withValues(alpha: warmOpacity * 0.4),
                        AppTheme.accentDeepViolet.withValues(alpha: 0.12),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: -24,
                left: -40,
                child: _SplashLightTrail(
                  width: width * 0.54,
                  height: 64,
                  angle: -0.12,
                  blurSigma: 18,
                  colors: const [
                    AppTheme.brandGradientEnd,
                    AppTheme.brandLavender,
                    Colors.transparent,
                  ],
                ),
              ),
              Positioned(
                top: height * 0.12,
                left: width * 0.24,
                child: _SplashLightTrail(
                  width: width * 0.42,
                  height: 28,
                  angle: 0.16,
                  blurSigma: 10,
                  colors: [
                    AppTheme.brandGradientEnd.withValues(alpha: 0.94),
                    AppTheme.brandPrimary.withValues(alpha: 0.72),
                    Colors.transparent,
                  ],
                ),
              ),
              Positioned(
                top: height * 0.14,
                right: -24,
                child: _SplashLightTrail(
                  width: width * 0.38,
                  height: 22,
                  angle: -0.95,
                  blurSigma: 8,
                  colors: const [
                    AppTheme.accentViolet,
                    AppTheme.brandLavender,
                    Colors.transparent,
                  ],
                ),
              ),
              Positioned(
                top: height * 0.28,
                right: width * 0.05,
                child: _SplashLightTrail(
                  width: width * 0.28,
                  height: 18,
                  angle: -0.36,
                  blurSigma: 7,
                  colors: [
                    AppTheme.accentSky.withValues(alpha: 0.94),
                    Colors.transparent,
                  ],
                ),
              ),
              Positioned(
                bottom: height * 0.16,
                left: -20,
                child: _SplashLightTrail(
                  width: width * 0.62,
                  height: 30,
                  angle: 0.26,
                  blurSigma: 10,
                  colors: [
                    AppTheme.brandLavender.withValues(alpha: 0.52),
                    Colors.transparent,
                  ],
                ),
              ),
              Positioned(
                left: width * 0.16,
                right: width * 0.16,
                top: height * 0.16,
                bottom: height * 0.10,
                child: Opacity(
                  opacity: 0.44 + (intensity * 0.10),
                  child: const _SplashClubFigure(),
                ),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppTheme.brandPrimary.withValues(alpha: 0.24),
                        Colors.black.withValues(alpha: 0.20),
                        const Color(0xEE020204),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SplashLightTrail extends StatelessWidget {
  const _SplashLightTrail({
    required this.width,
    required this.height,
    required this.angle,
    required this.blurSigma,
    required this.colors,
  });

  final double width;
  final double height;
  final double angle;
  final double blurSigma;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Transform.rotate(
        angle: angle,
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: colors,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SplashClubFigure extends StatelessWidget {
  const _SplashClubFigure();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: Container(
                width: 108,
                height: 108,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [Color(0xCC24153F), Color(0x0024153F)],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 82,
              left: 24,
              right: 24,
              bottom: 78,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.elliptical(130, 170),
                    bottom: Radius.circular(60),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xDD24153F),
                      const Color(0x99201234),
                      Colors.black.withValues(alpha: 0.16),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Transform.rotate(
                angle: -0.08,
                child: Container(
                  height: 120,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(34),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        const Color(0xAA2A1644),
                        Colors.black.withValues(alpha: 0.22),
                      ],
                    ),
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

class _SplashProgressBar extends StatelessWidget {
  const _SplashProgressBar({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final fill = (0.24 + (progress * 0.76)).clamp(0.24, 1.0);
    return Container(
      width: 168,
      height: 8,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: fill,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: const LinearGradient(
                colors: [AppTheme.brandPrimary, AppTheme.brandGradientEnd],
              ),
              boxShadow: const [
                BoxShadow(
                  color: AppTheme.glowPrimary,
                  blurRadius: 14,
                  offset: Offset(0, 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CariventBrandMark extends StatelessWidget {
  const _CariventBrandMark({required this.scale, required this.glow});

  final double scale;
  final double glow;

  @override
  Widget build(BuildContext context) {
    return Transform.scale(
      scale: scale,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 236,
            height: 236,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppTheme.brandPrimary.withValues(
                    alpha: 0.18 + (glow * 0.18),
                  ),
                  blurRadius: 110,
                  spreadRadius: 4,
                ),
                BoxShadow(
                  color: AppTheme.brandLavender.withValues(
                    alpha: 0.14 + (glow * 0.16),
                  ),
                  blurRadius: 90,
                  spreadRadius: 2,
                ),
              ],
            ),
          ),
          Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppTheme.accentDeepViolet, AppTheme.accentIndigo],
              ),
              border: Border.all(
                color: AppTheme.brandGradientEnd.withValues(alpha: 0.4),
                width: 1.2,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 26,
                  offset: Offset(0, 18),
                ),
              ],
            ),
            padding: const EdgeInsets.all(34),
            child: CustomPaint(painter: _CariventLogoPainter(glow: glow)),
          ),
          Positioned(
            bottom: -18,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.surfaceInteractive.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppTheme.brandGradientEnd.withValues(alpha: 0.34),
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x22000000),
                    blurRadius: 18,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Text(
                'CARIVENT',
                style: GoogleFonts.poppins(
                  color: AppTheme.brandGradientEnd,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CariventLogoPainter extends CustomPainter {
  const _CariventLogoPainter({required this.glow});

  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final bodyRect = Rect.fromLTWH(
      size.width * 0.16,
      size.height * 0.18,
      size.width * 0.68,
      size.height * 0.58,
    );
    final body = RRect.fromRectAndRadius(
      bodyRect,
      Radius.circular(size.width * 0.10),
    );

    canvas.save();
    canvas.translate(size.width * 0.5, size.height * 0.5);
    canvas.rotate(-0.10);
    canvas.translate(-size.width * 0.5, -size.height * 0.5);

    final bodyPath = Path()..addRRect(body);
    canvas.drawShadow(bodyPath, const Color(0x44000000), 12, true);

    final fill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppTheme.brandGradientEnd,
          AppTheme.brandPrimary,
          AppTheme.brandGradientEnd,
        ],
      ).createShader(bodyRect);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.05
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = AppTheme.accentIndigo;

    canvas.drawRRect(body, fill);
    canvas.drawRRect(body, stroke);

    final headerY = bodyRect.top + (bodyRect.height * 0.24);
    final headerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.04
      ..color = AppTheme.accentIndigo
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(bodyRect.left + (size.width * 0.03), headerY),
      Offset(bodyRect.right - (size.width * 0.03), headerY),
      headerPaint,
    );

    final loopFill = Paint()..color = AppTheme.accentDeepViolet;
    final loopStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.04
      ..color = AppTheme.accentIndigo;
    for (final dx in [
      bodyRect.left + (bodyRect.width * 0.26),
      bodyRect.right - (bodyRect.width * 0.26),
    ]) {
      final loopRect = Rect.fromCircle(
        center: Offset(dx, bodyRect.top + (size.height * 0.01)),
        radius: size.width * 0.09,
      );
      final loopPath = Path()
        ..addArc(loopRect, 3.05, 3.15)
        ..lineTo(dx + (size.width * 0.02), bodyRect.top + (size.height * 0.08))
        ..lineTo(dx - (size.width * 0.02), bodyRect.top + (size.height * 0.08))
        ..close();
      canvas.drawPath(loopPath, loopFill);
      canvas.drawPath(loopPath, loopStroke);
    }

    final cellStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.03
      ..strokeJoin = StrokeJoin.round
      ..color = AppTheme.accentIndigo;
    final cellFill = Paint()
      ..color = AppTheme.brandGradientEnd.withValues(alpha: 0.14);
    final cellWidth = bodyRect.width * 0.17;
    final cellHeight = bodyRect.height * 0.16;
    final startX = bodyRect.left + (bodyRect.width * 0.14);
    final startY = bodyRect.top + (bodyRect.height * 0.38);
    final xGap = bodyRect.width * 0.07;
    final yGap = bodyRect.height * 0.08;

    for (var row = 0; row < 2; row++) {
      for (var col = 0; col < 3; col++) {
        final rect = Rect.fromLTWH(
          startX + (col * (cellWidth + xGap)),
          startY + (row * (cellHeight + yGap)),
          cellWidth,
          cellHeight,
        );
        final square = RRect.fromRectAndRadius(
          rect,
          Radius.circular(size.width * 0.035),
        );
        canvas.drawRRect(square, cellFill);
        canvas.drawRRect(square, cellStroke);
      }
    }

    canvas.restore();

    final sparklePaint = Paint()
      ..style = PaintingStyle.fill
      ..color = AppTheme.brandGradientEnd.withValues(
        alpha: 0.86 + (glow * 0.12),
      );
    canvas.drawPath(
      _buildSparkPath(
        Offset(size.width * 0.11, size.height * 0.46),
        size.width * 0.085,
      ),
      sparklePaint,
    );
    canvas.drawPath(
      _buildSparkPath(
        Offset(size.width * 0.89, size.height * 0.42),
        size.width * 0.07,
      ),
      sparklePaint,
    );
  }

  Path _buildSparkPath(Offset center, double radius) {
    return Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(
        center.dx + (radius * 0.18),
        center.dy - (radius * 0.18),
        center.dx + radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + (radius * 0.18),
        center.dy + (radius * 0.18),
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - (radius * 0.18),
        center.dy + (radius * 0.18),
        center.dx - radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - (radius * 0.18),
        center.dy - (radius * 0.18),
        center.dx,
        center.dy - radius,
      )
      ..close();
  }

  @override
  bool shouldRepaint(covariant _CariventLogoPainter oldDelegate) {
    return oldDelegate.glow != glow;
  }
}
