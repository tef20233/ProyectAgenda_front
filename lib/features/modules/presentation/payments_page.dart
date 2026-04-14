import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';
import 'package:electiva_movil/features/modules/presentation/module_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

class PaymentsPage extends StatefulWidget {
  const PaymentsPage({
    super.key,
    required this.service,
    required this.canRead,
    required this.canUpdate,
    required this.isAdmin,
  });

  final ModulesService service;
  final bool canRead;
  final bool canUpdate;
  final bool isAdmin;

  @override
  State<PaymentsPage> createState() => _PaymentsPageState();
}

class _PaymentsPageState extends State<PaymentsPage> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = const [];
  int _page = 1;
  final int _limit = 10;
  bool _all = true;
  int _totalPages = 1;
  int? _userIdFilter;
  int? _eventIdFilter;
  String _statusFilter = 'ALL';

  final _userIdController = TextEditingController();
  final _eventIdController = TextEditingController();

  static const _statusFilters = [
    'ALL', 'PENDING', 'PAID', 'FAILED', 'REFUNDED',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _userIdController.dispose();
    _eventIdController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!widget.canRead) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.service.getPayments(
        page: _page,
        limit: _limit,
        all: _all,
        userId: _userIdFilter,
        eventId: _eventIdFilter,
      );
      if (!mounted) return;
      setState(() {
        _items = result.items;
        _totalPages = result.totalPages > 0 ? result.totalPages : 1;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int? _asInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }

  double? _asDouble(dynamic v) {
    if (v is double) return v;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  DateTime? _asDate(dynamic v) =>
      v is String ? DateTime.tryParse(v)?.toLocal() : null;

  String _statusOf(Map<String, dynamic> item) {
    final d = (item['status'] ?? '').toString().trim().toUpperCase();
    if (d.isNotEmpty) return d;
    final n = (item['paymentStatus'] ?? '').toString().trim().toUpperCase();
    return n.isNotEmpty ? n : 'UNKNOWN';
  }

  String _currencyOf(Map<String, dynamic> item) {
    final v = item['currency']?.toString().trim().toUpperCase();
    return (v != null && v.isNotEmpty) ? v : 'COP';
  }

  String _amountText(Map<String, dynamic> item) {
    final amount = _asDouble(item['amount']) ??
        _asDouble(item['total']) ??
        _asDouble(item['totalAmount']) ??
        _asDouble(item['subtotal']);
    if (amount == null) return '--';
    return '${_currencyOf(item)} ${amount.toStringAsFixed(2)}';
  }

  String _eventText(Map<String, dynamic> item) {
    final event = item['event'];
    if (event is Map) {
      final name = event['name']?.toString();
      if (name != null && name.trim().isNotEmpty) return name.trim();
      final id = _asInt(event['id']);
      if (id != null) return 'Evento #$id';
    }
    final eid = _asInt(item['eventId']);
    return eid != null ? 'Evento #$eid' : '--';
  }

  String _userText(Map<String, dynamic> item) {
    final user = item['user'];
    if (user is Map) {
      final name = user['name']?.toString();
      if (name != null && name.trim().isNotEmpty) return name.trim();
      final email = user['email']?.toString();
      if (email != null && email.trim().isNotEmpty) return email.trim();
      final id = _asInt(user['id']);
      if (id != null) return 'User #$id';
    }
    final uid = _asInt(item['userId']);
    return uid != null ? 'User #$uid' : '--';
  }

  int _ticketCount(Map<String, dynamic> item) {
    final tickets = item['tickets'];
    if (tickets is List) return tickets.length;
    return _asInt(item['quantity']) ?? _asInt(item['ticketsCount']) ?? 0;
  }

  List<Map<String, dynamic>> _filteredItems() {
    if (_statusFilter == 'ALL') return _items;
    return _items.where((i) => _statusOf(i) == _statusFilter).toList();
  }

  bool _canUpdatePayment(Map<String, dynamic> item) =>
      widget.canUpdate &&
      widget.isAdmin &&
      _statusOf(item) == 'PENDING' &&
      _asInt(item['id']) != null;

  Future<void> _confirmPayment(Map<String, dynamic> item) async {
    final id = _asInt(item['id']);
    if (id == null) return;
    final ok = await showConfirmDialog(
      context,
      title: 'Confirmar pago',
      message: 'Se marcará el pago como PAID y se activará el flujo de ticket/email.',
      confirmLabel: 'Confirmar',
      icon: Icons.check_circle_outline_rounded,
    );
    if (!ok) return;
    try {
      await widget.service.confirmPayment(id);
      if (mounted) showInfoSnackBar(context, 'Pago confirmado');
      await _load();
    } on ApiException catch (e) {
      if (mounted) showInfoSnackBar(context, e.message);
    } catch (e) {
      if (mounted) showInfoSnackBar(context, e.toString());
    }
  }

  Future<void> _failPayment(Map<String, dynamic> item) async {
    final id = _asInt(item['id']);
    if (id == null) return;
    final ok = await showConfirmDialog(
      context,
      title: 'Marcar pago como fallido',
      message: 'Se marcará como FAILED y las boletas pendientes no se aprobarán.',
      confirmLabel: 'Marcar FAILED',
      icon: Icons.cancel_outlined,
    );
    if (!ok) return;
    try {
      await widget.service.failPayment(id);
      if (mounted) showInfoSnackBar(context, 'Pago marcado como FAILED');
      await _load();
    } on ApiException catch (e) {
      if (mounted) showInfoSnackBar(context, e.message);
    } catch (e) {
      if (mounted) showInfoSnackBar(context, e.toString());
    }
  }

  void _applyFilters() {
    setState(() {
      _userIdFilter = int.tryParse(_userIdController.text.trim());
      _eventIdFilter = int.tryParse(_eventIdController.text.trim());
      _page = 1;
    });
    _load();
  }

  void _clearFilters() {
    _userIdController.clear();
    _eventIdController.clear();
    setState(() {
      _userIdFilter = null;
      _eventIdFilter = null;
      _statusFilter = 'ALL';
      _page = 1;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredItems();
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: AppTheme.screenBackdropGradient,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: RefreshIndicator(
          color: AppTheme.brandPrimary,
          backgroundColor: AppTheme.surfaceRaised,
          onRefresh: _load,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              _buildSliverAppBar(items),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                sliver: _buildBody(items),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSliverAppBar(List<Map<String, dynamic>> items) {
    return SliverAppBar(
      expandedHeight: 130,
      pinned: true,
      stretch: true,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      actions: [
        IconButton(
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded, color: AppTheme.textPrimary),
        ),
        const SizedBox(width: 8),
      ],
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [StretchMode.fadeTitle],
        titlePadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              width: 6,
              height: 30,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppTheme.success, AppTheme.accentTeal],
                ),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pagos',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                    height: 1,
                  ),
                ),
                Text(
                  _loading
                      ? 'Cargando...'
                      : '${items.length} ${items.length == 1 ? 'pago' : 'pagos'}',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
        background: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF051A10),
                AppTheme.success.withValues(alpha: 0.30),
                Colors.transparent,
              ],
              stops: const [0.0, 0.55, 1.0],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(List<Map<String, dynamic>> items) {
    return SliverList(
      delegate: SliverChildListDelegate([
        // No permission
        if (!widget.canRead) ...[
          _NoPermissionCard().animate().fadeIn(duration: 400.ms),
          const SizedBox(height: 12),
        ],
        if (widget.canRead) ...[
          // Non-admin note
          if (!widget.isAdmin && widget.canUpdate) ...[
            _InfoBanner(
              icon: Icons.info_outline_rounded,
              message: 'Solo el rol admin puede confirmar o fallar pagos.',
              color: AppTheme.info,
            ).animate().fadeIn(duration: 350.ms),
            const SizedBox(height: 10),
          ],
          // Filters
          _FiltersPanel(
            all: _all,
            page: _page,
            totalPages: _totalPages,
            statusFilter: _statusFilter,
            userIdController: _userIdController,
            eventIdController: _eventIdController,
            onAllChanged: (v) {
              setState(() {
                _all = v;
                _page = 1;
              });
              _load();
            },
            onPrevious: _all || _page <= 1
                ? null
                : () {
                    setState(() => _page -= 1);
                    _load();
                  },
            onNext: _all || _page >= _totalPages
                ? null
                : () {
                    setState(() => _page += 1);
                    _load();
                  },
            onStatusChanged: (s) => setState(() => _statusFilter = s),
            onApply: _applyFilters,
            onClear: _clearFilters,
          ).animate().fadeIn(duration: 380.ms),
          const SizedBox(height: 14),
        ],
        // Loading
        if (_loading)
          for (int i = 0; i < 3; i++) ...[
            _SkeletonPaymentCard(index: i),
            const SizedBox(height: 12),
          ],
        // Error
        if (!_loading && _error != null) ...[
          if (isNotFoundState(_error))
            ModuleNotFoundState(
              title: 'Pagos no disponibles',
              description: 'La consulta devolvió 404. Revisa los filtros aplicados.',
              onRetry: _load,
            ).animate().fadeIn(duration: 400.ms)
          else
            ErrorBanner(message: _error!).animate().fadeIn(duration: 400.ms),
          const SizedBox(height: 8),
        ],
        // Empty
        if (!_loading && _error == null && widget.canRead && items.isEmpty)
          _EmptyPaymentsState().animate().fadeIn(delay: 100.ms),
        // Payment cards
        if (!_loading)
          for (int i = 0; i < items.length; i++) ...[
            _PaymentCard(
              item: items[i],
              status: _statusOf(items[i]),
              amountText: _amountText(items[i]),
              eventText: _eventText(items[i]),
              userText: _userText(items[i]),
              ticketCount: _ticketCount(items[i]),
              createdAt: _asDate(items[i]['createdAt']),
              updatedAt: _asDate(items[i]['updatedAt']),
              provider: (items[i]['provider'] ??
                      items[i]['paymentProvider'] ??
                      '--')
                  .toString(),
              reference: (items[i]['reference'] ??
                      items[i]['paymentReference'] ??
                      '--')
                  .toString(),
              canUpdate: _canUpdatePayment(items[i]),
              onConfirm: () => _confirmPayment(items[i]),
              onFail: () => _failPayment(items[i]),
            )
                .animate()
                .fadeIn(
                  duration: 450.ms,
                  delay: Duration(milliseconds: 40 + i * 65),
                )
                .slideY(
                  begin: 0.15,
                  curve: Curves.easeOutCubic,
                  duration: 400.ms,
                  delay: Duration(milliseconds: 40 + i * 65),
                ),
            const SizedBox(height: 12),
          ],
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Filters Panel
// ─────────────────────────────────────────────────────────────────────────────

class _FiltersPanel extends StatelessWidget {
  const _FiltersPanel({
    required this.all,
    required this.page,
    required this.totalPages,
    required this.statusFilter,
    required this.userIdController,
    required this.eventIdController,
    required this.onAllChanged,
    required this.onPrevious,
    required this.onNext,
    required this.onStatusChanged,
    required this.onApply,
    required this.onClear,
  });

  final bool all;
  final int page;
  final int totalPages;
  final String statusFilter;
  final TextEditingController userIdController;
  final TextEditingController eventIdController;
  final ValueChanged<bool> onAllChanged;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final ValueChanged<String> onStatusChanged;
  final VoidCallback onApply;
  final VoidCallback onClear;

  static const _statusFilters = [
    'ALL', 'PENDING', 'PAID', 'FAILED', 'REFUNDED',
  ];

  static Color _statusColor(String s) => switch (s) {
        'PAID' => AppTheme.success,
        'PENDING' => AppTheme.warning,
        'FAILED' || 'REFUNDED' => AppTheme.error,
        _ => AppTheme.textSecondary,
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Pagination toggle
          Row(
            children: [
              _ToggleChip(
                label: 'Todas',
                selected: all,
                onTap: () => onAllChanged(true),
              ),
              const SizedBox(width: 6),
              _ToggleChip(
                label: 'Paginadas',
                selected: !all,
                onTap: () => onAllChanged(false),
              ),
              const Spacer(),
              if (!all) ...[
                _PageBtn(icon: Icons.chevron_left_rounded, onTap: onPrevious),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '$page / $totalPages',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                _PageBtn(icon: Icons.chevron_right_rounded, onTap: onNext),
              ],
            ],
          ),
          const SizedBox(height: 12),
          // Status chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _statusFilters
                  .map(
                    (s) => Padding(
                      padding: const EdgeInsets.only(right: 7),
                      child: GestureDetector(
                        onTap: () => onStatusChanged(s),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: statusFilter == s
                                ? (s == 'ALL'
                                        ? AppTheme.brandPrimary
                                        : _statusColor(s))
                                    .withValues(alpha: 0.18)
                                : AppTheme.surfaceRaised,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: statusFilter == s
                                  ? (s == 'ALL'
                                          ? AppTheme.brandPrimary
                                          : _statusColor(s))
                                      .withValues(alpha: 0.45)
                                  : AppTheme.divider,
                            ),
                          ),
                          child: Text(
                            s,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: statusFilter == s
                                  ? (s == 'ALL'
                                      ? AppTheme.brandPrimary
                                      : _statusColor(s))
                                  : AppTheme.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 12),
          // Search fields
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: userIdController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'User ID',
                    prefixIcon: const Icon(Icons.person_outline_rounded,
                        size: 18, color: AppTheme.textSecondary),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: eventIdController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Event ID',
                    prefixIcon: const Icon(Icons.event_outlined,
                        size: 18, color: AppTheme.textSecondary),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    isDense: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onApply,
                  icon: const Icon(Icons.search_rounded, size: 18),
                  label: const Text('Aplicar filtros'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: onClear,
                icon: const Icon(Icons.clear_rounded, size: 18),
                label: const Text('Limpiar'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ToggleChip extends StatelessWidget {
  const _ToggleChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.brandPrimary.withValues(alpha: 0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? AppTheme.brandPrimary.withValues(alpha: 0.45)
                : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? AppTheme.brandPrimary : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _PageBtn extends StatelessWidget {
  const _PageBtn({required this.icon, this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: enabled
              ? AppTheme.brandPrimary.withValues(alpha: 0.12)
              : AppTheme.surfaceRaised,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: enabled
                ? AppTheme.brandPrimary.withValues(alpha: 0.30)
                : AppTheme.divider,
          ),
        ),
        child: Icon(
          icon,
          size: 16,
          color: enabled ? AppTheme.brandPrimary : AppTheme.textSecondary,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Payment Card
// ─────────────────────────────────────────────────────────────────────────────

class _PaymentCard extends StatefulWidget {
  const _PaymentCard({
    required this.item,
    required this.status,
    required this.amountText,
    required this.eventText,
    required this.userText,
    required this.ticketCount,
    required this.createdAt,
    required this.updatedAt,
    required this.provider,
    required this.reference,
    required this.canUpdate,
    required this.onConfirm,
    required this.onFail,
  });

  final Map<String, dynamic> item;
  final String status;
  final String amountText;
  final String eventText;
  final String userText;
  final int ticketCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String provider;
  final String reference;
  final bool canUpdate;
  final VoidCallback onConfirm;
  final VoidCallback onFail;

  @override
  State<_PaymentCard> createState() => _PaymentCardState();
}

class _PaymentCardState extends State<_PaymentCard> {
  static Color _accentColor(String status) => switch (status) {
        'PAID' => AppTheme.success,
        'PENDING' => AppTheme.warning,
        'FAILED' => AppTheme.error,
        'REFUNDED' => AppTheme.info,
        _ => AppTheme.textSecondary,
      };

  static Color _bgColor(String status) => switch (status) {
        'PAID' => const Color(0xFF041A0D),
        'PENDING' => const Color(0xFF1A1000),
        'FAILED' => const Color(0xFF1A0408),
        'REFUNDED' => const Color(0xFF081020),
        _ => AppTheme.surfaceRaised,
      };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final accent = _accentColor(widget.status);
    final bg = _bgColor(widget.status);
    final id = widget.item['id'] ?? '--';

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.08),
            blurRadius: 22,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Amount header ──────────────────────────────────────────
            Container(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [bg, accent.withValues(alpha: 0.06)],
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Amount bubble
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pago #$id',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppTheme.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.amountText,
                          style: GoogleFonts.poppins(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: accent,
                            height: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  StatusBadge(value: widget.status),
                ],
              ),
            ),
            // ── Details grid ───────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _DetailItem(
                          icon: Icons.event_outlined,
                          label: 'Evento',
                          value: widget.eventText,
                        ),
                      ),
                      Expanded(
                        child: _DetailItem(
                          icon: Icons.person_outline_rounded,
                          label: 'Usuario',
                          value: widget.userText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _DetailItem(
                          icon: Icons.confirmation_num_outlined,
                          label: 'Boletas',
                          value: '${widget.ticketCount}',
                        ),
                      ),
                      Expanded(
                        child: _DetailItem(
                          icon: Icons.payment_rounded,
                          label: 'Provider',
                          value: widget.provider,
                        ),
                      ),
                    ],
                  ),
                  if (widget.reference != '--') ...[
                    const SizedBox(height: 10),
                    _DetailItem(
                      icon: Icons.tag_rounded,
                      label: 'Referencia',
                      value: widget.reference,
                      fullWidth: true,
                    ),
                  ],
                  const SizedBox(height: 10),
                  _DetailItem(
                    icon: Icons.calendar_today_rounded,
                    label: 'Creado',
                    value: formatHumanDate(widget.createdAt),
                    fullWidth: true,
                  ),
                  if (widget.updatedAt != null) ...[
                    const SizedBox(height: 6),
                    _DetailItem(
                      icon: Icons.update_rounded,
                      label: 'Actualizado',
                      value: formatHumanDate(widget.updatedAt),
                      fullWidth: true,
                    ),
                  ],
                ],
              ),
            ),
            // ── Admin actions ──────────────────────────────────────────
            if (widget.canUpdate) ...[
              Divider(height: 1, color: AppTheme.divider.withValues(alpha: 0.5)),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: widget.onConfirm,
                        icon: const Icon(Icons.check_circle_outline_rounded,
                            size: 18),
                        label: const Text('Confirmar'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.success,
                          minimumSize: const Size(0, 42),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: widget.onFail,
                        icon: const Icon(Icons.cancel_outlined, size: 18),
                        label: const Text('Fallar'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.error,
                          side: BorderSide(
                              color: AppTheme.error.withValues(alpha: 0.45)),
                          minimumSize: const Size(0, 42),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else
              const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _DetailItem extends StatelessWidget {
  const _DetailItem({
    required this.icon,
    required this.label,
    required this.value,
    this.fullWidth = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: AppTheme.brandPrimary.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 14, color: AppTheme.brandPrimary),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textSecondary,
                ),
              ),
              Text(
                value,
                maxLines: fullWidth ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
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

// ─────────────────────────────────────────────────────────────────────────────
// Misc helpers
// ─────────────────────────────────────────────────────────────────────────────

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({
    required this.icon,
    required this.message,
    required this.color,
  });

  final IconData icon;
  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: color,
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
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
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
              'No tienes permiso para leer pagos.',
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

class _SkeletonPaymentCard extends StatelessWidget {
  const _SkeletonPaymentCard({required this.index});
  final int index;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 155,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Column(
        children: [
          Container(
            height: 70,
            color: AppTheme.surfaceMuted,
            padding: const EdgeInsets.all(18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Bone(width: 60, height: 12, radius: 5),
                    const SizedBox(height: 6),
                    _Bone(width: 110, height: 22, radius: 7),
                  ],
                ),
                const Spacer(),
                _Bone(width: 60, height: 22, radius: 11),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                _Bone(width: 90, height: 38, radius: 10),
                const SizedBox(width: 12),
                _Bone(width: 90, height: 38, radius: 10),
                const SizedBox(width: 12),
                _Bone(width: 90, height: 38, radius: 10),
              ],
            ),
          ),
        ],
      ),
    )
        .animate(
          delay: Duration(milliseconds: index * 90),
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

class _EmptyPaymentsState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60),
      child: Column(
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF041A0D), AppTheme.success],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.success.withValues(alpha: 0.28),
                  blurRadius: 30,
                  spreadRadius: 2,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.payments_outlined,
              size: 36,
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
            'Sin pagos',
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ).animate().fadeIn(delay: 200.ms),
          const SizedBox(height: 8),
          Text(
            'No hay pagos que coincidan con los filtros.',
            style: Theme.of(context).textTheme.bodySmall,
          ).animate().fadeIn(delay: 330.ms),
        ],
      ),
    );
  }
}
