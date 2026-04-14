import 'package:electiva_movil/core/session/session_controller.dart';
import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:electiva_movil/core/ui/empty_notifications_state.dart';
import 'package:electiva_movil/core/ui/not_found_state.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';
import 'package:electiva_movil/features/modules/presentation/ticket_purchase_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

class AssistantDashboardPage extends StatefulWidget {
  const AssistantDashboardPage({
    super.key,
    required this.sessionController,
    required this.modulesService,
    required this.onLogout,
  });

  final SessionController sessionController;
  final ModulesService modulesService;
  final Future<void> Function() onLogout;

  @override
  State<AssistantDashboardPage> createState() => _AssistantDashboardPageState();
}

class _AssistantDashboardPageState extends State<AssistantDashboardPage> {
  final _date = DateFormat('EEE d MMM, HH:mm', 'es');
  static const _filters = ['TODOS', 'HOY', 'SEMANA', 'GRATIS', 'NUEVOS'];

  int _tab = 0;
  int _ticketTab = 0;
  bool _loading = true;
  bool _onlyUnread = false;
  String _search = '';
  String _filter = 'TODOS';
  String? _error;
  bool _ticketCreateForbidden = false;

  List<Map<String, dynamic>> _events = const [];
  List<Map<String, dynamic>> _sites = const [];
  List<Map<String, dynamic>> _tickets = const [];
  List<Map<String, dynamic>> _notifications = const [];

  bool get _canCreateTicket =>
      widget.sessionController.hasPermission('CREATE_TICKET');
  bool get _canReadTickets =>
      widget.sessionController.hasPermission('READ_TICKETS');
  bool get _canReadNotifications =>
      widget.sessionController.hasPermission('READ_NOTIFICATIONS');
  bool get _canUpdateNotifications =>
      widget.sessionController.hasPermission('UPDATE_NOTIFICATION');
  bool get _isEmailVerified => true; // Always allow, no email verification required

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final futures = <Future<dynamic>>[
        widget.modulesService.getEvents(all: true, limit: 40),
        widget.modulesService.getSites(all: true, limit: 20),
        if (_canReadTickets)
          widget.modulesService.getTickets(all: true, limit: 40),
        if (_canReadNotifications)
          widget.modulesService.getNotifications(all: true, limit: 40),
      ];

      final data = await Future.wait<dynamic>(futures);
      var idx = 0;
      final events = (data[idx++] as PagedResult).items;
      final sites = (data[idx++] as PagedResult).items;
      final tickets = _canReadTickets
          ? (data[idx++] as PagedResult).items
          : <Map<String, dynamic>>[];
      final notifications = _canReadNotifications
          ? (data[idx++] as PagedResult).items
          : <Map<String, dynamic>>[];

      if (!mounted) return;
      setState(() {
        _events = events;
        _sites = sites;
        _tickets = tickets;
        _notifications = notifications;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  DateTime? _asDate(dynamic raw) {
    if (raw is String) {
      return DateTime.tryParse(raw)?.toLocal();
    }
    return null;
  }

  int? _asInt(dynamic raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw);
    return null;
  }

  double? _asDouble(dynamic raw) {
    if (raw is double) return raw;
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw);
    return null;
  }

  String _fmtDate(dynamic raw) {
    final date = _asDate(raw);
    if (date == null) return '--';
    return _date.format(date);
  }

  bool _matchesFilter(Map<String, dynamic> event) {
    final now = DateTime.now();
    final start = _asDate(event['startTime']);
    final created = _asDate(event['createdAt']);
    final desc = (event['description'] ?? '').toString().toLowerCase();

    return switch (_filter) {
      'HOY' =>
        start != null &&
            start.year == now.year &&
            start.month == now.month &&
            start.day == now.day,
      'SEMANA' =>
        start != null &&
            start.isAfter(now.subtract(const Duration(days: 1))) &&
            start.isBefore(now.add(const Duration(days: 7))),
      'GRATIS' =>
        (_asDouble(event['price']) ?? -1) == 0 ||
            desc.contains('gratis') ||
            desc.contains('free'),
      'NUEVOS' =>
        created != null &&
            created.isAfter(now.subtract(const Duration(days: 10))),
      _ => true,
    };
  }

