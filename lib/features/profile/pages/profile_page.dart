import 'dart:ui';
import 'package:electiva_movil/core/session/session_controller.dart';
import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:electiva_movil/features/auth/data/auth_service.dart';
import 'package:electiva_movil/core/network/api_exception.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.sessionController,
    required this.onLogout,
    this.onOpenNotifications,
  });

  final SessionController sessionController;
  final Future<void> Function() onLogout;
  final VoidCallback? onOpenNotifications;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final ScrollController _scrollController = ScrollController();
  final AuthService _authService = AuthService();
  double _headerExpandRatio = 1.0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.hasClients) {
      final ratio = (1.0 - (_scrollController.offset / 200)).clamp(0.0, 1.0);
      if (ratio != _headerExpandRatio) {
        setState(() {
          _headerExpandRatio = ratio;
        });
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _handleLogout() async {
    HapticFeedback.heavyImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _LogoutConfirmationDialog(),
    );

    if (confirmed == true) {
      await widget.onLogout();
    }
  }

  Future<void> _handleChangePassword() async {
    HapticFeedback.mediumImpact();
    await showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.8),
      builder: (context) => _ChangePasswordDialog(authService: _authService),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.sessionController.session;
    final displayName = widget.sessionController.displayName ?? 'Explorador';
    final email = session?.email ?? '--';

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: Stack(
        children: [
          // Background Glow
          Positioned(
            top: -150,
            left: -100,
            child: Container(
              width: 400,
              height: 400,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.brandPrimary.withValues(alpha: 0.1),
              ),
            ),
          ).animate().fadeIn(duration: 1.seconds),

          CustomScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            slivers: [
              _buildSliverHeader(displayName, email),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 100),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    _buildStatsGrid(),
                    const SizedBox(height: 32),
                    _buildSectionHeader('Insignias', 'Tus logros desbloqueados'),
                    const SizedBox(height: 16),
                    _buildBadgesSection(),
                    const SizedBox(height: 32),
                    _buildSectionHeader('Cuenta', 'Gestiona tu experiencia'),
                    const SizedBox(height: 16),
                    _buildMenuSection(),
                    const SizedBox(height: 48),
                    _buildLogoutButton(),
                  ]),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSliverHeader(String name, String email) {
    return SliverPersistentHeader(
      pinned: true,
      delegate: _ProfileHeaderDelegate(
        name: name,
        email: email,
        expandRatio: _headerExpandRatio,
      ),
    );
  }

  Widget _buildSectionHeader(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
              ),
        ),
        Text(
          subtitle,
          style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
        ),
      ],
    ).animate().fadeIn().slideX(begin: -0.1);
  }

  Widget _buildStatsGrid() {
    final stats = [
      (Icons.calendar_today_rounded, '12', 'Eventos', AppTheme.brandPrimary),
      (Icons.confirmation_num_rounded, '8', 'Tickets', AppTheme.accentViolet),
      (Icons.emoji_events_rounded, '24', 'Insignias', AppTheme.brandGradientEnd),
    ];

    return GridView.count(
      shrinkWrap: true,
      crossAxisCount: 3,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 0.85,
      physics: const NeverScrollableScrollPhysics(),
      children: stats.asMap().entries.map((entry) {
        final i = entry.key;
        final s = entry.value;
        return Container(
          decoration: BoxDecoration(
            color: AppTheme.surfaceRaised,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppTheme.divider.withValues(alpha: 0.1)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(s.$1, color: s.$4, size: 24),
              const SizedBox(height: 8),
              Text(
                s.$2,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: AppTheme.textPrimary,
                    ),
              ),
              Text(
                s.$3,
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ).animate().fadeIn(delay: (i * 100).ms).scale(curve: Curves.easeOutBack);
      }).toList(),
    );
  }

  Widget _buildBadgesSection() {
    final badges = [
      ('Fan #1', Icons.favorite_rounded, true),
      ('Puntual', Icons.timer_rounded, true),
      ('VIP', Icons.star_rounded, true),
      ('Viajero', Icons.flight_rounded, false),
      ('Social', Icons.people_rounded, false),
    ];

    return SizedBox(
      height: 100,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: badges.length,
        clipBehavior: Clip.none,
        itemBuilder: (context, index) {
          final b = badges[index];
          return Container(
            width: 80,
            margin: const EdgeInsets.only(right: 16),
            decoration: BoxDecoration(
              color: b.$3 ? _getBadgeColor(index).withValues(alpha: 0.1) : AppTheme.surfaceRaised,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: b.$3 ? _getBadgeColor(index).withValues(alpha: 0.3) : Colors.transparent,
              ),
              boxShadow: b.$3 ? [
                BoxShadow(
                  color: _getBadgeColor(index).withValues(alpha: 0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ] : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  b.$2,
                  color: b.$3 ? _getBadgeColor(index) : AppTheme.textSecondary.withValues(alpha: 0.3),
                  size: 32,
                ),
                const SizedBox(height: 8),
                Text(
                  b.$1,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: b.$3 ? AppTheme.textPrimary : AppTheme.textSecondary.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
          ).animate().fadeIn(delay: (400 + index * 100).ms).slideX(begin: 0.2);
        },
      ),
    );
  }

  Color _getBadgeColor(int i) {
    final colors = [AppTheme.brandPrimary, AppTheme.accentViolet, AppTheme.accentSky, AppTheme.success, AppTheme.warning];
    return colors[i % colors.length];
  }

  Widget _buildMenuSection() {
    final items = [
      (Icons.settings_outlined, 'Configuración', 'Privacidad y seguridad', AppTheme.textPrimary),
      (Icons.notifications_none_rounded, 'Notificaciones', 'Alertas y avisos', AppTheme.textPrimary),
      (Icons.help_outline_rounded, 'Ayuda', 'Soporte y tutoriales', AppTheme.textPrimary),
      (Icons.lock_person_outlined, 'Cambiar Contraseña', 'Seguridad de acceso', AppTheme.textPrimary),
    ];

    return Column(
      children: items.asMap().entries.map((entry) {
        final i = entry.key;
        final item = entry.value;
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: AppTheme.surfaceRaised.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(20),
          ),
          child: ListTile(
            onTap: () {
              HapticFeedback.lightImpact();
              if (i == 1) {
                widget.onOpenNotifications?.call();
              } else if (i == 3) {
                _handleChangePassword();
              }
            },
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(item.$1, size: 20, color: AppTheme.brandPrimary),
            ),
            title: Text(
              item.$2,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            subtitle: Text(item.$3, style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
            trailing: Icon(Icons.chevron_right_rounded, color: AppTheme.textSecondary.withValues(alpha: 0.3)),
          ),
        ).animate().fadeIn(delay: (600 + i * 50).ms).slideX(begin: 0.05);
      }).toList(),
    );
  }

  Widget _buildLogoutButton() {
    return Container(
      width: double.infinity,
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.warning.withValues(alpha: 0.3)),
      ),
      child: TextButton.icon(
        onPressed: _handleLogout,
        icon: const Icon(Icons.logout_rounded, color: AppTheme.warning),
        label: const Text(
          'Cerrar Sesión',
          style: TextStyle(
            color: AppTheme.warning,
            fontWeight: FontWeight.w900,
            fontSize: 16,
          ),
        ),
      ),
    ).animate().fadeIn(delay: 800.ms);
  }
}

