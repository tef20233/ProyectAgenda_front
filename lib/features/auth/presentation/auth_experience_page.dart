import 'dart:math' as math;
import 'dart:ui';

import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:electiva_movil/features/auth/data/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

enum AuthExperienceMode { login, register }

class AuthExperiencePage extends StatefulWidget {
  const AuthExperiencePage({
    super.key,
    required this.authService,
    required this.onLoginSuccess,
    required this.onOpenApiExplorer,
    this.initialMode = AuthExperienceMode.login,
  });

  final AuthService authService;
  final Future<void> Function(AuthLoginResult result) onLoginSuccess;
  final VoidCallback onOpenApiExplorer;
  final AuthExperienceMode initialMode;

  @override
  State<AuthExperiencePage> createState() => _AuthExperiencePageState();
}

class _AuthExperiencePageState extends State<AuthExperiencePage> {
  static const bool _showManualTokenActions = false;

  static const Color _pageBackground = Color(0xFF100E0C);
  static const Color _panelColor = Color(0xED17140F);
  static const Color _panelStroke = Color(0x24F4DFC0);
  static const Color _softWhite = Color(0xFFF8F3E8);
  static const Color _mutedText = Color(0xFFAFA493);
  static const Color _primaryViolet = Color(0xFFFF9E1A);
  static const Color _primaryBlue = Color(0xFFD8FF45);
  static const Color _accentCyan = Color(0xFFFFD166);
  static const Color _fieldFill = Color(0xFF17130F);
  static const Color _fieldBorder = Color(0x24FFF2DD);
  static const Color _fieldBorderStrong = Color(0x66D8FF45);
  static const Color _danger = Color(0xFFFF7D8F);
  static const Color _success = Color(0xFFB6ED31);

  final _loginFormKey = GlobalKey<FormState>();
  final _registerFormKey = GlobalKey<FormState>();

  final _loginEmailController = TextEditingController();
  final _loginPasswordController = TextEditingController();
  final _registerNameController = TextEditingController();
  final _registerEmailController = TextEditingController();
  final _registerPasswordController = TextEditingController();
  final _registerConfirmController = TextEditingController();