  List<Map<String, dynamic>> _filteredEvents() {
    final q = _search.trim().toLowerCase();
    return _events.where((event) {
      final matchesSearch =
          q.isEmpty ||
          [
            event['name']?.toString() ?? '',
            event['description']?.toString() ?? '',
            event['type']?.toString() ?? '',
            (event['site'] as Map?)?['name']?.toString() ?? '',
          ].any((v) => v.toLowerCase().contains(q));
      return matchesSearch && _matchesFilter(event);
    }).toList();
  }

  bool _hasTicketForEvent(int eventId) {
    for (final ticket in _tickets) {
      if (_asInt(ticket['eventId']) == eventId && _blocksNewPurchase(ticket)) {
        return true;
      }
    }
    return false;
  }

  bool _blocksNewPurchase(Map<String, dynamic> ticket) {
    final status = (ticket['status'] ?? '').toString().toUpperCase();
    if (status.contains('CANCEL') ||
        status.contains('FAILED') ||
        status.contains('REFUND') ||
        status.contains('EXPIRED')) {
      return false;
    }
    return true;
  }

  Future<void> _buyTicket(Map<String, dynamic> event) async {
    if (!_canCreateTicket || _ticketCreateForbidden) {
      _snack('No tienes permiso para comprar tickets.');
      return;
    }
    if (!_isEmailVerified) {
      _snack(
        'Verifica tu correo antes de comprar tickets. Si no te llego el email, usa "Solicitar verificacion" en acceso.',
      );
      return;
    }
    final eventId = _asInt(event['id']);
    if (eventId == null) {
      _snack('Evento invalido.');
      return;
    }
    if (_hasTicketForEvent(eventId)) {
      _snack('Ya compraste ticket para este evento.');
      return;
    }
    Map<String, dynamic>? capacity;
    try {
      capacity = await widget.modulesService.getEventCapacity(eventId);
    } catch (_) {}

    if (!mounted) {
      return;
    }

    final purchase = await showTicketPurchaseDialog(
      context,
      eventName: (event['name'] ?? 'Evento').toString(),
      capacity: capacity,
      unitPrice: _asDouble(event['price']),
    );
    if (purchase == null) {
      return;
    }
    try {
      await widget.modulesService.createTicket(
        eventId: eventId,
        quantity: purchase.quantity,
        promotionCode: purchase.promotionCode,
      );
      _snack('Ticket creado en PENDING. Espera confirmacion del admin.');
      await _load();
    } catch (error) {
      if (error is ApiException && error.statusCode == 403) {
        if (mounted) {
          setState(() {
            _ticketCreateForbidden = true;
          });
        }
        _snack(
          'El backend rechazo CREATE_TICKET para tu usuario. Pide el permiso y vuelve a iniciar sesion.',
        );
        return;
      }
      _snack(error.toString());
    }
  }

  bool _isUnread(Map<String, dynamic> item) {
    final status = (item['status'] ?? '').toString().toUpperCase();
    if (status.contains('UNREAD')) return true;
    final isRead = item['isRead'];
    if (isRead is bool) return !isRead;
    return item['readAt'] == null;
  }