class _ProfileHeaderDelegate extends SliverPersistentHeaderDelegate {
  final String name;
  final String email;
  final double expandRatio;

  _ProfileHeaderDelegate({
    required this.name,
    required this.email,
    required this.expandRatio,
  });

  @override
  double get minExtent => 120 + 50; // Use static values for predictability
  @override
  double get maxExtent => 280;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final currentRatio = (1.0 - (shrinkOffset / (maxExtent - minExtent))).clamp(0.0, 1.0);
    
    return Stack(
      fit: StackFit.expand,
      children: [
        // Background Gradient
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppTheme.brandPrimary,
                AppTheme.brandPrimaryDark,
              ],
            ),
          ),
        ),
        
        // Curved Bottom
        Positioned(
          bottom: -1,
          left: 0,
          right: 0,
          child: Container(
            height: 30,
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            ),
          ),
        ),

        // Content
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (currentRatio > 0.5) ...[
                  // Avatar with Animated Border
                  _AnimatedAvatar(),
                  const SizedBox(height: 16),
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ).animate().fadeIn(),
                  Text(
                    email,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ).animate().fadeIn(),
                  const SizedBox(height: 16),
                  _LevelProgressBar(),
                ] else ...[
                  // Compact Header
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 20,
                        backgroundColor: Colors.white24,
                        child: Icon(Icons.person, color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            email,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ).animate().fadeIn(),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  bool shouldRebuild(covariant _ProfileHeaderDelegate oldDelegate) => true;
}

