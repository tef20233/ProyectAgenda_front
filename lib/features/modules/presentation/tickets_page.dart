import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';
import 'package:electiva_movil/features/modules/presentation/module_widgets.dart';
import 'package:electiva_movil/features/modules/presentation/ticket_purchase_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';

class TicketsPage extends StatefulWidget {
  const TicketsPage({
    super.key,
    required this.service,
    required this.canCreate,
    required this.canRead,
    required this.canValidate,
    required this.emailVerified,
    required this.canDelete,
  });

  final ModulesService service;
  final bool canCreate;
  final bool canRead;
  final bool canValidate;
  final bool emailVerified;
  final bool canDelete;

  @override
  State<TicketsPage> createState() => _TicketsPageState();
}

class _TicketsPageState extends State<TicketsPage> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _tickets = const [];
  int? _eventIdFilter;
  int _page = 1;
  final int _limit = 10;
  bool _all = true;
  int _totalPages = 1;

  @override
  void initState() {
    super.initState();
    _loadTickets();
  }

  Future<void> _loadTickets() async {
    if (!widget.canRead) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.service.getTickets(
        page: _page,
        limit: _limit,
        all: _all,
        eventId: _eventIdFilter,
      );
      setState(() {
        _tickets = result.items;
        _totalPages = result.totalPages > 0 ? result.totalPages : 1;
      });
    } catch (error) {
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _createTicket() async {
    final eventId = await _askEventId();
    if (eventId == null) return;

    Map<String, dynamic>? capacity;
    try {
      capacity = await widget.service.getTicketCapacity(eventId);
    } catch (_) {}

    if (!mounted) return;

    final purchase = await showTicketPurchaseDialog(
      context,
      eventName: 'Evento #$eventId',
      capacity: capacity,
    );
    if (purchase == null) return;

    try {
      final response = await widget.service.createTicket(
        eventId: eventId,
        quantity: purchase.quantity,
        promotionCode: purchase.promotionCode,
      );
      if (!mounted) return;
      showInfoSnackBar(context, 'Boleta creada: ${response['id'] ?? '--'}');
      await _loadTickets();
    } on ApiException catch (error) {
      if (mounted) showInfoSnackBar(context, error.message);
    } catch (error) {
      if (mounted) showInfoSnackBar(context, error.toString());
    }
  }

  Future<int?> _askEventId() async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    return showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Seleccionar evento'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Event ID'),
            validator: (v) =>
                int.tryParse((v ?? '').trim()) == null ? 'ID inválido' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.of(context).pop(int.parse(controller.text.trim()));
            },
            child: const Text('Continuar'),
          ),
        ],
      ),
    );
  }

  Future<void> _validateTicket() async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Validar ticket'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            decoration: const InputDecoration(labelText: 'Codigo QR'),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Código QR obligatorio' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final approve = await showConfirmDialog(
                context,
                title: 'Confirmar validación',
                message: '¿Deseas validar esta boleta?',
                confirmLabel: 'Validar',
              );
              if (!approve) return;
              try {
                await widget.service.validateTicket(
                  codeQr: controller.text.trim(),
                );
                if (context.mounted) {
                  showInfoSnackBar(context, 'Boleta validada');
                  Navigator.of(context).pop(true);
                }
              } on ApiException catch (error) {
                if (context.mounted) showInfoSnackBar(context, error.message);
              } catch (error) {
                if (context.mounted) showInfoSnackBar(context, error.toString());
              }
            },
            child: const Text('Validar'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _loadTickets();
  }

  String _qrFromTicket(Map<String, dynamic> item) {
    const keys = ['codeQr', 'codeQR', 'qr', 'qrCode', 'code'];
    for (final key in keys) {
      final v = item[key];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return '';
  }

  bool _isOldTicket(Map<String, dynamic> item) {
    final status = _ticketStatus(item);
    return status == 'EXPIRED' || status == 'CANCELLED' || status == 'USED' || status == 'PURCHASED';
  }

  String _ticketStatus(Map<String, dynamic> item) {
    final s = (item['status'] ?? '').toString().trim().toUpperCase();
    if (s.isNotEmpty) return s;
    if (item['validated'] == true) return 'USED';
    return 'UNKNOWN';
  }

  String _paymentStatus(Map<String, dynamic> item) {
    final direct = (item['paymentStatus'] ?? '').toString().trim().toUpperCase();
    if (direct.isNotEmpty) return direct;
    final payment = item['payment'];
    if (payment is Map) {
      final nested = (payment['status'] ?? '').toString().trim().toUpperCase();
      if (nested.isNotEmpty) return nested;
    }
    return '--';
  }

  bool _isCancelable(Map<String, dynamic> item) {
    final s = _ticketStatus(item);
    return s == 'PENDING' || s == 'PAID' || s == 'ACTIVE';
  }

  Future<void> _cancelTicket(Map<String, dynamic> item) async {
    final id = item['id'];
    final ticketId = id is int ? id : int.tryParse(id?.toString() ?? '');
    if (ticketId == null) {
      showInfoSnackBar(context, 'No se pudo identificar la boleta.');
      return;
    }
    final confirmed = await showConfirmDialog(
      context,
      title: 'Cancelar boleta',
      message: 'Esta acción cambia el estado de la boleta a CANCELLED.',
      confirmLabel: 'Cancelar boleta',
    );
    if (!confirmed) return;
    try {
      await widget.service.cancelTicket(ticketId);
      if (mounted) showInfoSnackBar(context, 'Boleta cancelada.');
      await _loadTickets();
    } on ApiException catch (error) {
      if (mounted) showInfoSnackBar(context, error.message);
    } catch (error) {
      if (mounted) showInfoSnackBar(context, error.toString());
    }
  }

  Future<void> _deleteTicket(Map<String, dynamic> item) async {
    final id = item['id'];
    final ticketId = id is int ? id : int.tryParse(id?.toString() ?? '');
    if (ticketId == null) {
      showInfoSnackBar(context, 'No se pudo identificar la boleta.');
      return;
    }
    final confirmed = await showConfirmDialog(
      context,
      title: 'Eliminar boleta',
      message: 'Esta acción elimina permanentemente la boleta. No se puede deshacer.',
      confirmLabel: 'Eliminar permanentemente',
      icon: Icons.delete_forever,
    );
    if (!confirmed) return;
    try {
      await widget.service.deleteTicket(ticketId);
      if (mounted) showInfoSnackBar(context, 'Boleta eliminada permanentemente.');
      await _loadTickets();
    } on ApiException catch (error) {
      if (mounted) showInfoSnackBar(context, error.message);
    } catch (error) {
      if (mounted) showInfoSnackBar(context, error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: AppTheme.screenBackdropGradient,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: RefreshIndicator(
          color: AppTheme.brandPrimary,
          backgroundColor: AppTheme.surfaceRaised,
          onRefresh: _loadTickets,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              _buildSliverAppBar(),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
                sliver: _buildBody(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 200,
      pinned: true,
      stretch: true,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      actions: [
        IconButton(
          onPressed: _loadTickets,
          icon: const Icon(Icons.refresh_rounded, color: AppTheme.textPrimary),
          tooltip: 'Actualizar',
        ),
        const SizedBox(width: 8),
      ],
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [StretchMode.fadeTitle],
        titlePadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        title: _WalletTitleBar(
          ticketCount: _tickets.length,
          loading: _loading,
        ),
        background: _WalletHeaderBackground(
          hasActions: widget.canCreate || widget.canValidate,
          canCreate: widget.canCreate,
          canValidate: widget.canValidate,
          onCreateTap: _createTicket,
          onValidateTap: _validateTicket,
        ),
      ),
    );
  }

  Widget _buildBody() {
    return SliverList(
      delegate: SliverChildListDelegate([
        // Email warning
        if (false) ... [ // Email verification requirement removed
          _EmailWarningBanner()
              .animate()
              .fadeIn(duration: 400.ms)
              .slideY(begin: -0.1),
          const SizedBox(height: 12),
        ],
        // Filters & Pagination
        if (widget.canRead) ...[
          _FilterRow(
            all: _all,
            page: _page,
            totalPages: _totalPages,
            onAllChanged: (v) {
              setState(() {
                _all = v;
                _page = 1;
              });
              _loadTickets();
            },
            onPrevious: _all || _page <= 1
                ? null
                : () {
                    setState(() => _page -= 1);
                    _loadTickets();
                  },
            onNext: _all || _page >= _totalPages
                ? null
                : () {
                    setState(() => _page += 1);
                    _loadTickets();
                  },
          ).animate().fadeIn(duration: 350.ms),
          const SizedBox(height: 10),
          _EventFilterField(
            onSubmitted: (value) {
              setState(() {
                _eventIdFilter = int.tryParse(value.trim());
                _page = 1;
              });
              _loadTickets();
            },
          ).animate().fadeIn(duration: 400.ms, delay: 80.ms),
          const SizedBox(height: 14),
        ],
        // No permission
        if (!widget.canRead) ...[
          const SizedBox(height: 16),
          _NoPermissionCard()
              .animate()
              .fadeIn(duration: 400.ms)
              .slideY(begin: 0.1),
        ],
        // Loading state
        if (_loading) ...[
          for (int i = 0; i < 3; i++) ...[
            _SkeletonTicketCard(index: i),
            const SizedBox(height: 14),
          ],
        ],
        // Error state
        if (!_loading && _error != null) ...[
          if (isNotFoundState(_error))
            ModuleNotFoundState(
              title: 'Boletas no disponibles',
              description: 'No se encontraron boletas para este filtro.',
              onRetry: _loadTickets,
            ).animate().fadeIn(duration: 400.ms)
          else
            ErrorBanner(message: _error!)
                .animate()
                .fadeIn(duration: 400.ms)
                .slideY(begin: 0.1),
          const SizedBox(height: 8),
        ],
        // Empty state
        if (!_loading && _error == null && _tickets.isEmpty && widget.canRead)
          _EmptyTicketsState()
              .animate()
              .fadeIn(delay: 100.ms, duration: 400.ms),
        // Ticket list
        if (!_loading)
          for (int i = 0; i < _tickets.length; i++) ...[
            _TicketCard(
              item: _tickets[i],
              ticketStatus: _ticketStatus(_tickets[i]),
              paymentStatus: _paymentStatus(_tickets[i]),
              qrData: _qrFromTicket(_tickets[i]),
              isCancelable: _isCancelable(_tickets[i]),
              canDelete: widget.canDelete,
              isOldTicket: _isOldTicket(_tickets[i]),
              onCancel: () => _cancelTicket(_tickets[i]),
              onDelete: () => _deleteTicket(_tickets[i]),
            )
                .animate()
                .fadeIn(
                  duration: 450.ms,
                  delay: Duration(milliseconds: 60 + i * 70),
                )
                .slideY(
                  begin: 0.15,
                  curve: Curves.easeOutCubic,
                  duration: 400.ms,
                  delay: Duration(milliseconds: 60 + i * 70),
                ),
            const SizedBox(height: 14),
          ],
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Header pieces
// ─────────────────────────────────────────────────────────────────────────────

class _WalletTitleBar extends StatelessWidget {
  const _WalletTitleBar({required this.ticketCount, required this.loading});
  final int ticketCount;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          width: 6,
          height: 32,
          margin: const EdgeInsets.only(right: 10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppTheme.accentTeal, AppTheme.brandPrimary],
            ),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Mis Boletas',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
                height: 1,
              ),
            ),
            Text(
              loading
                  ? 'Cargando...'
                  : '$ticketCount ${ticketCount == 1 ? 'boleta' : 'boletas'}',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _WalletHeaderBackground extends StatelessWidget {
  const _WalletHeaderBackground({
    required this.hasActions,
    required this.canCreate,
    required this.canValidate,
    required this.onCreateTap,
    required this.onValidateTap,
  });

  final bool hasActions;
  final bool canCreate;
  final bool canValidate;
  final VoidCallback onCreateTap;
  final VoidCallback onValidateTap;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Gradient background
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF0D1A2E),
                AppTheme.heroGradientMiddle.withValues(alpha: 0.50),
                Colors.transparent,
              ],
              stops: const [0.0, 0.55, 1.0],
            ),
          ),
        ),
        // Decorative circles
        Positioned(
          top: -20,
          right: -30,
          child: Container(
            width: 160,
            height: 160,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.accentTeal.withValues(alpha: 0.07),
            ),
          ),
        ),
        Positioned(
          top: 30,
          right: 100,
          child: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.brandPrimary.withValues(alpha: 0.10),
            ),
          ),
        ),
        // Action buttons section
        if (hasActions)
          Positioned(
            left: 20,
            right: 20,
            bottom: 52,
            child: Row(
              children: [
                if (canCreate)
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.confirmation_num_rounded,
                      label: 'Comprar boleta',
                      color: AppTheme.brandPrimary,
                      onTap: onCreateTap,
                    ),
                  ),
                if (canCreate && canValidate) const SizedBox(width: 10),
                if (canValidate)
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.qr_code_scanner_rounded,
                      label: 'Validar ticket',
                      color: AppTheme.accentTeal,
                      outlined: true,
                      onTap: onValidateTap,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ActionButton extends StatefulWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.outlined = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool outlined;

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 120),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: widget.outlined
                ? null
                : LinearGradient(
                    colors: [
                      widget.color,
                      widget.color.withValues(alpha: 0.75),
                    ],
                  ),
            color: widget.outlined
                ? widget.color.withValues(alpha: 0.08)
                : null,
            border: Border.all(
              color: widget.color.withValues(alpha: widget.outlined ? 0.45 : 0.0),
              width: widget.outlined ? 1.4 : 0,
            ),
            boxShadow: widget.outlined
                ? null
                : [
                    BoxShadow(
                      color: widget.color
                          .withValues(alpha: _pressed ? 0.18 : 0.30),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(widget.icon, size: 18, color: Colors.white),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Filter row
// ─────────────────────────────────────────────────────────────────────────────

class _FilterRow extends StatelessWidget {
  const _FilterRow({
    required this.all,
    required this.page,
    required this.totalPages,
    required this.onAllChanged,
    required this.onPrevious,
    required this.onNext,
  });

  final bool all;
  final int page;
  final int totalPages;
  final ValueChanged<bool> onAllChanged;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Row(
        children: [
          // All toggle
          GestureDetector(
            onTap: () => onAllChanged(!all),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: all
                    ? AppTheme.brandPrimary.withValues(alpha: 0.18)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: all
                      ? AppTheme.brandPrimary.withValues(alpha: 0.45)
                      : Colors.transparent,
                ),
              ),
              child: Text(
                'Todas',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: all ? AppTheme.brandPrimary : AppTheme.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: () => onAllChanged(false),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: !all
                    ? AppTheme.brandPrimary.withValues(alpha: 0.18)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: !all
                      ? AppTheme.brandPrimary.withValues(alpha: 0.45)
                      : Colors.transparent,
                ),
              ),
              child: Text(
                'Paginadas',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: !all ? AppTheme.brandPrimary : AppTheme.textSecondary,
                ),
              ),
            ),
          ),
          const Spacer(),
          // Pagination
          if (!all) ...[
            _PaginationButton(
              icon: Icons.chevron_left_rounded,
              onTap: onPrevious,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                '$page / $totalPages',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            _PaginationButton(
              icon: Icons.chevron_right_rounded,
              onTap: onNext,
            ),
          ],
        ],
      ),
    );
  }
}