  late AuthExperienceMode _mode;
  bool _loginLoading = false;
  bool _registerLoading = false;
  String? _loginError;
  String? _registerError;
  String? _registerSuccess;
  String? _authNotice;
  _StatusCardTone? _authNoticeTone;
  bool _authNoticeLoading = false;
  List<String> _registerValidationErrors = const [];

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
  }

  @override
  void dispose() {
    _loginEmailController.dispose();
    _loginPasswordController.dispose();
    _registerNameController.dispose();
    _registerEmailController.dispose();
    _registerPasswordController.dispose();
    _registerConfirmController.dispose();
    super.dispose();
  }

  bool _isValidEmail(String value) {
    final email = value.trim();
    return email.isNotEmpty && email.contains('@');
  }

  bool _isLikelyUnverifiedError() {
    final error = (_loginError ?? '').toLowerCase();
    return error.contains('verify') ||
        error.contains('verific') ||
        error.contains('email no verificado');
  }

  void _setMode(AuthExperienceMode mode) {
    if (_mode == mode) {
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _mode = mode;
      _loginError = null;
      _registerError = null;
      _authNotice = null;
      _authNoticeTone = null;
    });
  }

  void _showSnack(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _setAuthNotice(String message, _StatusCardTone tone) {
    if (!mounted) {
      return;
    }
    setState(() {
      _authNotice = message;
      _authNoticeTone = tone;
    });
  }

  Future<void> _waitForUiToSettle() async {
    await Future<void>.delayed(Duration.zero);
    await WidgetsBinding.instance.endOfFrame;
  }

  void _useDemoAccount() {
    setState(() {
      _loginEmailController.text = 'admin@email.com';
      _loginPasswordController.text = '123456';
      _loginError = null;
    });
  }

  Future<void> _submitLogin() async {
    if (!_loginFormKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _loginLoading = true;
      _loginError = null;
      _authNotice = null;
      _authNoticeTone = null;
    });

    try {
      final result = await widget.authService.loginAndResolveSession(
        email: _loginEmailController.text,
        password: _loginPasswordController.text,
      );
      await widget.onLoginSuccess(result);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop();
    } catch (error) {
      setState(() {
        _loginError = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _loginLoading = false;
        });
      }
    }
  }

  Future<void> _submitRegister() async {
    if (!_registerFormKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _registerLoading = true;
      _registerError = null;
      _registerSuccess = null;
      _registerValidationErrors = const [];
      _authNotice = null;
      _authNoticeTone = null;
    });

    try {
      final message = await widget.authService.register(
        name: _registerNameController.text,
        email: _registerEmailController.text,
        password: _registerPasswordController.text,
      );
      setState(() {
        _registerSuccess = message;
        _loginEmailController.text = _registerEmailController.text.trim();
      });
    } catch (error) {
      setState(() {
        if (error is ApiException) {
          _registerError = error.message;
          _registerValidationErrors = _extractValidationErrors(error.details);
        } else {
          _registerError = error.toString();
          _registerValidationErrors = const [];
        }
      });
    } finally {
      if (mounted) {
        setState(() {
          _registerLoading = false;
        });
      }
    }
  }

  Future<void> _resendVerification() async {
    final email = _registerEmailController.text.trim();
    if (!_isValidEmail(email)) {
      _setAuthNotice(
        'Ingresa un email valido para reenviar verificacion.',
        _StatusCardTone.error,
      );
      return;
    }
    try {
      final message = await widget.authService.resendEmailVerification(
        email: email,
      );
      _setAuthNotice(message, _StatusCardTone.success);
    } catch (error) {
      _setAuthNotice(error.toString(), _StatusCardTone.error);
    }
  }

  Future<T?> _showFramedDialog<T>({
    required String title,
    String? subtitle,
    required IconData icon,
    required Widget content,
    required List<Widget> Function(BuildContext dialogContext) actionsBuilder,
  }) {
    return showDialog<T>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: Container(
                decoration: BoxDecoration(
                  color: _panelColor,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: _panelStroke),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x66040A14),
                      blurRadius: 42,
                      offset: Offset(0, 24),
                    ),
                  ],
                ),
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 44,
                      width: 44,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: const LinearGradient(
                          colors: [_primaryBlue, _primaryViolet],
                        ),
                      ),
                      child: Icon(icon, color: Colors.white, size: 20),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      style: GoogleFonts.spaceGrotesk(
                        color: _softWhite,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        subtitle,
                        style: GoogleFonts.inter(
                          color: _mutedText,
                          fontSize: 14,
                          height: 1.45,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    content,
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      alignment: WrapAlignment.end,
                      children: actionsBuilder(dialogContext),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openRequestPasswordResetDialog() async {
    final email = _loginEmailController.text.trim();
    if (_authNoticeLoading) {
      return;
    }
    if (!_isValidEmail(email)) {
      _setAuthNotice(
        'Escribe un email valido en el campo de acceso para recuperar tu clave.',
        _StatusCardTone.error,
      );
      return;
    }

    setState(() {
      _authNoticeLoading = true;
      _authNotice = null;
      _authNoticeTone = null;
    });

    try {
      final message = await widget.authService.requestPasswordReset(email: email);
      _setAuthNotice(message, _StatusCardTone.success);
    } catch (error) {
      _setAuthNotice(error.toString(), _StatusCardTone.error);
    } finally {
      if (mounted) {
        setState(() {
          _authNoticeLoading = false;
        });
      }
    }
  }

  Future<void> _openResetPasswordDialog() async {
    final formKey = GlobalKey<FormState>();
    final tokenController = TextEditingController();
    final passwordController = TextEditingController();
    final confirmController = TextEditingController();
    final message = await _showFramedDialog<String?>(
      title: 'Restablecer clave',
      subtitle: 'Usa el token recibido para definir una nueva clave.',
      icon: Icons.password_rounded,
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PremiumTextField(
              controller: tokenController,
              label: 'Token',
              hint: 'Pega el token aqui',
              icon: Icons.key_rounded,
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Token obligatorio' : null,
            ),
            const SizedBox(height: 14),
            _PremiumTextField(
              controller: passwordController,
              label: 'Nueva clave',
              hint: 'Minimo 8 caracteres',
              icon: Icons.lock_outline_rounded,
              obscureText: true,
              validator: (value) => (value ?? '').trim().length < 8
                  ? 'Minimo 8 caracteres'
                  : null,
            ),
            const SizedBox(height: 14),
            _PremiumTextField(
              controller: confirmController,
              label: 'Confirmar clave',
              hint: 'Repite la clave',
              icon: Icons.verified_user_outlined,
              obscureText: true,
              validator: (value) =>
                  (value ?? '').trim() != passwordController.text.trim()
                  ? 'No coincide'
                  : null,
            ),
          ],
        ),
      ),
      actionsBuilder: (dialogContext) => [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cancelar'),
        ),
        _DialogFilledButton(
          label: 'Actualizar',
          onPressed: () async {
            if (!formKey.currentState!.validate()) {
              return;
            }
            try {
              final message = await widget.authService.resetPassword(
                token: tokenController.text.trim(),
                newPassword: passwordController.text,
              );
              if (!mounted || !dialogContext.mounted) {
                return;
              }
              Navigator.of(dialogContext).pop(message);
            } catch (error) {
              _showSnack(error.toString());
            }
          },
        ),
      ],
    );
    await _waitForUiToSettle();
    tokenController.dispose();
    passwordController.dispose();
    confirmController.dispose();
    if (!mounted) {
      return;
    }
    if (message != null) {
      _showSnack(message);
    }
  }

  Future<void> _openRequestEmailVerificationDialog({
    bool resendAlias = false,
  }) async {
    final email = (_mode == AuthExperienceMode.login
            ? _loginEmailController.text
            : _registerEmailController.text)
        .trim();
    if (_authNoticeLoading) {
      return;
    }
    if (!_isValidEmail(email)) {
      _setAuthNotice(
        'Escribe un email valido para solicitar la verificacion.',
        _StatusCardTone.error,
      );
      return;
    }

    setState(() {
      _authNoticeLoading = true;
      _authNotice = null;
      _authNoticeTone = null;
    });

    try {
      final message = resendAlias
          ? await widget.authService.resendEmailVerification(email: email)
          : await widget.authService.requestEmailVerification(email: email);
      _setAuthNotice(message, _StatusCardTone.success);
    } catch (error) {
      _setAuthNotice(error.toString(), _StatusCardTone.error);
    } finally {
      if (mounted) {
        setState(() {
          _authNoticeLoading = false;
        });
      }
    }
  }

  Future<void> _openVerifyEmailDialog() async {
    final formKey = GlobalKey<FormState>();
    final tokenController = TextEditingController();
    final message = await _showFramedDialog<String?>(
      title: 'Verificar email',
      subtitle: 'Introduce el token de verificacion para activar tu cuenta.',
      icon: Icons.mark_email_read_outlined,
      content: Form(
        key: formKey,
        child: _PremiumTextField(
          controller: tokenController,
          label: 'Token de verificacion',
          hint: 'Pega el token aqui',
          icon: Icons.key_rounded,
          validator: (value) =>
              (value ?? '').trim().isEmpty ? 'Token obligatorio' : null,
        ),
      ),
      actionsBuilder: (dialogContext) => [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cancelar'),
        ),
        _DialogFilledButton(
          label: 'Verificar',
          onPressed: () async {
            if (!formKey.currentState!.validate()) {
              return;
            }
            try {
              final message = await widget.authService.verifyEmail(
                token: tokenController.text.trim(),
              );
              if (!mounted || !dialogContext.mounted) {
                return;
              }
              Navigator.of(dialogContext).pop(message);
            } catch (error) {
              _showSnack(error.toString());
            }
          },
        ),
      ],
    );
    await _waitForUiToSettle();
    tokenController.dispose();
    if (!mounted) {
      return;
    }
    if (message != null) {
      _showSnack(message);
    }
  }

  List<String> _extractValidationErrors(dynamic details) {
    final result = <String>[];

    void addMessage(dynamic field, dynamic message) {
      final rawMessage = message?.toString().trim();
      if (rawMessage == null || rawMessage.isEmpty) {
        return;
      }
      final rawField = field?.toString().trim();
      if (rawField != null && rawField.isNotEmpty) {
        result.add('$rawField: $rawMessage');
      } else {
        result.add(rawMessage);
      }
    }

    void parseList(List<dynamic> list) {
      for (final item in list) {
        if (item is Map) {
          addMessage(item['field'] ?? item['path'], item['message']);
          continue;
        }
        addMessage(null, item);
      }
    }

    if (details is Map) {
      final data = details['data'];
      if (data is List) {
        parseList(data);
      } else if (data is Map) {
        for (final entry in data.entries) {
          final value = entry.value;
          if (value is List) {
            for (final item in value) {
              addMessage(entry.key, item);
            }
          } else {
            addMessage(entry.key, value);
          }
        }
      }
    } else if (details is List) {
      parseList(details);
    }

    return result.toSet().toList();
  }

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: _pageBackground,
      body: Stack(
        children: [
          Positioned.fill(child: _AuthBackground(mode: _mode)),
          SafeArea(
            child: AnimatedPadding(
              duration: 250.ms,
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.only(bottom: keyboardInset > 0 ? 12 : 0),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 390;
                  return Center(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        compact ? 14 : 20,
                        compact ? 14 : 18,
                        compact ? 14 : 20,
                        24,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                if (canPop)
                                  _TopChromeButton(
                                    icon: Icons.arrow_back_rounded,
                                    tooltip: 'Volver',
                                    onPressed: () => Navigator.of(context).pop(),
                                  )
                                else
                                  SizedBox(width: compact ? 42 : 48),
                                const Spacer(),
                                compact
                                    ? _TopChromeButton(
                                        icon: Icons.code_rounded,
                                        tooltip: 'Herramientas',
                                        onPressed: widget.onOpenApiExplorer,
                                      )
                                    : _TopChromePill(
                                        icon: Icons.code_rounded,
                                        label: 'Herramientas',
                                        onPressed: widget.onOpenApiExplorer,
                                      ),
                              ],
                            ),
                            SizedBox(height: compact ? 14 : 18),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(
                                compact ? 26 : 32,
                              ),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: _panelColor,
                                    gradient: const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color(0xF217130F),
                                        Color(0xEE15120F),
                                        Color(0xF019150F),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      compact ? 26 : 32,
                                    ),
                                    border: Border.all(color: _panelStroke),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x7805080D),
                                        blurRadius: 58,
                                        offset: Offset(0, 30),
                                      ),
                                    ],
                                  ),
                                  child: Stack(
                                    children: [
                                      Positioned(
                                        top: -28,
                                        right: -18,
                                        child: IgnorePointer(
                                          child: _BackdropStripeCircle(
                                            size: compact ? 120 : 150,
                                            fillColor: const Color(0x168FF7FF),
                                            stripeColor: const Color(0x66FBE36D),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        left: -52,
                                        bottom: -72,
                                        child: IgnorePointer(
                                          child: _GlowOrb(
                                            size: compact ? 170 : 220,
                                            color: const Color(0x16FF8A1E),
                                            pulseDelay: Duration.zero,
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: EdgeInsets.fromLTRB(
                                          compact ? 16 : 22,
                                          compact ? 18 : 22,
                                          compact ? 16 : 22,
                                          18,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            _BrandRow(mode: _mode),
                                            SizedBox(height: compact ? 18 : 22),
                                            _AuthModeSwitcher(
                                              mode: _mode,
                                              onModeChanged: _setMode,
                                            ),
                                            SizedBox(height: compact ? 20 : 24),
                                            _AuthHeader(mode: _mode),
                                            SizedBox(height: compact ? 20 : 24),
                                            AnimatedSwitcher(
                                              duration: 430.ms,
                                              switchInCurve: Curves.easeOutCubic,
                                              switchOutCurve: Curves.easeInCubic,
                                              layoutBuilder: (
                                                currentChild,
                                                previousChildren,
                                              ) {
                                                return Stack(
                                                  alignment: Alignment.topCenter,
                                                  children: [
                                                    ...previousChildren,
                                                    ?currentChild,
                                                  ],
                                                );
                                              },
                                              transitionBuilder:
                                                  (child, animation) {
                                                    final offset =
                                                        Tween<Offset>(
                                                          begin: const Offset(
                                                            0,
                                                            0.06,
                                                          ),
                                                          end: Offset.zero,
                                                        ).animate(
                                                          CurvedAnimation(
                                                            parent: animation,
                                                            curve: Curves
                                                                .easeOutCubic,
                                                          ),
                                                        );
                                                    final fade =
                                                        CurvedAnimation(
                                                          parent: animation,
                                                          curve: Curves
                                                              .easeOutCubic,
                                                        );
                                                    return FadeTransition(
                                                      opacity: fade,
                                                      child: SlideTransition(
                                                        position: offset,
                                                        child: ScaleTransition(
                                                          scale: Tween<double>(
                                                            begin: 0.98,
                                                            end: 1,
                                                          ).animate(fade),
                                                          child: child,
                                                        ),
                                                      ),
                                                    );
                                                  },
                                              child:
                                                  _mode ==
                                                      AuthExperienceMode.login
                                                  ? _buildLoginForm()
                                                  : _buildRegisterForm(),
                                            ),
                                            const SizedBox(height: 18),
                                            const Divider(
                                              color: Color(0x14FFFFFF),
                                              height: 1,
                                            ),
                                            const SizedBox(height: 14),
                                            Text(
                                              'Al continuar aceptas terminos y politica de privacidad.',
                                              textAlign: TextAlign.center,
                                              style: GoogleFonts.inter(
                                                color: _mutedText.withValues(
                                                  alpha: 0.82,
                                                ),
                                                fontSize: 12,
                                                height: 1.45,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                                .animate()
                                .fadeIn(duration: 520.ms)
                                .scale(
                                  begin: const Offset(0.965, 0.965),
                                  end: const Offset(1, 1),
                                  duration: 620.ms,
                                  curve: Curves.easeOutCubic,
                                ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginForm() {
    return Form(
      key: _loginFormKey,
      child: Column(
        key: const ValueKey('login-form'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _HintCard(
            title: 'Entrada demo',
            body:
                'Si estas probando el entorno local, puedes cargar una cuenta lista para entrar.',
            actionLabel: 'Usar cuenta demo',
            onPressed: _useDemoAccount,
          ).animate().fadeIn(delay: 30.ms, duration: 320.ms).moveY(begin: 10),
          const SizedBox(height: 18),
          _PremiumTextField(
            controller: _loginEmailController,
            label: 'Email',
            hint: 'tu@email.com',
            icon: Icons.alternate_email_rounded,
            keyboardType: TextInputType.emailAddress,
            validator: (value) {
              final email = value?.trim() ?? '';
              if (email.isEmpty) {
                return 'El email es obligatorio';
              }
              if (!email.contains('@')) {
                return 'Email invalido';
              }
              return null;
            },
          ).animate().fadeIn(delay: 80.ms, duration: 320.ms).moveY(begin: 12),
          const SizedBox(height: 14),
          _PremiumTextField(
            controller: _loginPasswordController,
            label: 'Clave',
            hint: 'Tu clave',
            icon: Icons.lock_outline_rounded,
            obscureText: true,
            validator: (value) {
              if ((value ?? '').isEmpty) {
                return 'La password es obligatoria';
              }
              return null;
            },
            onFieldSubmitted: (_) => _loginLoading ? null : _submitLogin(),
          ).animate().fadeIn(delay: 140.ms, duration: 320.ms).moveY(begin: 12),
          const SizedBox(height: 18),
          _PrimaryAuthButton(
            label: 'Entrar',
            loadingLabel: 'Ingresando',
            isLoading: _loginLoading,
            onPressed: _submitLogin,
          ).animate().fadeIn(delay: 180.ms, duration: 320.ms).moveY(begin: 12),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              _AuthLink(
                label: _authNoticeLoading
                    ? 'Enviando...'
                    : 'Olvide mi password',
                onPressed: _authNoticeLoading
                    ? () {}
                    : _openRequestPasswordResetDialog,
              ),
              _AuthLink(
                label: _authNoticeLoading
                    ? 'Procesando...'
                    : 'Solicitar verificacion',
                onPressed: _authNoticeLoading
                    ? () {}
                    : _openRequestEmailVerificationDialog,
              ),
              if (_showManualTokenActions)
                _AuthLink(
                  label: 'Ya tengo token reset',
                  onPressed: _openResetPasswordDialog,
                ),
              if (_showManualTokenActions)
                _AuthLink(
                  label: 'Verificar token',
                  onPressed: _openVerifyEmailDialog,
              ),
            ],
          ).animate().fadeIn(delay: 220.ms, duration: 320.ms).moveY(begin: 12),
          if (_authNotice != null && _mode == AuthExperienceMode.login) ...[
            const SizedBox(height: 16),
            _StatusCard(
              tone: _authNoticeTone ?? _StatusCardTone.success,
              title: _authNoticeTone == _StatusCardTone.error
                  ? 'No fue posible completar la solicitud'
                  : 'Solicitud enviada',
              body: _authNotice!,
            ).animate().fadeIn(duration: 260.ms).moveY(begin: 8),
          ],
          if (_loginError != null) ...[
            const SizedBox(height: 16),
            _StatusCard(
              tone: _StatusCardTone.error,
              title: 'No fue posible ingresar',
              body: _loginError!,
              actions: _isLikelyUnverifiedError()
                  ? [
                      _InlineAction(
                        label: 'Reenviar verificacion',
                        onPressed: () {
                          _openRequestEmailVerificationDialog(
                            resendAlias: true,
                          );
                        },
                      ),
                      if (_showManualTokenActions)
                        _InlineAction(
                          label: 'Ingresar token',
                          onPressed: _openVerifyEmailDialog,
                        ),
                    ]
                  : const [],
            ).animate().fadeIn(duration: 260.ms).moveY(begin: 8),
          ],
          const SizedBox(height: 12),
          _BottomModePrompt(
            title: 'Nuevo por aqui?',
            action: 'Crear cuenta',
            onPressed: () => _setMode(AuthExperienceMode.register),
          ).animate().fadeIn(delay: 260.ms, duration: 320.ms).moveY(begin: 12),
        ],
      ),
    );
  }

  Widget _buildRegisterForm() {
    return Form(
      key: _registerFormKey,
      child: Column(
        key: const ValueKey('register-form'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PremiumTextField(
            controller: _registerNameController,
            label: 'Nombre',
            hint: 'Como aparecera tu cuenta',
            icon: Icons.badge_outlined,
            validator: (value) {
              final trimmed = (value ?? '').trim();
              if (trimmed.isEmpty) {
                return 'El nombre es obligatorio';
              }
              if (trimmed.length < 3) {
                return 'Minimo 3 caracteres';
              }
              return null;
            },
          ).animate().fadeIn(delay: 40.ms, duration: 320.ms).moveY(begin: 12),
          const SizedBox(height: 14),
          _PremiumTextField(
            controller: _registerEmailController,
            label: 'Email',
            hint: 'tu@email.com',
            icon: Icons.alternate_email_rounded,
            keyboardType: TextInputType.emailAddress,
            validator: (value) {
              final email = value?.trim() ?? '';
              if (email.isEmpty) {
                return 'El email es obligatorio';
              }
              if (!email.contains('@')) {
                return 'Email invalido';
              }
              return null;
            },
          ).animate().fadeIn(delay: 100.ms, duration: 320.ms).moveY(begin: 12),
          const SizedBox(height: 14),
          _PremiumTextField(
            controller: _registerPasswordController,
            label: 'Clave',
            hint: 'Minimo 8 caracteres',
            icon: Icons.lock_outline_rounded,
            obscureText: true,
            validator: (value) => (value ?? '').trim().length < 8
                ? 'Minimo 8 caracteres'
                : null,
          ).animate().fadeIn(delay: 160.ms, duration: 320.ms).moveY(begin: 12),
          const SizedBox(height: 14),
          _PremiumTextField(
            controller: _registerConfirmController,
            label: 'Confirmar password',
            hint: 'Repite tu password',
            icon: Icons.verified_user_outlined,
            obscureText: true,
            validator: (value) {
              if ((value ?? '') != _registerPasswordController.text) {
                return 'Las passwords no coinciden';
              }
              return null;
            },
            onFieldSubmitted: (_) => _registerLoading ? null : _submitRegister(),
          ).animate().fadeIn(delay: 220.ms, duration: 320.ms).moveY(begin: 12),
          const SizedBox(height: 18),
          _PrimaryAuthButton(
            label: 'Crear cuenta',
            loadingLabel: 'Registrando',
            isLoading: _registerLoading,
            onPressed: _submitRegister,
          ).animate().fadeIn(delay: 260.ms, duration: 320.ms).moveY(begin: 12),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              _AuthLink(
                label: _authNoticeLoading
                    ? 'Procesando...'
                    : 'Reenviar verificacion',
                onPressed: _authNoticeLoading ? () {} : _resendVerification,
              ),
              if (_showManualTokenActions)
                _AuthLink(
                  label: 'Verificar token',
                  onPressed: _openVerifyEmailDialog,
              ),
            ],
          ).animate().fadeIn(delay: 300.ms, duration: 320.ms).moveY(begin: 12),
          if (_authNotice != null && _mode == AuthExperienceMode.register) ...[
            const SizedBox(height: 16),
            _StatusCard(
              tone: _authNoticeTone ?? _StatusCardTone.success,
              title: _authNoticeTone == _StatusCardTone.error
                  ? 'No fue posible completar la solicitud'
                  : 'Solicitud enviada',
              body: _authNotice!,
            ).animate().fadeIn(duration: 260.ms).moveY(begin: 8),
          ],
          if (_registerSuccess != null) ...[
            const SizedBox(height: 16),
            _StatusCard(
              tone: _StatusCardTone.success,
              title: 'Cuenta creada',
              body:
                  '$_registerSuccess\n\nRevisa tu correo para verificar la cuenta antes de entrar.',
              actions: [
                _InlineAction(
                  label: 'Ir a entrar',
                  onPressed: () => _setMode(AuthExperienceMode.login),
                ),
                _InlineAction(
                  label: 'Reenviar verificacion',
                  onPressed: _resendVerification,
                ),
              ],
            ).animate().fadeIn(duration: 260.ms).moveY(begin: 8),
          ],
          if (_registerError != null) ...[
            const SizedBox(height: 16),
            _StatusCard(
              tone: _StatusCardTone.error,
              title: 'No pudimos crear la cuenta',
              body: _registerError!,
              bulletMessages: _registerValidationErrors,
            ).animate().fadeIn(duration: 260.ms).moveY(begin: 8),
          ],
          const SizedBox(height: 12),
          _BottomModePrompt(
            title: 'Ya tienes acceso?',
            action: 'Entrar',
            onPressed: () => _setMode(AuthExperienceMode.login),
          ).animate().fadeIn(delay: 340.ms, duration: 320.ms).moveY(begin: 12),
        ],
      ),
    );
  }
}

class _AuthBackground extends StatelessWidget {
  const _AuthBackground({required this.mode});

  final AuthExperienceMode mode;

  @override
  Widget build(BuildContext context) {
    final topGlow = mode == AuthExperienceMode.login
        ? const Color(0x26D8FF45)
        : const Color(0x1EFFE066);
    final lowerGlow = mode == AuthExperienceMode.login
        ? const Color(0x18FF9B2A)
        : const Color(0x16FFB43A);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            mode == AuthExperienceMode.login
                ? const Color(0xFF090806)
                : const Color(0xFF0D0A07),
            const Color(0xFF14110C),
            const Color(0xFF080806),
          ],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -70,
            left: -74,
            child: IgnorePointer(
              child: Opacity(
                opacity: mode == AuthExperienceMode.login ? 0.94 : 0.78,
                child: const _BackdropBurst(
                  size: 210,
                  color: Color(0xFFF68B1F),
                ),
              ),
            ),
          ),
          Positioned(
            right: -44,
            top: 96,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.92,
                child: const _BackdropStripeCircle(
                  size: 220,
                  fillColor: Color(0x26FF5A5F),
                  stripeColor: Color(0xD6FFC857),
                ),
              ),
            ),
          ),
          Positioned(
            right: -42,
            bottom: -36,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.88,
                child: const _BackdropBurst(
                  size: 150,
                  color: Color(0xFF2E68FF),
                ),
              ),
            ),
          ),
          AnimatedPositioned(
            duration: 600.ms,
            curve: Curves.easeInOutCubic,
            top: mode == AuthExperienceMode.login ? -110 : -80,
            left: mode == AuthExperienceMode.login ? -70 : 10,
            child: _GlowOrb(
              size: 260,
              color: topGlow,
              pulseDelay: 0.ms,
            ),
          ),
          AnimatedPositioned(
            duration: 700.ms,
            curve: Curves.easeInOutCubic,
            right: mode == AuthExperienceMode.login ? -80 : -20,
            top: mode == AuthExperienceMode.login ? 160 : 110,
            child: _GlowOrb(
              size: 230,
              color: const Color(0x223C7CFF),
              pulseDelay: 120.ms,
            ),
          ),
          AnimatedPositioned(
            duration: 650.ms,
            curve: Curves.easeInOutCubic,
            right: mode == AuthExperienceMode.login ? -40 : -90,
            bottom: mode == AuthExperienceMode.login ? -120 : -90,
            child: _GlowOrb(
              size: 290,
              color: lowerGlow,
              pulseDelay: 240.ms,
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _GridPainter(
                  color: Colors.white.withValues(alpha: 0.025),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({
    required this.size,
    required this.color,
    required this.pulseDelay,
  });

  final double size;
  final Color color;
  final Duration pulseDelay;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        height: size,
        width: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color,
              color.withValues(alpha: color.a * 0.45),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      )
          .animate(
            onPlay: (controller) => controller.repeat(reverse: true),
            delay: pulseDelay,
          )
          .scale(
            begin: const Offset(0.94, 0.94),
            end: const Offset(1.04, 1.04),
            duration: 5.seconds,
            curve: Curves.easeInOutSine,
          )
          .fade(
            begin: 0.76,
            end: 1,
            duration: 5.seconds,
            curve: Curves.easeInOutSine,
          ),
    );
  }
}

class _BackdropBurst extends StatelessWidget {
  const _BackdropBurst({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: size,
      width: size,
      child: CustomPaint(painter: _BackdropBurstPainter(color: color)),
    );
  }
}

class _BackdropBurstPainter extends CustomPainter {
  const _BackdropBurstPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.34;
    final circlePaint = Paint()..color = color;
    canvas.drawCircle(center, radius, circlePaint);

    final rayPaint = Paint()
      ..color = color
      ..strokeWidth = size.shortestSide * 0.04
      ..strokeCap = StrokeCap.round;

    for (var index = 0; index < 12; index++) {
      final angle = (index / 12) * math.pi * 2;
      final start = Offset(
        center.dx + (radius + size.shortestSide * 0.05) * math.cos(angle),
        center.dy + (radius + size.shortestSide * 0.05) * math.sin(angle),
      );
      final end = Offset(
        center.dx + (radius + size.shortestSide * 0.18) * math.cos(angle),
        center.dy + (radius + size.shortestSide * 0.18) * math.sin(angle),
      );
      canvas.drawLine(start, end, rayPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _BackdropBurstPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _BackdropStripeCircle extends StatelessWidget {
  const _BackdropStripeCircle({
    required this.size,
    required this.fillColor,
    required this.stripeColor,
  });

  final double size;
  final Color fillColor;
  final Color stripeColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: size,
      width: size,
      child: CustomPaint(
        painter: _BackdropStripeCirclePainter(
          fillColor: fillColor,
          stripeColor: stripeColor,
        ),
      ),
    );
  }
}

class _BackdropStripeCirclePainter extends CustomPainter {
  const _BackdropStripeCirclePainter({
    required this.fillColor,
    required this.stripeColor,
  });

  final Color fillColor;
  final Color stripeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;
    final fillPaint = Paint()..color = fillColor;
    canvas.drawCircle(center, radius, fillPaint);

    canvas.save();
    canvas.clipPath(Path()..addOval(rect));

    final stripePaint = Paint()
      ..color = stripeColor
      ..strokeWidth = size.shortestSide * 0.075
      ..strokeCap = StrokeCap.round;

    final top = size.height * 0.24;
    final spacing = size.height * 0.13;
    final left = size.width * 0.18;
    final right = size.width * 0.82;
    for (var index = 0; index < 5; index++) {
      final y = top + (spacing * index);
      canvas.drawLine(Offset(left, y), Offset(right, y), stripePaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BackdropStripeCirclePainter oldDelegate) {
    return oldDelegate.fillColor != fillColor ||
        oldDelegate.stripeColor != stripeColor;
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    const spacing = 48.0;
    for (double x = 0; x <= size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y <= size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class _BrandRow extends StatelessWidget {
  const _BrandRow({required this.mode});

  final AuthExperienceMode mode;

  @override
  Widget build(BuildContext context) {
    final badgeColor = mode == AuthExperienceMode.login
        ? const Color(0xFF2A3310)
        : const Color(0xFF2E2414);

    return Row(
      children: [
        Container(
          height: 62,
          width: 62,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                _AuthExperiencePageState._primaryBlue,
                _AuthExperiencePageState._primaryViolet,
              ],
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x3AD8FF45),
                blurRadius: 30,
                offset: Offset(0, 14),
              ),
            ],
          ),
          child: const Icon(
            Icons.auto_awesome_rounded,
            color: _AuthExperiencePageState._pageBackground,
            size: 26,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Acceso Carivent',
                style: GoogleFonts.spaceGrotesk(
                  color: _AuthExperiencePageState._softWhite,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: Text(
                  mode == AuthExperienceMode.login
                      ? 'Entrada club'
                      : 'Cuenta nueva',
                  style: GoogleFonts.inter(
                    color: mode == AuthExperienceMode.login
                        ? _AuthExperiencePageState._primaryBlue
                        : const Color(0xFFFFC56E),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AuthModeSwitcher extends StatelessWidget {
  const _AuthModeSwitcher({
    required this.mode,
    required this.onModeChanged,
  });

  final AuthExperienceMode mode;
  final ValueChanged<AuthExperienceMode> onModeChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final thumbWidth = (width - 8) / 2;

        return Container(
          height: 60,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFF1D1813),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: const Color(0x24FFF2DD),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x18000000),
                blurRadius: 18,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Stack(
            children: [
              AnimatedPositioned(
                duration: 320.ms,
                curve: Curves.easeInOutCubic,
                left: mode == AuthExperienceMode.login ? 0 : thumbWidth,
                child: Container(
                  width: thumbWidth,
                  height: 52,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: const LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        _AuthExperiencePageState._primaryBlue,
                        _AuthExperiencePageState._primaryViolet,
                      ],
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33D8FF45),
                        blurRadius: 22,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _ModeSegmentButton(
                      label: 'Entrar',
                      icon: Icons.login_rounded,
                      active: mode == AuthExperienceMode.login,
                      onPressed: () => onModeChanged(AuthExperienceMode.login),
                    ),
                  ),
                  Expanded(
                    child: _ModeSegmentButton(
                      label: 'Crear cuenta',
                      icon: Icons.person_add_alt_1_rounded,
                      active: mode == AuthExperienceMode.register,
                      onPressed: () => onModeChanged(AuthExperienceMode.register),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ModeSegmentButton extends StatelessWidget {
  const _ModeSegmentButton({
    required this.label,
    required this.icon,
    required this.active,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onPressed,
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: active
                    ? _AuthExperiencePageState._pageBackground
                    : _AuthExperiencePageState._mutedText,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: GoogleFonts.inter(
                  color: active
                      ? _AuthExperiencePageState._pageBackground
                      : _AuthExperiencePageState._mutedText,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AuthHeader extends StatelessWidget {
  const _AuthHeader({required this.mode});

  final AuthExperienceMode mode;

  @override
  Widget build(BuildContext context) {
    final title = mode == AuthExperienceMode.login
        ? 'Vuelve al ritmo'
        : 'Activa tu cuenta';
    final subtitle = mode == AuthExperienceMode.login
        ? 'Tus tickets, alertas y accesos te esperan aqui, listos para entrar contigo.'
        : 'Crea tu acceso para guardar eventos, tickets y favoritos desde una sola vista.';
    final badge = mode == AuthExperienceMode.login
        ? 'Entrada rapida'
        : 'Nuevo perfil';

    return AnimatedSwitcher(
      duration: 340.ms,
      transitionBuilder: (child, animation) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.08),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
      child: Column(
        key: ValueKey(mode),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: mode == AuthExperienceMode.login
                  ? const Color(0xFF27200F)
                  : const Color(0xFF27180F),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
            child: Text(
              badge,
              style: GoogleFonts.inter(
                color: mode == AuthExperienceMode.login
                    ? _AuthExperiencePageState._primaryBlue
                    : const Color(0xFFFFC56E),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: GoogleFonts.spaceGrotesk(
              color: _AuthExperiencePageState._softWhite,
              fontSize: 34,
              height: 1,
              fontWeight: FontWeight.w700,
              letterSpacing: -1.2,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            subtitle,
            style: GoogleFonts.inter(
              color: _AuthExperiencePageState._mutedText,
              fontSize: 15.5,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _PremiumTextField extends StatefulWidget {
  const _PremiumTextField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.obscureText = false,
    this.keyboardType,
    this.validator,
    this.onFieldSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onFieldSubmitted;

  @override
  State<_PremiumTextField> createState() => _PremiumTextFieldState();
}

class _PremiumTextFieldState extends State<_PremiumTextField> {
  late final FocusNode _focusNode;
  late bool _obscured;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode()..addListener(_handleFocusChanged);
    _obscured = widget.obscureText;
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_handleFocusChanged)
      ..dispose();
    super.dispose();
  }

  void _handleFocusChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final focused = _focusNode.hasFocus;
    final borderColor = focused
        ? _AuthExperiencePageState._fieldBorderStrong
        : _AuthExperiencePageState._fieldBorder;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: GoogleFonts.inter(
            color: focused
                ? _AuthExperiencePageState._softWhite
                : _AuthExperiencePageState._mutedText,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: 220.ms,
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            boxShadow: focused
                ? const [
                    BoxShadow(
                      color: Color(0x22C8FF2E),
                      blurRadius: 18,
                      offset: Offset(0, 10),
                    ),
                  ]
                : const [],
          ),
          child: TextFormField(
            controller: widget.controller,
            focusNode: _focusNode,
            obscureText: _obscured,
            keyboardType: widget.keyboardType,
            validator: widget.validator,
            onFieldSubmitted: widget.onFieldSubmitted,
            style: GoogleFonts.inter(
              color: _AuthExperiencePageState._softWhite,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: GoogleFonts.inter(
                color: _AuthExperiencePageState._mutedText.withValues(
                  alpha: 0.82,
                ),
                fontSize: 14,
              ),
              filled: true,
              fillColor: _AuthExperiencePageState._fieldFill,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 18,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(22),
                borderSide: BorderSide(color: borderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(22),
                borderSide: const BorderSide(
                  color: _AuthExperiencePageState._fieldBorderStrong,
                  width: 1.4,
                ),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(22),
                borderSide: const BorderSide(
                  color: _AuthExperiencePageState._danger,
                ),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(22),
                borderSide: const BorderSide(
                  color: _AuthExperiencePageState._danger,
                  width: 1.4,
                ),
              ),
              prefixIcon: Icon(
                widget.icon,
                size: 20,
                color: focused
                    ? _AuthExperiencePageState._accentCyan
                    : _AuthExperiencePageState._mutedText,
              ),
              suffixIcon: widget.obscureText
                  ? IconButton(
                      onPressed: () {
                        setState(() {
                          _obscured = !_obscured;
                        });
                      },
                      icon: Icon(
                        _obscured
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                        color: focused
                            ? _AuthExperiencePageState._softWhite
                            : _AuthExperiencePageState._mutedText,
                        size: 20,
                      ),
                    )
                  : null,
              errorStyle: GoogleFonts.inter(
                color: _AuthExperiencePageState._danger,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PrimaryAuthButton extends StatefulWidget {
  const _PrimaryAuthButton({
    required this.label,
    required this.loadingLabel,
    required this.isLoading,
    required this.onPressed,
  });

  final String label;
  final String loadingLabel;
  final bool isLoading;
  final VoidCallback onPressed;

  @override
  State<_PrimaryAuthButton> createState() => _PrimaryAuthButtonState();
}

class _PrimaryAuthButtonState extends State<_PrimaryAuthButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _pressed ? 0.985 : 1,
      duration: 120.ms,
      curve: Curves.easeOut,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: widget.isLoading
                ? const [Color(0xFF64748B), Color(0xFF475569)]
                : const [
                    _AuthExperiencePageState._primaryBlue,
                    _AuthExperiencePageState._primaryViolet,
                  ],
          ),
          boxShadow: widget.isLoading
              ? const []
              : const [
                  BoxShadow(
                    color: Color(0x33C8FF2E),
                    blurRadius: 24,
                    offset: Offset(0, 12),
                  ),
                ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: widget.isLoading ? null : widget.onPressed,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedSwitcher(
                    duration: 180.ms,
                    child: widget.isLoading
                        ? const _LoadingDots(key: ValueKey('loading'))
                        : const Icon(
                            Icons.arrow_forward_rounded,
                            key: ValueKey('arrow'),
                            color: _AuthExperiencePageState._pageBackground,
                            size: 20,
                          ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: AnimatedSwitcher(
                      duration: 180.ms,
                      child: Text(
                        widget.isLoading ? widget.loadingLabel : widget.label,
                        key: ValueKey(widget.isLoading),
                        textAlign: TextAlign.center,
                        style: GoogleFonts.spaceGrotesk(
                          color: _AuthExperiencePageState._pageBackground,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoadingDots extends StatelessWidget {
  const _LoadingDots({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (index) {
        return Container(
              margin: EdgeInsets.only(right: index == 2 ? 0 : 5),
              height: 7,
              width: 7,
              decoration: const BoxDecoration(
                color: _AuthExperiencePageState._pageBackground,
                shape: BoxShape.circle,
              ),
            )
            .animate(
              onPlay: (controller) => controller.repeat(reverse: true),
              delay: Duration(milliseconds: 120 * index),
            )
            .fade(begin: 0.4, end: 1, duration: 700.ms)
            .scale(
              begin: const Offset(0.82, 0.82),
              end: const Offset(1.15, 1.15),
              duration: 700.ms,
            );
      }),
    );
  }
}

class _HintCard extends StatelessWidget {
  const _HintCard({
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onPressed,
  });

  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1A14),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF211A11), Color(0xFF191611)],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x28F4DFC0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.spaceGrotesk(
              color: _AuthExperiencePageState._softWhite,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: GoogleFonts.inter(
              color: _AuthExperiencePageState._mutedText,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: onPressed,
              icon: const Icon(Icons.bolt_rounded, size: 18),
              label: Text(actionLabel),
              style: FilledButton.styleFrom(
                backgroundColor: _AuthExperiencePageState._primaryBlue,
                foregroundColor: _AuthExperiencePageState._pageBackground,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _StatusCardTone { error, success }

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.tone,
    required this.title,
    required this.body,
    this.bulletMessages = const [],
    this.actions = const [],
  });

  final _StatusCardTone tone;
  final String title;
  final String body;
  final List<String> bulletMessages;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final isSuccess = tone == _StatusCardTone.success;
    final color = isSuccess
        ? _AuthExperiencePageState._success
        : _AuthExperiencePageState._danger;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.spaceGrotesk(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            style: GoogleFonts.inter(
              color: _AuthExperiencePageState._softWhite,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          if (bulletMessages.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final message in bulletMessages)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  '- $message',
                  style: GoogleFonts.inter(
                    color: _AuthExperiencePageState._softWhite,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 10, children: actions),
          ],
        ],
      ),
    );
  }
}

class _InlineAction extends StatelessWidget {
  const _InlineAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: _AuthExperiencePageState._primaryBlue,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        backgroundColor: const Color(0xFF221C14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: const BorderSide(color: Color(0x24F4DFC0)),
      ),
      child: Text(label),
    );
  }
}

class _AuthLink extends StatelessWidget {
  const _AuthLink({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: _AuthExperiencePageState._mutedText,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        backgroundColor: const Color(0x141F1A14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _BottomModePrompt extends StatelessWidget {
  const _BottomModePrompt({
    required this.title,
    required this.action,
    required this.onPressed,
  });

  final String title;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          title,
          style: GoogleFonts.inter(
            color: _AuthExperiencePageState._mutedText,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 4),
        TextButton(
          onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: _AuthExperiencePageState._primaryBlue,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
          child: Text(
            action,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _TopChromeButton extends StatelessWidget {
  const _TopChromeButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onPressed,
          child: Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: const Color(0xFF1D1813),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0x24FFF2DD)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 16,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Icon(
              icon,
              color: _AuthExperiencePageState._softWhite,
              size: 20,
            ),
          ),
        ),
      ),
    );
  }
}

class _TopChromePill extends StatelessWidget {
  const _TopChromePill({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: _AuthExperiencePageState._softWhite,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        backgroundColor: const Color(0xFF1D1813),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        side: const BorderSide(color: Color(0x24FFF2DD)),
      ),
    );
  }
}

class _DialogFilledButton extends StatelessWidget {
  const _DialogFilledButton({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: _AuthExperiencePageState._primaryViolet,
        foregroundColor: _AuthExperiencePageState._pageBackground,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Text(label),
    );
  }
}