class _AnimatedAvatar extends StatefulWidget {
  @override
  State<_AnimatedAvatar> createState() => _AnimatedAvatarState();
}

class _AnimatedAvatarState extends State<_AnimatedAvatar> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: 3.seconds)..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: SweepGradient(
              colors: const [AppTheme.brandPrimary, AppTheme.accentSky, AppTheme.brandGradientEnd, AppTheme.brandPrimary],
              transform: GradientRotation(_controller.value * 2 * 3.14159),
            ),
          ),
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(color: AppTheme.brandPrimary, shape: BoxShape.circle),
            child: const CircleAvatar(
              radius: 40,
              backgroundColor: Colors.white10,
              child: Icon(Icons.person_rounded, size: 40, color: Colors.white),
            ),
          ),
        );
      },
    );
  }
}

class _LevelProgressBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: const [
            Text(
              "Nivel 5 - Explorador",
              style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
            ),
            Text(
              "750 / 1000 XP",
              style: TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: 0.75,
            minHeight: 6,
            backgroundColor: Colors.white.withValues(alpha: 0.1),
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
      ],
    );
  }
}

class _LogoutConfirmationDialog extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 40),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: AppTheme.surfaceRaised,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: AppTheme.divider.withValues(alpha: 0.1)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.warning.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.logout_rounded, color: AppTheme.warning, size: 32),
              ),
              const SizedBox(height: 24),
              const Text(
                '¿Cerrar Sesión?',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 12),
              Text(
                'Tendrás que ingresar tus credenciales nuevamente para acceder.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 32),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text('Mantenerse', style: TextStyle(color: AppTheme.textSecondary, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.warning,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: const Text('Salir', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ).animate().scale(curve: Curves.easeOutBack),
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  final AuthService authService;
  const _ChangePasswordDialog({required this.authService});

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  // Step 0: choose new password  |  Step 1: enter OTP
  int _step = 0;
  final _step1Key = GlobalKey<FormState>();
  final _step2Key = GlobalKey<FormState>();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  final _codeController = TextEditingController();
  bool _isLoading = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _pendingNewPassword;

  @override
  void dispose() {
    _newController.dispose();
    _confirmController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _requestCode() async {
    if (!_step1Key.currentState!.validate()) return;
    setState(() => _isLoading = true);
    HapticFeedback.mediumImpact();
    try {
      await widget.authService.requestPasswordChangeCode(emailOrUser: '');
      _pendingNewPassword = _newController.text;
      if (mounted) setState(() { _step = 1; _isLoading = false; });
    } catch (e) {
      if (mounted) {
        _showSnack(e.toString(), error: true);
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _confirmChange() async {
    if (!_step2Key.currentState!.validate()) return;
    setState(() => _isLoading = true);
    HapticFeedback.mediumImpact();
    try {
      final message = await widget.authService.verifyPasswordChange(
        code: _codeController.text.trim(),
        newPassword: _pendingNewPassword!,
      );
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(message),
          backgroundColor: AppTheme.success,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        _showSnack(e.toString(), error: true);
        setState(() => _isLoading = false);
      }
    }
  }

  void _showSnack(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? AppTheme.error : AppTheme.success,
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(begin: const Offset(0.08, 0), end: Offset.zero).animate(animation),
              child: child,
            ),
          ),
          child: _step == 0
              ? _buildStep1(key: const ValueKey('step1'))
              : _buildStep2(key: const ValueKey('step2')),
        ),
      ).animate().scale(curve: Curves.easeOutBack, duration: 400.ms).fadeIn(),
    );
  }

  Widget _buildStep1({Key? key}) {
    return _dialogContainer(
      key: key,
      child: Form(
        key: _step1Key,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _iconHeader(Icons.lock_reset_rounded),
            const SizedBox(height: 20),
            const Text('Nueva Contraseña', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(
              'Elige tu nueva contraseña. Luego te enviaremos un código a tu correo para confirmar.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 24),
            _buildField(
              controller: _newController,
              label: 'Nueva Contraseña',
              obscure: _obscureNew,
              onToggle: () => setState(() => _obscureNew = !_obscureNew),
              validator: (v) => (v?.length ?? 0) < 6 ? 'Mínimo 6 caracteres' : null,
            ),
            const SizedBox(height: 16),
            _buildField(
              controller: _confirmController,
              label: 'Confirmar Nueva Contraseña',
              obscure: _obscureConfirm,
              onToggle: () => setState(() => _obscureConfirm = !_obscureConfirm),
              validator: (v) => v != _newController.text ? 'Las contraseñas no coinciden' : null,
            ),
            const SizedBox(height: 32),
            _actionRow(
              onCancel: () => Navigator.pop(context),
              onConfirm: _isLoading ? null : _requestCode,
              confirmLabel: 'Enviar código',
              isLoading: _isLoading,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep2({Key? key}) {
    return _dialogContainer(
      key: key,
      child: Form(
        key: _step2Key,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _iconHeader(Icons.mark_email_read_rounded),
            const SizedBox(height: 20),
            const Text('Verifica tu Email', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(
              'Ingresa el código de 6 dígitos que enviamos a tu correo. Expira en 15 minutos.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _codeController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: 12),
              validator: (v) => (v?.trim().length ?? 0) != 6 ? 'El código debe tener 6 dígitos' : null,
              decoration: InputDecoration(
                counterText: '',
                hintText: '000000',
                hintStyle: TextStyle(color: AppTheme.textSecondary.withValues(alpha: 0.4), letterSpacing: 12, fontSize: 28),
                filled: true,
                fillColor: Colors.black.withValues(alpha: 0.2),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _isLoading ? null : () => setState(() { _step = 0; _codeController.clear(); }),
              child: Text('¿No llegó el código? Volver atrás', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
            ),
            const SizedBox(height: 20),
            _actionRow(
              onCancel: () => Navigator.pop(context),
              onConfirm: _isLoading ? null : _confirmChange,
              confirmLabel: 'Confirmar',
              isLoading: _isLoading,
            ),
          ],
        ),
      ),
    );
  }

  Widget _dialogContainer({required Widget child, Key? key}) {
    return Container(
      key: key,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.surfaceRaised.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 30, offset: const Offset(0, 15))],
      ),
      child: child,
    );
  }

  Widget _iconHeader(IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppTheme.brandPrimary.withValues(alpha: 0.1), shape: BoxShape.circle),
      child: Icon(icon, color: AppTheme.brandPrimary, size: 32),
    );
  }

  Widget _actionRow({
    required VoidCallback? onCancel,
    required VoidCallback? onConfirm,
    required String confirmLabel,
    required bool isLoading,
  }) {
    return Row(children: [
      Expanded(child: TextButton(
        onPressed: onCancel,
        child: Text('Cancelar', style: TextStyle(color: AppTheme.textSecondary, fontWeight: FontWeight.bold)),
      )),
      const SizedBox(width: 12),
      Expanded(child: ElevatedButton(
        onPressed: onConfirm,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.brandPrimary, foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 8, shadowColor: AppTheme.brandPrimary.withValues(alpha: 0.5),
        ),
        child: isLoading
          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
          : Text(confirmLabel, style: const TextStyle(fontWeight: FontWeight.bold)),
      )),
    ]);
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    bool obscure = false,
    VoidCallback? onToggle,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      validator: validator ?? (v) => v?.isEmpty == true ? 'Este campo es obligatorio' : null,
      style: const TextStyle(fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
        filled: true,
        fillColor: Colors.black.withValues(alpha: 0.2),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
        suffixIcon: onToggle != null ? IconButton(
          icon: Icon(obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 18, color: AppTheme.textSecondary),
          onPressed: onToggle,
        ) : null,
      ),
    );
  }
}