  Future<void> _markRead(Map<String, dynamic> item) async {
    if (!_canUpdateNotifications) return;
    final id = _asInt(item['id']);
    if (id == null) return;
    try {
      await widget.modulesService.markNotificationAsRead(id);
      if (!mounted) return;
      setState(() {
        _notifications = _notifications.map((e) {
          if (_asInt(e['id']) != id) return e;
          return {...e, 'isRead': true, 'status': 'READ'};
        }).toList();
      });
    } catch (error) {
      _snack(error.toString());
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  _TicketState _ticketState(Map<String, dynamic> ticket) {
    final status = (ticket['status'] ?? '').toString().toUpperCase();
    if (status.contains('EXPIRED') ||
        status.contains('CANCEL') ||
        status.contains('FAILED') ||
        status.contains('REFUND')) {
      return _TicketState.expired;
    }
    if (status.contains('USED') ||
        status.contains('VALID') ||
        ticket['validated'] == true) {
      return _TicketState.used;
    }
    return _TicketState.active;
  }

  String _paymentStatus(Map<String, dynamic> ticket) {
    final direct = (ticket['paymentStatus'] ?? '').toString().toUpperCase();
    if (direct.isNotEmpty) {
      return direct;
    }
    final payment = ticket['payment'];
    if (payment is Map) {
      final nested = (payment['status'] ?? '').toString().toUpperCase();
      if (nested.isNotEmpty) {
        return nested;
      }
    }
    return '--';
  }

  bool _canCancelTicket(Map<String, dynamic> ticket) {
    final state = _ticketState(ticket);
    if (state != _TicketState.active) {
      return false;
    }
    final status = (ticket['status'] ?? '').toString().toUpperCase();
    return status.contains('PENDING') ||
        status.contains('PAID') ||
        status.contains('ACTIVE');
  }

  Future<void> _cancelTicket(Map<String, dynamic> ticket) async {
    final id = _asInt(ticket['id']);
    if (id == null) {
      _snack('No se pudo identificar la boleta.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Cancelar boleta'),
          content: const Text(
            'La boleta cambiara a estado CANCELLED. Esta accion no se puede deshacer.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Volver'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Cancelar boleta'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) {
      return;
    }
    try {
      await widget.modulesService.cancelTicket(id);
      _snack('Boleta cancelada.');
      await _load();
    } catch (error) {
      _snack(error.toString());
    }
  }

  String _qr(Map<String, dynamic> item) {
    for (final key in ['codeQr', 'codeQR', 'qrCode', 'code']) {
      final value = item[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return '';
  }

  Widget _searchBar() {
    return TextField(
      onChanged: (v) => setState(() => _search = v),
      decoration: const InputDecoration(
        hintText: 'Buscar eventos, lugares o categorias',
        prefixIcon: Icon(Icons.search),
      ),
    );
  }

  Widget _homeTab() {
    final events = _filteredEvents();
    final featured = events.take(5).toList();
    final upcoming = events.skip(5).take(8).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: const LinearGradient(
                colors: [Color(0xFF3B82F6), Color(0xFF7B4DFF)],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Descubre momentos inolvidables',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Explora, guarda y compra tu proximo evento.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
                const SizedBox(height: 12),
                _GradientButton(
                  label: 'Explorar ahora',
                  icon: Icons.arrow_forward,
                  invert: true,
                  onTap: () => setState(() => _tab = 1),
                ),
              ],
            ),
          ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.08, end: 0),
          const SizedBox(height: 14),
          _searchBar(),
          const SizedBox(height: 12),
          _Section(
            title: 'Eventos destacados',
            subtitle: 'Seleccion curada para ti',
          ),
          const SizedBox(height: 10),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (_error != null) _ErrorCard(message: _error!),
          if (!_loading && featured.isEmpty && _error == null)
            const _EmptyCard(
              title: 'Sin eventos ahora',
              subtitle: 'Intenta mas tarde para ver nuevos eventos.',
            ),
          if (featured.isNotEmpty)
            SizedBox(
              height: 236,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemBuilder: (context, index) {
                  final event = featured[index];
                  return SizedBox(
                        width: 280,
                        child: _EventCard(
                          event: event,
                          dateLabel: _fmtDate(event['startTime']),
                          onBuy: () => _buyTicket(event),
                          canBuy:
                              _canCreateTicket &&
                              !_ticketCreateForbidden &&
                              _isEmailVerified,
                          hasTicket: _hasTicketForEvent(
                            _asInt(event['id']) ?? -1,
                          ),
                        ),
                      )
                      .animate(delay: (index * 80).ms)
                      .fadeIn()
                      .slideX(begin: 0.16, end: 0);
                },
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemCount: featured.length,
              ),
            ),
          const SizedBox(height: 14),
          _Section(title: 'Proximos eventos', subtitle: 'Planifica tu semana'),
          const SizedBox(height: 8),
          for (var i = 0; i < upcoming.length; i++)
            _EventRow(
                  event: upcoming[i],
                  dateLabel: _fmtDate(upcoming[i]['startTime']),
                )
                .animate(delay: (70 + i * 70).ms)
                .fadeIn()
                .slideY(begin: 0.1, end: 0),
          const SizedBox(height: 14),
          _Section(title: 'Sitios recomendados', subtitle: 'Lugares populares'),
          const SizedBox(height: 8),
          for (final site in _sites.take(5)) _VenueCard(site: site),
        ],
      ),
    );
  }

  Widget _exploreTab() {
    final events = _filteredEvents();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
        children: [
          const _Section(
            title: 'Explorar eventos',
            subtitle: 'Busca y filtra en segundos',
          ),
          const SizedBox(height: 10),
          _searchBar(),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in _filters)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(f),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (!_loading && events.isEmpty)
            const _EmptyCard(
              title: 'No hay resultados',
              subtitle: 'Cambia los filtros o la busqueda.',
            ),
          for (var i = 0; i < events.length; i++)
            _EventRow(
              event: events[i],
              dateLabel: _fmtDate(events[i]['startTime']),
              trailingAction:
                  _canCreateTicket &&
                      !_ticketCreateForbidden &&
                      _isEmailVerified
                  ? OutlinedButton(
                      onPressed: () => _buyTicket(events[i]),
                      child: const Text('Comprar'),
                    )
                  : null,
            ).animate(delay: (i * 60).ms).fadeIn().slideY(begin: 0.1, end: 0),
        ],
      ),
    );
  }

  Widget _ticketsTab() {
    final tickets = _tickets.where((ticket) {
      final state = _ticketState(ticket);
      return switch (_ticketTab) {
        0 => state == _TicketState.active,
        1 => state == _TicketState.used,
        _ => state == _TicketState.expired,
      };
    }).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
        children: [
          const _Section(
            title: 'Mis tickets',
            subtitle: 'Ordenados por estado',
          ),
          const SizedBox(height: 10),
          if (!_canReadTickets)
            const _EmptyCard(
              title: 'Sin acceso a tickets',
              subtitle: 'Tu rol necesita READ_TICKETS.',
            ),
          if (_canReadTickets) ...[
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Activos'),
                  selected: _ticketTab == 0,
                  onSelected: (_) => setState(() => _ticketTab = 0),
                ),
                ChoiceChip(
                  label: const Text('Usados'),
                  selected: _ticketTab == 1,
                  onSelected: (_) => setState(() => _ticketTab = 1),
                ),
                ChoiceChip(
                  label: const Text('Vencidos'),
                  selected: _ticketTab == 2,
                  onSelected: (_) => setState(() => _ticketTab = 2),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (tickets.isEmpty)
              const _EmptyCard(
                title: 'Aun no tienes tickets',
                subtitle: 'Compra uno desde la seccion explorar.',
              ),
            for (var i = 0; i < tickets.length; i++)
              Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          height: 64,
                          width: 64,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F4FF),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: _qr(tickets[i]).isEmpty
                              ? const Icon(Icons.qr_code_2)
                              : QrImageView(
                                  data: _qr(tickets[i]),
                                  backgroundColor: Colors.white,
                                ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (((tickets[i]['event'] as Map?)?['name']) ??
                                        'Evento')
                                    .toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text('Ticket #${tickets[i]['id'] ?? '--'}'),
                              const SizedBox(height: 2),
                              Text(
                                'Cantidad: ${tickets[i]['quantity'] ?? 1} | Pago: ${_paymentStatus(tickets[i])}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              if (_canCancelTicket(tickets[i])) ...[
                                const SizedBox(height: 8),
                                OutlinedButton.icon(
                                  onPressed: () => _cancelTicket(tickets[i]),
                                  icon: const Icon(Icons.cancel_outlined),
                                  label: const Text('Cancelar boleta'),
                                ),
                              ],
                            ],
                          ),
                        ),
                        _TicketBadge(state: _ticketState(tickets[i])),
                      ],
                    ),
                  )
                  .animate(delay: (70 + i * 70).ms)
                  .fadeIn()
                  .slideY(begin: 0.1, end: 0),
          ],
        ],
      ),
    );
  }

  Widget _notificationsTab() {
    final items = _onlyUnread
        ? _notifications.where(_isUnread).toList()
        : _notifications;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
        children: [
          const _Section(
            title: 'Notificaciones',
            subtitle: 'Novedades en tus eventos',
          ),
          const SizedBox(height: 10),
          if (!_canReadNotifications)
            const _EmptyCard(
              title: 'Sin acceso a notificaciones',
              subtitle: 'Tu rol necesita READ_NOTIFICATIONS.',
            ),
          if (_canReadNotifications) ...[
            Row(
              children: [
                const Text('Solo no leidas'),
                const Spacer(),
                Switch(
                  value: _onlyUnread,
                  onChanged: (v) => setState(() => _onlyUnread = v),
                ),
              ],
            ),
            if (items.isEmpty)
              AppEmptyNotificationsView(
                compact: true,
                eyebrow: 'Assistant inbox',
                title: 'Todo al dia',
                description: 'No hay notificaciones nuevas.',
                actionLabel: 'Actualizar',
                onAction: _load,
                tags: const <String>[
                  'Sin pendientes',
                  'Inbox limpia',
                  'Todo leido',
                ],
              ),
            for (var i = 0; i < items.length; i++)
              Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _isUnread(items[i])
                          ? const Color(0xFFEFF3FF)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (items[i]['title'] ?? '--').toString(),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text((items[i]['message'] ?? '--').toString()),
                        if (_canUpdateNotifications && _isUnread(items[i])) ...[
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: () => _markRead(items[i]),
                            child: const Text('Marcar como leida'),
                          ),
                        ],
                      ],
                    ),
                  )
                  .animate(delay: (60 + i * 60).ms)
                  .fadeIn()
                  .slideY(begin: 0.1, end: 0),
          ],
        ],
      ),
    );
  }

  Widget _profileTab() {
    final name = widget.sessionController.displayName;
    final email = widget.sessionController.session?.email ?? '--';
    final role = widget.sessionController.role;
    final emailVerified =
        widget.sessionController.session?.emailVerified == true;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 120),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            children: [
              Container(
                height: 72,
                width: 72,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [Color(0xFF3B82F6), Color(0xFF7B4DFF)],
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  name.isEmpty
                      ? 'U'
                      : name.trim().substring(0, 1).toUpperCase(),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(name, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                email,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 420.ms).slideY(begin: 0.1, end: 0),
        const SizedBox(height: 12),
        _ProfileTile(
          icon: Icons.explore_outlined,
          title: 'Explorar eventos',
          subtitle: 'Descubre nuevas experiencias',
          onTap: () => setState(() => _tab = 1),
        ),
        _ProfileTile(
          icon: Icons.confirmation_num_outlined,
          title: 'Mis tickets',
          subtitle: 'Gestiona tus boletas',
          onTap: () => setState(() => _tab = 2),
        ),
        _ProfileTile(
          icon: Icons.notifications_none_outlined,
          title: 'Notificaciones',
          subtitle: 'Revisa novedades',
          onTap: () => setState(() => _tab = 3),
        ),
        const SizedBox(height: 10),
        _GradientButton(
          label: 'Cerrar sesion',
          icon: Icons.logout,
          onTap: widget.onLogout,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = ApiException.isNotFound(_error)
        ? Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: AppNotFoundView(
                  compact: true,
                  eyebrow: 'Assistant 404',
                  title: 'No encontramos este panel',
                  description:
                      'La carga del dashboard del asistente devolvio 404 para alguno de los recursos base.',
                  actionLabel: 'Reintentar',
                  onAction: _load,
                ),
              ),
            ),
          )
        : switch (_tab) {
            0 => _homeTab(),
            1 => _exploreTab(),
            2 => _ticketsTab(),
            3 => _notificationsTab(),
            _ => _profileTab(),
          };

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: Stack(
        children: [
          const _Background(),
          SafeArea(child: body),
        ],
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (v) => setState(() => _tab = v),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                label: 'Inicio',
              ),
              NavigationDestination(
                icon: Icon(Icons.explore_outlined),
                label: 'Explorar',
              ),
              NavigationDestination(
                icon: Icon(Icons.confirmation_num_outlined),
                label: 'Tickets',
              ),
              NavigationDestination(
                icon: Icon(Icons.notifications_none_outlined),
                label: 'Notificaciones',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                label: 'Perfil',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _TicketState { active, used, expired }

class _Background extends StatelessWidget {
  const _Background();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFEFF3FF), Color(0xFFF8F9FF), Color(0xFFF2F5FF)],
        ),
      ),
      child: Stack(
        children: const [
          Positioned(
            top: -80,
            left: -70,
            child: _Bubble(size: 260, color: Color(0x443B82F6)),
          ),
          Positioned(
            top: 140,
            right: -60,
            child: _Bubble(size: 220, color: Color(0x447B4DFF)),
          ),
          Positioned(
            bottom: -90,
            right: -80,
            child: _Bubble(size: 300, color: Color(0x333B82F6)),
          ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 2),
        Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _GradientButton extends StatelessWidget {
  const _GradientButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.invert = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool invert;

  @override
  Widget build(BuildContext context) {
    final fg = invert ? const Color(0xFF5A32CC) : Colors.white;
    return SizedBox(
      height: 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: invert
              ? const LinearGradient(colors: [Colors.white, Color(0xFFF5F7FF)])
              : const LinearGradient(
                  colors: [Color(0xFF3B82F6), Color(0xFF7B4DFF)],
                ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: fg),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEF4444).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(message),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(subtitle, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.event,
    required this.dateLabel,
    required this.onBuy,
    required this.canBuy,
    required this.hasTicket,
  });

  final Map<String, dynamic> event;
  final String dateLabel;
  final VoidCallback onBuy;
  final bool canBuy;
  final bool hasTicket;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 110,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: const LinearGradient(
                  colors: [Color(0xFF3B82F6), Color(0xFF7B4DFF)],
                ),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.local_activity_outlined,
                color: Colors.white,
                size: 30,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              (event['name'] ?? '--').toString(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(dateLabel, style: Theme.of(context).textTheme.bodySmall),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: hasTicket || !canBuy ? null : onBuy,
                child: Text(hasTicket ? 'Ticket comprado' : 'Comprar ticket'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({
    required this.event,
    required this.dateLabel,
    this.trailingAction,
  });

  final Map<String, dynamic> event;
  final String dateLabel;
  final Widget? trailingAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          Container(
            height: 62,
            width: 62,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: const LinearGradient(
                colors: [Color(0xFF3B82F6), Color(0xFF7B4DFF)],
              ),
            ),
            child: const Icon(Icons.event_outlined, color: Colors.white),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (event['name'] ?? '--').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(dateLabel, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          trailingAction ?? const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}

class _VenueCard extends StatelessWidget {
  const _VenueCard({required this.site});

  final Map<String, dynamic> site;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: const Color(0xFFEFF3FF),
            ),
            child: const Icon(Icons.place_outlined),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (site['name'] ?? '--').toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  (site['ubication'] ?? '--').toString(),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: const Color(0xFF5A32CC)),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _TicketBadge extends StatelessWidget {
  const _TicketBadge({required this.state});

  final _TicketState state;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (state) {
      _TicketState.active => ('ACTIVO', const Color(0xFF3B82F6)),
      _TicketState.used => ('USADO', const Color(0xFF22C55E)),
      _TicketState.expired => ('VENCIDO', const Color(0xFFEF4444)),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        color: color.withValues(alpha: 0.12),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
