import 'package:electiva_movil/features/app_shell/presentation/carivent_launch_gate.dart';
import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:electiva_movil/core/ui/not_found_state.dart';
import 'package:flutter/material.dart';

class ElectivaMovilApp extends StatelessWidget {
  const ElectivaMovilApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Carivent',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (context, child) {
        return Stack(
          children: [
            Positioned.fill(
              child: Image.asset(
                'assets/images/disco_vintage_background.png',
                fit: BoxFit.cover,
              ),
            ),
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.15),
              ),
            ),
            if (child != null) child,
          ],
        );
      },
      home: const CariventLaunchGate(),
      onUnknownRoute: (settings) {
        return MaterialPageRoute<void>(
          builder: (context) => AppNotFoundPage(
            title: 'Ruta no disponible',
            description:
                'La ruta "${settings.name ?? '/'}" no existe dentro de Carivent o cambió de lugar.',
            actionLabel: 'Volver al inicio',
            onAction: () {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute<void>(
                  builder: (_) => const CariventLaunchGate(),
                ),
                (_) => false,
              );
            },
            secondaryActionLabel: 'Volver',
            onSecondaryAction: () => Navigator.of(context).maybePop(),
          ),
        );
      },
    );
  }
}