class _PaginationButton extends StatelessWidget {
  const _PaginationButton({required this.icon, this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: enabled
              ? AppTheme.brandPrimary.withValues(alpha: 0.12)
              : AppTheme.surfaceRaised,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: enabled ? AppTheme.brandPrimary.withValues(alpha: 0.3) : AppTheme.divider,
          ),
        ),
        child: Icon(
          icon,
          size: 18,
          color: enabled ? AppTheme.brandPrimary : AppTheme.textSecondary,
        ),
      ),
    );
  }
}

class _EventFilterField extends StatelessWidget {
  const _EventFilterField({required this.onSubmitted});
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    return TextField(
      keyboardType: TextInputType.number,
      style: const TextStyle(color: AppTheme.textPrimary),
      decoration: InputDecoration(
        hintText: 'Filtrar por Event ID (opcional)',
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: AppTheme.textSecondary,
          size: 20,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      onSubmitted: onSubmitted,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Premium Ticket Card — design from screenshot
// ─────────────────────────────────────────────────────────────────────────────

class _TicketCard extends StatelessWidget {
  const _TicketCard({
    required this.item,
    required this.ticketStatus,
    required this.paymentStatus,
    required this.qrData,
    required this.isCancelable,
    required this.onCancel,
    this.canDelete = false,
    required this.isOldTicket,
    required this.onDelete,
  });

  final Map<String, dynamic> item;
  final String ticketStatus;
  final String paymentStatus;
  final String qrData;
  final bool isCancelable;
  final VoidCallback onCancel;
  final bool canDelete;
  final bool isOldTicket;
  final VoidCallback onDelete;

  static Color _gradientStart(String status) {
    return switch (status) {
      'ACTIVE' || 'CONFIRMED' => const Color(0xFF6366F1),
      'PAID' => const Color(0xFF06B6D4),
      'PENDING' => const Color(0xFFEAB308),
      'USED' => const Color(0xFF6B7280),
      'CANCELLED' || 'INACTIVE' => const Color(0xFFEF4444),
      _ => const Color(0xFF8B5CF6),
    };
  }

  static Color _gradientEnd(String status) {
    return switch (status) {
      'ACTIVE' || 'CONFIRMED' => const Color(0xFFA78BFA),
      'PAID' => const Color(0xFF67E8F9),
      'PENDING' => const Color(0xFFFCD34D),
      'USED' => const Color(0xFFD1D5DB),
      'CANCELLED' || 'INACTIVE' => const Color(0xFFFCA5A5),
      _ => const Color(0xFFC4B5FD),
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final startGrad = _gradientStart(ticketStatus);
    final endGrad = _gradientEnd(ticketStatus);

    final id = item['id'] ?? '--';
    final eventId = item['eventId'] ?? '--';
    final qty = item['quantity'] ?? 1;
    final createdAt = item['createdAt']?.toString().split('T')[0] ?? '--';
    final createdTime = item['createdAt']?.toString().split('T')[1]?.substring(0, 5) ?? '--:--';

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: startGrad.withValues(alpha: 0.25),
            blurRadius: 28,
            spreadRadius: 2,
            offset: const Offset(0, 10),
          ),
          const BoxShadow(
            color: Colors.black26,
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── PREMIUM HEADER GRADIENT ────────────────────────────────
            Container(
              height: 140,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [startGrad, endGrad],
                ),
              ),
              child: Stack(
                children: [
                  // Status badge
                  Positioned(
                    top: 16,
                    left: 20,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.40),
                          width: 1.2,
                        ),
                      ),
                      child: Text(
                        ticketStatus.toUpperCase(),
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ),
                  // QR pequeño esquina superior derecha
                  if (qrData.isNotEmpty)
                    Positioned(
                      top: 12,
                      right: 16,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.2),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: QrImageView(
                          data: qrData,
                          size: 80,
                          backgroundColor: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // ── WHITE CONTENT SECTION ──────────────────────────────────
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Nombre
                  Row(
                    children: [
                      Text(
                        'Nombre',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[600],
                          letterSpacing: 0.3,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'Boleta #$id',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Boleta de Evento',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Fecha y Hora en fila
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Fecha',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[600],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              createdAt,
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Colors.black,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Hora',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[600],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              createdTime,
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Colors.black,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Cantidad y Pago
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Cantidad',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[600],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$qty ${qty == 1 ? 'boleta' : 'boletas'}',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Colors.black,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Estado Pago',
                              style: GoogleFonts.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[600],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              paymentStatus,
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Colors.black,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Separador punteado
                  _PerforatedDivider(accentColor: startGrad),
                  const SizedBox(height: 20),

                  // Botón grande "Guardar como imagen"
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        showInfoSnackBar(
                          context,
                          'Funcionalidad de descarga disponible próximamente',
                        );
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: startGrad,
                        minimumSize: const Size(0, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        'Guardar como imagen',
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),

                  // Botón cancelar si aplica
                  if (isCancelable) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: onCancel,
                        icon: const Icon(Icons.close_rounded, size: 18),
                        label: const Text('Cancelar boleta'),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(
                            color: AppTheme.error,
                            width: 1.5,
                          ),
                          foregroundColor: AppTheme.error,
                          minimumSize: const Size(0, 44),
                        ),
                      ),
                    ),
                  ],
                  // Botón eliminar si es viejo y permitido
                  if (canDelete && isOldTicket) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: onDelete,
                        icon: const Icon(Icons.delete_forever, size: 18, color: Colors.red),
                        label: const Text('Eliminar permanentemente'),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(
                            color: Colors.red,
                            width: 1.5,
                          ),
                          foregroundColor: Colors.red,
                          minimumSize: const Size(0, 44),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketInfoItem extends StatelessWidget {
  const _TicketInfoItem({
    required this.label,
    required this.value,
    required this.icon,
    this.fullWidth = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: AppTheme.brandPrimary.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 15, color: AppTheme.brandPrimary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                ),
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QrSection extends StatelessWidget {
  const _QrSection({required this.qrData, required this.accentColor});
  final String qrData;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // QR Container Premium
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              // Glow suave
              BoxShadow(
                color: accentColor.withValues(alpha: 0.25),
                blurRadius: 32,
                spreadRadius: 4,
                offset: const Offset(0, 8),
              ),
              // Sombra principal
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 20,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            children: [
              // QR Code
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.15),
                    width: 2,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: QrImageView(
                  data: qrData,
                  size: 200,
                  backgroundColor: Colors.white,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: Colors.black,
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Colors.black,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              // Referencia / Booking ID
              Column(
                children: [
                  Text(
                    'CÓDIGO QR',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: accentColor,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    qrData,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.robotoMono(
                      fontSize: 10,
                      color: Colors.black87,
                      letterSpacing: 0.3,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Tip message
        Text(
          '✓ Presenta este código al ingresar',
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: accentColor,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Perforated divider — ticket look
// ─────────────────────────────────────────────────────────────────────────────

class _PerforatedDivider extends StatelessWidget {
  const _PerforatedDivider({required this.accentColor});
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.surface,
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          _SemiCircle(isLeft: true, color: accentColor),
          Expanded(
            child: CustomPaint(
              size: const Size(double.infinity, 20),
              painter: _DashedLinePainter(
                color: accentColor.withValues(alpha: 0.35),
                dashWidth: 5,
                dashSpace: 6,
                strokeWidth: 1.5,
              ),
            ),
          ),
          _SemiCircle(isLeft: false, color: accentColor),
        ],
      ),
    );
  }
}

class _SemiCircle extends StatelessWidget {
  const _SemiCircle({required this.isLeft, required this.color});
  final bool isLeft;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Align(
        alignment: isLeft ? Alignment.centerRight : Alignment.centerLeft,
        widthFactor: 0.5,
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppTheme.background,
            border: Border.all(
              color: color.withValues(alpha: 0.35),
              width: 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.10),
                blurRadius: 8,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({
    required this.color,
    this.dashWidth = 6.0,
    this.dashSpace = 5.0,
    this.strokeWidth = 1.2,
  });

  final Color color;
  final double dashWidth;
  final double dashSpace;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    double startX = 0;
    final y = size.height / 2;

    while (startX < size.width) {
      canvas.drawLine(
        Offset(startX, y),
        Offset(startX + dashWidth, y),
        paint,
      );
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter old) =>
      old.color != color ||
      old.dashWidth != dashWidth ||
      old.dashSpace != dashSpace ||
      old.strokeWidth != strokeWidth;
}

// ─────────────────────────────────────────────────────────────────────────────
// Skeleton
// ─────────────────────────────────────────────────────────────────────────────

class _SkeletonTicketCard extends StatelessWidget {
  const _SkeletonTicketCard({required this.index});
  final int index;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 170,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.divider),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          children: [
            // Header
            Container(
              height: 78,
              color: AppTheme.surfaceMuted,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppTheme.surfaceRaised,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Bone(width: 110, height: 15, radius: 6),
                      const SizedBox(height: 6),
                      _Bone(width: 80, height: 12, radius: 5),
                    ],
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: AppTheme.divider),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  _Bone(width: 80, height: 36, radius: 10),
                  const SizedBox(width: 12),
                  _Bone(width: 80, height: 36, radius: 10),
                ],
              ),
            ),
          ],
        ),
      ),
    )
        .animate(
          delay: Duration(milliseconds: index * 100),
          onPlay: (c) => c.repeat(reverse: true),
        )
        .fadeIn(duration: 300.ms)
        .then()
        .shimmer(
          duration: 1300.ms,
          color: AppTheme.brandPrimary.withValues(alpha: 0.07),
        );
  }
}

class _Bone extends StatelessWidget {
  const _Bone({required this.width, required this.height, required this.radius});
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppTheme.surfaceRaised,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Misc helper widgets
// ─────────────────────────────────────────────────────────────────────────────

class _EmailWarningBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.warning.withValues(alpha: 0.30)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppTheme.warning.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.mark_email_unread_rounded,
              color: AppTheme.warning,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Verifica tu correo para poder comprar boletas.',
              style: TextStyle(
                color: AppTheme.warning,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoPermissionCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppTheme.error.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.lock_outline_rounded,
              color: AppTheme.error,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Text(
              'No tienes permiso para ver boletas.',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyTicketsState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60),
      child: Column(
        children: [
          Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF063025), AppTheme.accentTeal],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.accentTeal.withValues(alpha: 0.28),
                  blurRadius: 32,
                  spreadRadius: 2,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.confirmation_num_rounded,
              size: 38,
              color: Colors.white,
            ),
          )
              .animate()
              .scale(
                begin: const Offset(0.5, 0.5),
                duration: 600.ms,
                curve: Curves.elasticOut,
              ),
          const SizedBox(height: 22),
          Text(
            'Sin boletas',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ).animate().fadeIn(delay: 200.ms),
          const SizedBox(height: 8),
          Text(
            'Tus boletas aparecerán aquí',
            style: Theme.of(context).textTheme.bodySmall,
          ).animate().fadeIn(delay: 320.ms),
        ],
      ),
    );
  }
}

// ignore_for_file: unused_element
