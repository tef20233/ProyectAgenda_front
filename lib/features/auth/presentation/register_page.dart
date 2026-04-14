import 'package:electiva_movil/features/auth/data/auth_service.dart';
import 'package:electiva_movil/features/auth/presentation/auth_experience_page.dart';
import 'package:flutter/material.dart';

class RegisterPage extends StatelessWidget {
  const RegisterPage({
    super.key,
    required this.authService,
    required this.onLoginSuccess,
    required this.onOpenApiExplorer,
  });

  final AuthService authService;
  final Future<void> Function(AuthLoginResult result) onLoginSuccess;
  final VoidCallback onOpenApiExplorer;

  @override
  Widget build(BuildContext context) {
    return AuthExperiencePage(
      authService: authService,
      onLoginSuccess: onLoginSuccess,
      onOpenApiExplorer: onOpenApiExplorer,
      initialMode: AuthExperienceMode.register,
    );
  }
}
