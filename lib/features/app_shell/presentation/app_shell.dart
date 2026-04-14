import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:electiva_movil/core/deeplink/auth_deep_link.dart';
import 'package:electiva_movil/core/notifications/app_notification_service.dart';
import 'package:electiva_movil/core/session/session_controller.dart';
import 'package:electiva_movil/features/api_explorer/presentation/api_explorer_page.dart';
import 'package:electiva_movil/features/auth/data/auth_service.dart';
import 'package:electiva_movil/features/app_shell/presentation/session_expired_page.dart';
import 'package:electiva_movil/features/auth/presentation/login_page.dart';
import 'package:electiva_movil/features/auth/presentation/register_page.dart';
import 'package:electiva_movil/features/home/presentation/home_page.dart';
import 'package:electiva_movil/features/home/presentation/public_dashboard_page.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';
import 'package:electiva_movil/features/public/data/public_catalog_service.dart';
import 'package:flutter/material.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.sessionController});

  final SessionController sessionController;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  late final SessionController _sessionController;
  final AuthService _authService = AuthService();
  final ModulesService _modulesService = ModulesService();
  final PublicCatalogService _publicCatalogService = PublicCatalogService();
  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _deepLinkSubscription;
  String? _activeDeepLinkFingerprint;
  bool _isHandlingDeepLink = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sessionController = widget.sessionController;
    _setupDeepLinks();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _deepLinkSubscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final session = _sessionController.session;
    if (session == null || !_sessionController.isAuthenticated) {
      return;
    }
    if (state == AppLifecycleState.resumed) {
      unawaited(AppNotificationService.onAppResumed(session));
      return;
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      unawaited(AppNotificationService.onAppBackgrounded(session));
    }
  }

  void _openApiExplorer() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const ApiExplorerPage()));
  }

  Future<void> _openLogin() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LoginPage(
          authService: _authService,
          onLoginSuccess: _handleLoginSuccess,
          onOpenApiExplorer: _openApiExplorer,
        ),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _openRegister() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RegisterPage(
          authService: _authService,
          onLoginSuccess: _handleLoginSuccess,
          onOpenApiExplorer: _openApiExplorer,
        ),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _handleLogout() async {
    final token = _sessionController.token;
    if (token != null && token.isNotEmpty) {
      try {
        await _authService.logout(token: token);
      } catch (_) {}
    }
    await _sessionController.clearSession();
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _handleLoginSuccess(AuthLoginResult result) async {
    await _sessionController.saveSession(result.session);
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _handleLoginAgain() async {
    await _sessionController.clearSession();
  }

  Future<void> _setupDeepLinks() async {
    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        _scheduleDeepLinkHandling(initialUri);
      }
    } catch (_) {}

    _deepLinkSubscription = _appLinks.uriLinkStream.listen((uri) {
      _scheduleDeepLinkHandling(uri);
    });
  }

  void _scheduleDeepLinkHandling(Uri uri) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(_handleDeepLink(uri));
    });
  }

  Future<void> _handleDeepLink(Uri uri) async {
    final payload = parseAuthDeepLink(uri);
    if (payload == null || !mounted) {
      return;
    }

    final fingerprint = '${payload.action.name}:${payload.token}';
    if (_activeDeepLinkFingerprint == fingerprint || _isHandlingDeepLink) {
      return;
    }

    _activeDeepLinkFingerprint = fingerprint;
    _isHandlingDeepLink = true;
    try {
      switch (payload.action) {
        case AuthDeepLinkAction.verifyEmail:
          await _handleVerifyEmailFromLink(payload.token);
          break;
        case AuthDeepLinkAction.resetPassword:
          await _showResetPasswordFromLinkDialog(payload.token);
          break;
        case AuthDeepLinkAction.unknown:
          await _showDeepLinkActionChooser(payload.token);
          break;
      }
    } finally {
      _activeDeepLinkFingerprint = null;
      _isHandlingDeepLink = false;
    }
  }

  void _showSnack(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleVerifyEmailFromLink(String token) async {
    try {
      final message = await _authService.verifyEmail(token: token);
      _showSnack(message);
    } catch (error) {
      _showSnack(error.toString());
    }
  }

  Future<void> _showResetPasswordFromLinkDialog(String token) async {
    final formKey = GlobalKey<FormState>();
    final tokenController = TextEditingController(text: token);
    final passwordController = TextEditingController();
    final confirmController = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Restablecer password'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: tokenController,
                    decoration: const InputDecoration(
                      labelText: 'Token',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? 'Token obligatorio'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Nueva password',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => (value ?? '').trim().length < 8
                        ? 'Minimo 8 caracteres'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: confirmController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Confirmar password',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) =>
                        (value ?? '').trim() != passwordController.text.trim()
                        ? 'No coincide'
                        : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) {
                  return;
                }
                try {
                  final message = await _authService.resetPassword(
                    token: tokenController.text.trim(),
                    newPassword: passwordController.text,
                  );
                  if (!dialogContext.mounted) {
                    return;
                  }
                  Navigator.of(dialogContext).pop();
                  _showSnack(message);
                } catch (error) {
                  _showSnack(error.toString());
                }
              },
              child: const Text('Actualizar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showDeepLinkActionChooser(String token) async {
    final action = await showDialog<AuthDeepLinkAction>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Token detectado'),
          content: const Text(
            'El enlace incluye token. Elige si quieres verificar email o resetear password.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(
                dialogContext,
              ).pop(AuthDeepLinkAction.verifyEmail),
              child: const Text('Verificar email'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(
                dialogContext,
              ).pop(AuthDeepLinkAction.resetPassword),
              child: const Text('Resetear password'),
            ),
          ],
        );
      },
    );

    if (action == AuthDeepLinkAction.verifyEmail) {
      await _handleVerifyEmailFromLink(token);
      return;
    }
    if (action == AuthDeepLinkAction.resetPassword) {
      await _showResetPasswordFromLinkDialog(token);
    }
  }

  bool _usesAssistantExperience() {
    if (_sessionController.isAdmin) {
      return false;
    }

    const managerPermissions = <String>{
      'CREATE_SITE',
      'UPDATE_SITE',
      'DELETE_SITE',
      'CREATE_EVENT',
      'UPDATE_EVENT',
      'DELETE_EVENT',
      'CREATE_AGENDA',
      'UPDATE_AGENDA',
      'DELETE_AGENDA',
      'VALIDATE_TICKET',
      'CREATE_NOTIFICATION',
      'CREATE_SURVEY',
      'READ_SURVEY_RESPONSES',
      'READ_ROLES',
      'READ_PERMISSIONS',
      'CREATE_ROLE',
      'UPDATE_ROLE',
      'DELETE_ROLE',
      'CREATE_PERMISSION',
      'ASSIGN_PERMISSION_TO_ROLE',
    };

    for (final permission in managerPermissions) {
      if (_sessionController.hasPermission(permission)) {
        return false;
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _sessionController,
      builder: (context, _) {
        if (!_sessionController.isReady) {
          return const SizedBox.expand();
        }

        if (_sessionController.isSessionExpired) {
          return SessionExpiredPage(onLoginAgain: _handleLoginAgain);
        }

        if (_sessionController.isAuthenticated) {
          final sessionUserId = _sessionController.session?.userId ?? 'auth';
          final sessionScopeKey =
              '$sessionUserId-${_sessionController.token?.hashCode ?? 0}';
          if (_usesAssistantExperience()) {
            return PublicDashboardPage(
              key: ValueKey<String>('public-auth-$sessionScopeKey'),
              publicCatalogService: _publicCatalogService,
              modulesService: _modulesService,
              onOpenLogin: _openLogin,
              onOpenRegister: _openRegister,
              sessionController: _sessionController,
              onLogout: _handleLogout,
            );
          }

          return HomePage(
            key: ValueKey<String>('home-auth-$sessionScopeKey'),
            sessionController: _sessionController,
            modulesService: _modulesService,
            onLogout: _handleLogout,
          );
        }

        return PublicDashboardPage(
          key: const ValueKey<String>('public-guest'),
          publicCatalogService: _publicCatalogService,
          modulesService: _modulesService,
          onOpenLogin: _openLogin,
          onOpenRegister: _openRegister,
        );
      },
    );
  }
}
