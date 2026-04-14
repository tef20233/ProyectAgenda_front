import 'package:flutter/material.dart';

class SessionExpiredPage extends StatelessWidget {
  const SessionExpiredPage({
    super.key,
    required this.onLoginAgain,
  });

  final Future<void> Function() onLoginAgain;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.timer_off_outlined, size: 48),
                      const SizedBox(height: 12),
                      Text(
                        'Sesión expirada',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Tu token ya no es válido. Inicia sesión nuevamente para continuar.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: onLoginAgain,
                        child: const Text('Ir al login'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}