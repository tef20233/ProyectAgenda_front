import 'package:electiva_movil/core/session/session_controller.dart';
import 'package:electiva_movil/core/ui/responsive_layout.dart';
import 'package:electiva_movil/features/app_shell/presentation/forbidden_page.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';
import 'package:electiva_movil/features/modules/presentation/agendas_page.dart';
import 'package:electiva_movil/features/modules/presentation/events_page.dart';
import 'package:electiva_movil/features/modules/presentation/notifications_page.dart';
import 'package:electiva_movil/features/modules/presentation/payments_page.dart';
import 'package:electiva_movil/features/modules/presentation/security_page.dart';
import 'package:electiva_movil/features/modules/presentation/sites_page.dart';
import 'package:electiva_movil/features/modules/presentation/surveys_page.dart';
import 'package:electiva_movil/features/modules/presentation/tickets_page.dart';
import 'package:electiva_movil/features/modules/presentation/module_widgets.dart';
import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

enum _CreatorDashboardTab {
  summary('Resumen'),
  events('Eventos'),
  modules('Modulos');

  const _CreatorDashboardTab(this.label);

  final String label;
}

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.sessionController,
    required this.modulesService,
    required this.onLogout,
  });

  final SessionController sessionController;
  final ModulesService modulesService;
  final Future<void> Function() onLogout;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _loadingDashboard = true;
  String? _dashboardError;
  _CreatorDashboardTab _selectedTab = _CreatorDashboardTab.modules;
  List<_CreatorEventSnapshot> _eventSnapshots = const [];

  bool _canAny(Iterable<String> permissions) {
    for (final permission in permissions) {
      if (widget.sessionController.hasPermission(permission)) {
        return true;
      }
    }
    return false;
  }

  bool _has(String permission) =>
      widget.sessionController.hasPermission(permission);

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _openModule(
    BuildContext context, {
    required Iterable<String> requiredPermissions,
    required Widget page,
    bool adminOnly = false,
  }) async {
    if (adminOnly && !widget.sessionController.isAdmin) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const ForbiddenPage(
            title: 'Solo admin',
            message: 'Este modulo solo esta disponible para el rol admin.',
          ),
        ),
      );
      return;
    }

    final hasPermission = _canAny(requiredPermissions);
    if (!hasPermission) {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const ForbiddenPage()));
      return;
    }

    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  List<_ModuleCardData> _buildModules(BuildContext context) {
    return <_ModuleCardData>[
      _ModuleCardData(
        title: 'Sedes',
        subtitle: 'Sitios, detalle y eventos asociados',
        icon: Icons.location_city_outlined,
        color: AppTheme.accentSky,
        permissions: const {
          'READ_SITES',
          'CREATE_SITE',
          'UPDATE_SITE',
          'DELETE_SITE',
        },
        onOpen: () => _openModule(
          context,
          requiredPermissions: const {
            'READ_SITES',
            'CREATE_SITE',
            'UPDATE_SITE',
            'DELETE_SITE',
          },
          page: SitesPage(
            service: widget.modulesService,
            canCreate: _has('CREATE_SITE'),
            canUpdate: _has('UPDATE_SITE'),
            canDelete: _has('DELETE_SITE'),
            currentUserId: widget.sessionController.session?.userId,
            isAdmin: widget.sessionController.isAdmin,
          ),
        ),
      ),
      _ModuleCardData(
        title: 'Eventos',
        subtitle: 'Eventos, estado y agenda por horas',
        icon: Icons.event_note_outlined,
        color: AppTheme.brandGradientEnd,
        permissions: const {
          'READ_EVENTS',
          'CREATE_EVENT',
          'UPDATE_EVENT',
          'DELETE_EVENT',
        },
        onOpen: () => _openModule(
          context,
          requiredPermissions: const {
            'READ_EVENTS',
            'CREATE_EVENT',
            'UPDATE_EVENT',
            'DELETE_EVENT',
          },
          page: EventsModulePage(
            service: widget.modulesService,
            canCreate: _has('CREATE_EVENT'),
            canUpdate: _has('UPDATE_EVENT'),
            canDelete: _has('DELETE_EVENT'),
            currentUserId: widget.sessionController.session?.userId,
            isAdmin: widget.sessionController.isAdmin,
          ),
        ),
      ),
      _ModuleCardData(
        title: 'Agendas',
        subtitle: 'Crear, editar y eliminar actividades',
        icon: Icons.schedule_outlined,
        color: AppTheme.accentViolet,
        permissions: const {
          'CREATE_AGENDA',
          'UPDATE_AGENDA',
          'DELETE_AGENDA',
          'READ_EVENTS',
        },
        onOpen: () => _openModule(
          context,
          requiredPermissions: const {
            'CREATE_AGENDA',
            'UPDATE_AGENDA',
            'DELETE_AGENDA',
            'READ_EVENTS',
          },
          page: AgendasPage(
            service: widget.modulesService,
            canCreate: _has('CREATE_AGENDA'),
            canUpdate: _has('UPDATE_AGENDA'),
            canDelete: _has('DELETE_AGENDA'),
          ),
        ),
      ),
      _ModuleCardData(
        title: 'Tickets',
        subtitle: 'Compra, QR y validacion',
        icon: Icons.confirmation_num_outlined,
        color: AppTheme.brandGradientEnd,
        permissions: const {'READ_TICKETS', 'CREATE_TICKET', 'VALIDATE_TICKET'},
        onOpen: () => _openModule(
          context,
          requiredPermissions: const {
            'READ_TICKETS',
            'CREATE_TICKET',
            'VALIDATE_TICKET',
          },
        page: TicketsPage(
            service: widget.modulesService,
            canCreate: _has('CREATE_TICKET'),
            canRead: _has('READ_TICKETS'),
            canValidate: _has('VALIDATE_TICKET'),
            emailVerified:
                widget.sessionController.session?.emailVerified == true,
            canDelete: widget.sessionController.isAdmin,
          ),
        ),
      ),
      _ModuleCardData(
        title: 'Pagos',
        subtitle: 'Aprobacion de pagos y control del flujo PENDING',
        icon: Icons.payments_outlined,
        color: AppTheme.accentDeepViolet,
        permissions: const {'READ_PAYMENTS', 'UPDATE_PAYMENT'},
        onOpen: () => _openModule(
          context,
          adminOnly: true,
          requiredPermissions: const {'READ_PAYMENTS', 'UPDATE_PAYMENT'},
          page: PaymentsPage(
            service: widget.modulesService,
            canRead: _has('READ_PAYMENTS'),
            canUpdate: _has('UPDATE_PAYMENT'),
            isAdmin: widget.sessionController.isAdmin,
          ),
        ),
        adminOnly: true,
      ),
      _ModuleCardData(
        title: 'Notificaciones',
        subtitle: 'No leidas, creacion y marcacion',
        icon: Icons.notifications_active_outlined,
        color: AppTheme.brandPrimary,
        permissions: const {
          'READ_NOTIFICATIONS',
          'CREATE_NOTIFICATION',
          'UPDATE_NOTIFICATION',
        },
        onOpen: () => _openModule(
          context,
          requiredPermissions: const {
            'READ_NOTIFICATIONS',
            'CREATE_NOTIFICATION',
            'UPDATE_NOTIFICATION',
          },
          page: NotificationsPage(
            service: widget.modulesService,
            canCreate: _has('CREATE_NOTIFICATION'),
            canRead: _has('READ_NOTIFICATIONS'),
            canUpdate: _has('UPDATE_NOTIFICATION'),
          ),
        ),
      ),
      _ModuleCardData(
        title: 'Encuestas',
        subtitle: 'Encuestas, respuestas y calificacion',
        icon: Icons.rule_folder_outlined,
        color: AppTheme.brandLavender,
        permissions: const {
          'READ_SURVEYS',
          'CREATE_SURVEY',
          'CREATE_SURVEY_RESPONSE',
          'READ_SURVEY_RESPONSES',
        },
        onOpen: () => _openModule(
          context,
          requiredPermissions: const {
            'READ_SURVEYS',
            'CREATE_SURVEY',
            'CREATE_SURVEY_RESPONSE',
            'READ_SURVEY_RESPONSES',
          },
          page: SurveysPage(
            service: widget.modulesService,
            canCreate: _has('CREATE_SURVEY'),
            canRead: _has('READ_SURVEYS'),
            canRespond: _has('CREATE_SURVEY_RESPONSE'),
            canReadResponses: _has('READ_SURVEY_RESPONSES'),
          ),
        ),
      ),
      _ModuleCardData(
        title: 'Seguridad',
        subtitle: 'Roles, permisos y asignaciones',
        icon: Icons.admin_panel_settings_outlined,
        color: AppTheme.accentIndigo,
        permissions: const {
          'READ_ROLES',
          'READ_PERMISSIONS',
          'CREATE_ROLE',
          'UPDATE_ROLE',
          'DELETE_ROLE',
          'CREATE_PERMISSION',
          'ASSIGN_PERMISSION_TO_ROLE',
        },
        onOpen: () => _openModule(
          context,
          adminOnly: true,
          requiredPermissions: const {
            'READ_ROLES',
            'READ_PERMISSIONS',
            'CREATE_ROLE',
            'UPDATE_ROLE',
            'DELETE_ROLE',
            'CREATE_PERMISSION',
            'ASSIGN_PERMISSION_TO_ROLE',
          },
          page: SecurityPage(
            service: widget.modulesService,
            canReadRoles: _has('READ_ROLES'),
            canReadPermissions: _has('READ_PERMISSIONS'),
            canCreateRole: _has('CREATE_ROLE'),
            canUpdateRole: _has('UPDATE_ROLE'),
            canDeleteRole: _has('DELETE_ROLE'),
            canCreatePermission: _has('CREATE_PERMISSION'),
            canAssignPermissions: _has('ASSIGN_PERMISSION_TO_ROLE'),
          ),
        ),
        adminOnly: true,
      ),
    ];
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _loadingDashboard = true;
      _dashboardError = null;
    });

    try {
      if (!_has('READ_EVENTS')) {
        if (mounted) {
          setState(() {
            _eventSnapshots = const [];
            _loadingDashboard = false;
          });
        }
        return;
      }

      final result = await widget.modulesService.getEvents(
        page: 1,
        limit: 100,
        all: true,
      );

      final visibleEvents = result.items.where(_canSeeEvent).toList();
      final snapshots = <_CreatorEventSnapshot>[];
      for (final event in visibleEvents) {
        snapshots.add(await _buildEventSnapshot(event));
      }

      snapshots.sort((a, b) {
        final aDate = a.startTime ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bDate = b.startTime ?? DateTime.fromMillisecondsSinceEpoch(0);
        return aDate.compareTo(bDate);
      });

      if (mounted) {
        setState(() {
          _eventSnapshots = snapshots;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _dashboardError = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loadingDashboard = false;
        });
      }
    }
  }

  bool _canSeeEvent(Map<String, dynamic> event) {
    if (widget.sessionController.isAdmin) {
      return true;
    }
    final ownerId = _asInt(event['userId']);
    final sessionUserId = widget.sessionController.session?.userId;
    if (ownerId == null || sessionUserId == null) {
      return false;
    }
    return ownerId == sessionUserId;
  }

  Future<_CreatorEventSnapshot> _buildEventSnapshot(
    Map<String, dynamic> event,
  ) async {
    final eventId = _asInt(event['id']);
    final startTime = _parseDate(event['startTime']);
    final endTime = _parseDate(event['endTime']);
    final status = (event['status'] ?? 'PENDING').toString().toUpperCase();
    final ticketPrice = _asDouble(event['ticketPrice'] ?? event['price']);

    Map<String, dynamic> capacity = const {};
    if (eventId != null) {
      try {
        capacity = await widget.modulesService.getEventCapacity(eventId);
      } catch (_) {}
    }

    final sold = _asInt(capacity['sold'] ?? capacity['soldTickets']) ?? 0;
    final available =
        _asInt(
          capacity['available'] ??
              capacity['availableTickets'] ??
              capacity['free'],
        ) ??
        0;
    final reserved = _asInt(capacity['reserved'] ?? capacity['pending']) ?? 0;
    final used = _asInt(capacity['used'] ?? capacity['usedTickets']) ?? 0;
    final totalCapacity =
        _asInt(capacity['capacity']) ??
        _asInt((event['site'] as Map?)?['capacity']) ??
        (sold + available + reserved);
    final occupancyRate = totalCapacity > 0 ? sold / totalCapacity : 0.0;
    final estimatedRevenue = sold * ticketPrice;

    return _CreatorEventSnapshot(
      event: event,
      eventId: eventId,
      name: (event['name'] ?? 'Evento sin nombre').toString(),
      status: status,
      siteName: _eventSiteName(event),
      imageUrl: _eventImageUrl(event),
      description: (event['description'] ?? '').toString(),
      startTime: startTime,
      endTime: endTime,
      ticketPrice: ticketPrice,
      sold: sold,
      available: available,
      reserved: reserved,
      used: used,
      totalCapacity: totalCapacity,
      occupancyRate: occupancyRate,
      estimatedRevenue: estimatedRevenue,
      maxTicketsPerUser: _asInt(event['maxTicketsPerUser']) ?? 1,
    );
  }

  Future<void> _openEventDetail(
    _CreatorEventSnapshot snapshot, {
    VoidCallback? onEdit,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            _CreatorEventDetailPage(snapshot: snapshot, onEdit: onEdit),
      ),
    );
    await _loadDashboard();
  }

  DateTime? _parseDate(dynamic value) {
    if (value is String) {
      return DateTime.tryParse(value)?.toLocal();
    }
    return null;
  }

  int? _asInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value);
    }
    return null;
  }

  double _asDouble(dynamic value) {
    if (value is double) {
      return value;
    }
    if (value is int) {
      return value.toDouble();
    }
    if (value is num) {
      return value.toDouble();
    }
    if (value is String) {
      return double.tryParse(value.replaceAll(',', '.')) ?? 0;
    }
    return 0;
  }

  String? _eventImageUrl(Map<String, dynamic> event) {
    for (final key in const [
      'imageUrl',
      'image',
      'coverUrl',
      'bannerUrl',
      'posterUrl',
      'thumbnailUrl',
    ]) {
      final value = event[key]?.toString().trim();
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }
    return null;
  }

  String _eventSiteName(Map<String, dynamic> event) {
    final site = event['site'];
    if (site is Map && site['name'] != null) {
      return site['name'].toString();
    }
    return 'Sitio por confirmar';
  }

  String _formatCurrency(num value) {
    final negative = value < 0;
    final absolute = value.abs().round().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < absolute.length; i++) {
      final reverseIndex = absolute.length - i;
      buffer.write(absolute[i]);
      if (reverseIndex > 1 && reverseIndex % 3 == 1) {
        buffer.write('.');
      }
    }
    return '${negative ? '-' : ''}\$${buffer.toString()}';
  }

  String _compactCurrency(num value) {
    final absolute = value.abs();
    if (absolute >= 1000000) {
      return '\$${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (absolute >= 1000) {
      return '\$${(value / 1000).toStringAsFixed(0)}K';
    }
    return _formatCurrency(value);
  }

  String _formatShortDate(DateTime? value) {
    if (value == null) {
      return '--';
    }
    const months = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic',
    ];
    return '${months[value.month - 1]} ${value.day.toString().padLeft(2, '0')}';
  }

  String _daysLeftLabel(DateTime? startTime) {
    if (startTime == null) {
      return 'Fecha pendiente';
    }
    final difference = startTime.difference(DateTime.now()).inDays;
    if (difference < 0) {
      return 'Ya paso';
    }
    if (difference == 0) {
      return 'Hoy';
    }
    return 'Faltan $difference dias';
  }

  Color _statusAccent(String status) {
    return switch (status) {
      'CONFIRMED' => AppTheme.brandPrimary,
      'IN_PROGRESS' => AppTheme.accentViolet,
      'COMPLETED' => AppTheme.success,
      'CANCELLED' || 'ARCHIVED' => AppTheme.warning,
      _ => AppTheme.info,
    };
  }

  List<_CreatorMonthlyMetric> _buildMonthlyMetrics() {
    final now = DateTime.now();
    final buckets = <String, double>{};
    final order = <String>[];
    for (var i = 5; i >= 0; i--) {
      final date = DateTime(now.year, now.month - i, 1);
      final label = _monthLabel(date);
      buckets[label] = 0;
      order.add(label);
    }
    for (final snapshot in _eventSnapshots) {
      final start = snapshot.startTime;
      if (start == null) {
        continue;
      }
      final label = _monthLabel(DateTime(start.year, start.month, 1));
      if (buckets.containsKey(label)) {
        buckets[label] = (buckets[label] ?? 0) + snapshot.estimatedRevenue;
      }
    }
    return order
        .map((label) => _CreatorMonthlyMetric(label, buckets[label] ?? 0))
        .toList();
  }

  String _monthLabel(DateTime date) {
    const months = [
      'Ene',
      'Feb',
      'Mar',
      'Abr',
      'May',
      'Jun',
      'Jul',
      'Ago',
      'Sep',
      'Oct',
      'Nov',
      'Dic',
    ];
    return months[date.month - 1];
  }

  Widget _buildTabSelector() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Row(
        children: _CreatorDashboardTab.values.map((tab) {
          final active = _selectedTab == tab;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _selectedTab = tab),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: active
                      ? const LinearGradient(
                          colors: [
                            AppTheme.brandPrimary,
                            AppTheme.brandGradientEnd,
                          ],
                        )
                      : null,
                ),
                child: Text(
                  tab.label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: active
                        ? AppTheme.brandPrimaryDark
                        : AppTheme.textSecondary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSummaryTab(_ModuleCardData? eventsModule) {
    if (_loadingDashboard) {
      return const _CreatorDashboardLoading();
    }

    if (_dashboardError != null) {
      if (isNotFoundState(_dashboardError)) {
        return ModuleNotFoundState(
          title: 'Panel no disponible',
          description:
              'El resumen del creador respondió 404. Revisa la ruta de métricas o vuelve a intentarlo.',
          onRetry: _loadDashboard,
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ErrorBanner(message: _dashboardError!),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _loadDashboard,
            child: const Text('Reintentar'),
          ),
        ],
      );
    }

    final totalRevenue = _eventSnapshots.fold<double>(
      0,
      (sum, snapshot) => sum + snapshot.estimatedRevenue,
    );
    final soldTickets = _eventSnapshots.fold<int>(
      0,
      (sum, snapshot) => sum + snapshot.sold,
    );
    final activeEvents = _eventSnapshots.where((snapshot) {
      if (snapshot.endTime == null) {
        return snapshot.status != 'ARCHIVED' && snapshot.status != 'CANCELLED';
      }
      return snapshot.endTime!.isAfter(DateTime.now()) &&
          snapshot.status != 'ARCHIVED' &&
          snapshot.status != 'CANCELLED';
    }).length;
    final chartData = _buildMonthlyMetrics();
    final topEvents = [..._eventSnapshots]
      ..sort((a, b) => b.estimatedRevenue.compareTo(a.estimatedRevenue));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _CreatorAnalyticsCard(
              label: 'Recaudado',
              value: _compactCurrency(totalRevenue),
              helper: 'Estimado por boletas vendidas',
              accent: AppTheme.brandPrimary,
            ),
            _CreatorAnalyticsCard(
              label: 'Boletas vend.',
              value: '$soldTickets',
              helper: 'Total confirmado + usado',
              accent: AppTheme.accentViolet,
            ),
            _CreatorAnalyticsCard(
              label: 'Eventos activos',
              value: '$activeEvents',
              helper: 'Pendientes, confirmados o en curso',
              accent: AppTheme.brandGradientEnd,
            ),
          ],
        ),
        const SizedBox(height: 18),
        _CreatorRevenueCard(
          title: 'Ingresos por mes',
          amount: _formatCurrency(totalRevenue),
          data: chartData,
        ),
        const SizedBox(height: 18),
        _CreatorPerformanceCard(
          title: 'Ventas por evento',
          items: topEvents.take(4).toList(),
          onOpenEvent: (snapshot) =>
              _openEventDetail(snapshot, onEdit: eventsModule?.onOpen),
          formatCurrency: _formatCurrency,
        ),
      ],
    );
  }

  Widget _buildEventsTab(_ModuleCardData? eventsModule) {
    if (_loadingDashboard) {
      return const _CreatorDashboardLoading();
    }

    if (_dashboardError != null) {
      if (isNotFoundState(_dashboardError)) {
        return ModuleNotFoundState(
          title: 'Eventos del panel no disponibles',
          description:
              'El tablero de eventos respondió 404 y no pudo cargar los datos de creador.',
          onRetry: _loadDashboard,
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ErrorBanner(message: _dashboardError!),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _loadDashboard,
            child: const Text('Reintentar'),
          ),
        ],
      );
    }

    if (_eventSnapshots.isEmpty) {
      return _CreatorEmptyState(
        title: 'Todavia no tienes eventos cargados',
        subtitle:
            'Crea o confirma eventos desde el CRUD y volveran a aparecer aqui con sus metricas.',
        actionLabel: eventsModule == null ? null : 'Abrir CRUD de eventos',
        onAction: eventsModule?.onOpen,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Detalle operativo',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            if (eventsModule != null)
              FilledButton.icon(
                onPressed: eventsModule.onOpen,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Crear'),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Abre cada evento para ver aforo, ocupacion y valor estimado.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        ..._eventSnapshots.map(
          (snapshot) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _CreatorEventListCard(
              snapshot: snapshot,
              onTap: () =>
                  _openEventDetail(snapshot, onEdit: eventsModule?.onOpen),
              formatShortDate: _formatShortDate,
              formatCurrency: _formatCurrency,
              statusAccent: _statusAccent(snapshot.status),
              daysLeftLabel: _daysLeftLabel(snapshot.startTime),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPanelTab(List<_ModuleCardData> visibleModules) {
    final adminModules = visibleModules
        .where((module) => module.adminOnly)
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Mapa operativo',
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          'Accede a los modulos clave desde un tablero mas claro, con prioridad visual y contexto por permiso.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _PanelChip(
              icon: Icons.widgets_outlined,
              label: '${visibleModules.length} modulos activos',
            ),
            _PanelChip(
              icon: Icons.admin_panel_settings_outlined,
              label: '$adminModules zonas admin',
            ),
            _PanelChip(
              icon: Icons.lock_open_outlined,
              label: '${widget.sessionController.permissions.length} permisos',
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (visibleModules.isEmpty)
          const _CreatorEmptyState(
            title: 'No tienes modulos habilitados',
            subtitle:
                'Asigna permisos al rol o vuelve a iniciar sesion para refrescar el panel.',
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final crossAxisCount = width >= 960
                  ? 3
                  : width >= 620
                  ? 2
                  : 1;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: visibleModules.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: crossAxisCount == 1
                      ? 248
                      : crossAxisCount == 2
                      ? 300
                      : 320,
                ),
                itemBuilder: (context, index) {
                  final module = visibleModules[index];
                  return _ModuleTile(module: module);
                },
              );
            },
          ),
      ],
    );
  }

  Widget _buildDashboardHero(
    BuildContext context,
    ResponsiveLayoutData layout, {
    required ThemeData theme,
    required List<_ModuleCardData> visibleModules,
    required _ModuleCardData? eventsModule,
    required List<({String label, String value, Color accent})> stats,
  }) {
    final adminModules = visibleModules
        .where((module) => module.adminOnly)
        .length;

    return Container(
      padding: EdgeInsets.all(layout.isPhone ? 20 : 24),
      decoration: BoxDecoration(
        gradient: AppTheme.heroPanelGradient,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppTheme.divider),
        boxShadow: [
          BoxShadow(
            color: AppTheme.brandPrimary.withValues(alpha: 0.10),
            blurRadius: 36,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked = constraints.maxWidth < 820;
          final intro = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.10),
                  ),
                ),
                child: Text(
                  'CENTRO DE CONTROL',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppTheme.textPrimary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Operacion, agenda y permisos en un solo tablero.',
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1.02,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Hola, ${widget.sessionController.displayName}. La entrada ahora prioriza modulos, contexto operativo y acceso directo a las acciones que realmente usas.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppTheme.textSecondary,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (eventsModule != null)
                    FilledButton.icon(
                      onPressed: eventsModule.onOpen,
                      icon: const Icon(Icons.rocket_launch_outlined),
                      label: const Text('Ir a eventos'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {
                        _selectedTab = _CreatorDashboardTab.modules;
                      });
                    },
                    icon: const Icon(Icons.dashboard_customize_outlined),
                    label: const Text('Ver modulos'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _PanelChip(
                    icon: Icons.widgets_outlined,
                    label: '${visibleModules.length} modulos activos',
                  ),
                ],
              ),
            ],
          );

          final commandDeck = Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pulso operativo',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Una lectura rapida del acceso disponible en esta sesion.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, innerConstraints) {
                    final compact = innerConstraints.maxWidth < 260;
                    final metricCards = [
                      ...stats,
                      (
                        label: 'Admin',
                        value: '$adminModules',
                        accent: AppTheme.accentSky,
                      ),
                    ];

                    if (compact) {
                      return Column(
                        children: [
                          for (var i = 0; i < metricCards.length; i++) ...[
                            _CreatorMetricCard(
                              label: metricCards[i].label,
                              value: metricCards[i].value,
                              accent: metricCards[i].accent,
                            ),
                            if (i != metricCards.length - 1)
                              const SizedBox(height: 10),
                          ],
                        ],
                      );
                    }

                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final stat in metricCards)
                          SizedBox(
                            width: (innerConstraints.maxWidth - 10) / 2,
                            child: _CreatorMetricCard(
                              label: stat.label,
                              value: stat.value,
                              accent: stat.accent,
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          );

          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [intro, const SizedBox(height: 18), commandDeck],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: intro),
              const SizedBox(width: 18),
              Expanded(flex: 4, child: commandDeck),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final modules = _buildModules(context);
    final visibleModules = modules
        .where(
          (module) =>
              (!module.adminOnly || widget.sessionController.isAdmin) &&
              _canAny(module.permissions),
        )
        .toList();
    _ModuleCardData? eventsModule;
    for (final module in visibleModules) {
      if (module.title == 'Eventos') {
        eventsModule = module;
        break;
      }
    }
    final theme = Theme.of(context);
    final stats = <({String label, String value, Color accent})>[
      (
        label: 'Modulos',
        value: '${visibleModules.length}',
        accent: AppTheme.accentViolet,
      ),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Centro de control'),
        actions: [
          IconButton(
            onPressed: () => widget.onLogout(),
            icon: const Icon(Icons.logout),
            tooltip: 'Cerrar sesion',
          ),
        ],
      ),
      body: Stack(
        children: [
          const _HomeBackdrop(),
          SafeArea(
            child: ResponsivePageBody(
              builder: (context, layout) => ListView(
                padding: EdgeInsets.fromLTRB(
                  layout.pagePadding,
                  10,
                  layout.pagePadding,
                  26,
                ),
                children: [
                  _buildDashboardHero(
                    context,
                    layout,
                    theme: theme,
                    visibleModules: visibleModules,
                    eventsModule: eventsModule,
                    stats: stats,
                  ),
                  const SizedBox(height: 14),
                  _buildTabSelector(),
                  const SizedBox(height: 18),
                  switch (_selectedTab) {
                    _CreatorDashboardTab.summary => _buildSummaryTab(
                      eventsModule,
                    ),
                    _CreatorDashboardTab.events => _buildEventsTab(
                      eventsModule,
                    ),
                    _CreatorDashboardTab.modules => _buildPanelTab(
                      visibleModules,
                    ),
                  },
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CreatorEventSnapshot {
  const _CreatorEventSnapshot({
    required this.event,
    required this.eventId,
    required this.name,
    required this.status,
    required this.siteName,
    required this.imageUrl,
    required this.description,
    required this.startTime,
    required this.endTime,
    required this.ticketPrice,
    required this.sold,
    required this.available,
    required this.reserved,
    required this.used,
    required this.totalCapacity,
    required this.occupancyRate,
    required this.estimatedRevenue,
    required this.maxTicketsPerUser,
  });

  final Map<String, dynamic> event;
  final int? eventId;
  final String name;
  final String status;
  final String siteName;
  final String? imageUrl;
  final String description;
  final DateTime? startTime;
  final DateTime? endTime;
  final double ticketPrice;
  final int sold;
  final int available;
  final int reserved;
  final int used;
  final int totalCapacity;
  final double occupancyRate;
  final double estimatedRevenue;
  final int maxTicketsPerUser;
}

class _CreatorMonthlyMetric {
  const _CreatorMonthlyMetric(this.label, this.value);

  final String label;
  final double value;
}

class _ModuleCardData {
  const _ModuleCardData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.permissions,
    required this.onOpen,
    this.adminOnly = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Set<String> permissions;
  final VoidCallback onOpen;
  final bool adminOnly;
}

class _HomeBackdrop extends StatelessWidget {
  const _HomeBackdrop();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/admin_background.jpg',
          fit: BoxFit.cover,
        ),
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.62),
                Colors.black.withValues(alpha: 0.80),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GlowShape extends StatelessWidget {
  const _GlowShape({required this.size, required this.color});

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

class _PanelChip extends StatelessWidget {
  const _PanelChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceRaised,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppTheme.brandPrimary),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ModuleTile extends StatelessWidget {
  const _ModuleTile({required this.module});

  final _ModuleCardData module;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.maxWidth < 260 || constraints.maxHeight < 290;

        return InkWell(
          onTap: module.onOpen,
          borderRadius: BorderRadius.circular(26),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppTheme.surface,
                  Color.lerp(AppTheme.surface, module.color, 0.12) ??
                      AppTheme.surface,
                ],
              ),
              border: Border.all(color: module.color.withValues(alpha: 0.22)),
              boxShadow: [
                BoxShadow(
                  color: module.color.withValues(alpha: 0.10),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Padding(
              padding: EdgeInsets.all(compact ? 16 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        height: compact ? 48 : 54,
                        width: compact ? 48 : 54,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            compact ? 16 : 18,
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              module.color,
                              Color.lerp(module.color, Colors.white, 0.20) ??
                                  module.color,
                            ],
                          ),
                        ),
                        child: Icon(
                          module.icon,
                          color: AppTheme.brandPrimaryDark,
                          size: compact ? 22 : 24,
                        ),
                      ),
                      const Spacer(),
                      if (module.adminOnly)
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: compact ? 8 : 10,
                            vertical: compact ? 5 : 6,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.brandLavender,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppTheme.brandPrimary.withValues(
                                alpha: 0.26,
                              ),
                            ),
                          ),
                          child: Text(
                            'Admin',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppTheme.brandPrimaryDark,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: compact ? 14 : 18),
                  Text(
                    module.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        (compact
                                ? theme.textTheme.titleMedium
                                : theme.textTheme.titleLarge)
                            ?.copyWith(
                              color: AppTheme.textPrimary,
                              fontWeight: FontWeight.w800,
                            ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    module.subtitle,
                    maxLines: compact ? 2 : 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppTheme.textSecondary,
                      height: 1.45,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SizedBox(height: compact ? 12 : 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _ModuleStatPill(
                        icon: Icons.lock_outline_rounded,
                        label: '${module.permissions.length} permisos',
                        color: module.color,
                      ),
                      if (!compact)
                        _ModuleStatPill(
                          icon: module.adminOnly
                              ? Icons.admin_panel_settings_outlined
                              : Icons.bolt_outlined,
                          label: module.adminOnly ? 'Zona admin' : 'Operacion',
                          color: module.color,
                        ),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Text(
                        'Abrir modulo',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        height: compact ? 36 : 40,
                        width: compact ? 36 : 40,
                        decoration: BoxDecoration(
                          color: module.color.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(
                            compact ? 12 : 14,
                          ),
                        ),
                        child: Icon(
                          Icons.arrow_outward_rounded,
                          color: module.color,
                          size: compact ? 18 : 20,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ModuleStatPill extends StatelessWidget {
  const _ModuleStatPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppTheme.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CreatorMetricCard extends StatelessWidget {
  const _CreatorMetricCard({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: accent,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CreatorDashboardLoading extends StatelessWidget {
  const _CreatorDashboardLoading();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        3,
        (index) => Container(
          height: index == 1 ? 220 : 108,
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: AppTheme.divider),
          ),
        ),
      ),
    );
  }
}

class _CreatorAnalyticsCard extends StatelessWidget {
  const _CreatorAnalyticsCard({
    required this.label,
    required this.value,
    required this.helper,
    required this.accent,
  });

  final String label;
  final String value;
  final String helper;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 180, maxWidth: 220),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppTheme.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: accent,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              helper,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppTheme.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CreatorRevenueCard extends StatelessWidget {
  const _CreatorRevenueCard({
    required this.title,
    required this.amount,
    required this.data,
  });

  final String title;
  final String amount;
  final List<_CreatorMonthlyMetric> data;

  @override
  Widget build(BuildContext context) {
    final maxValue = data.fold<double>(0, (max, item) {
      return item.value > max ? item.value : max;
    });

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${DateTime.now().year}',
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            amount,
            style: Theme.of(
              context,
            ).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Total acumulado estimado con base en boletas vendidas.',
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: data.map((item) {
                final ratio = maxValue <= 0
                    ? 0.14
                    : (item.value / maxValue).clamp(0.14, 1.0).toDouble();
                final active = item.value == maxValue && maxValue > 0;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          height: 110 * ratio,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: active
                                  ? const [
                                      AppTheme.brandPrimary,
                                      AppTheme.brandGradientEnd,
                                    ]
                                  : [
                                      Colors.white.withValues(alpha: 0.08),
                                      Colors.white.withValues(alpha: 0.20),
                                    ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          item.label,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: active
                                    ? AppTheme.brandPrimary
                                    : AppTheme.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _CreatorPerformanceCard extends StatelessWidget {
  const _CreatorPerformanceCard({
    required this.title,
    required this.items,
    required this.onOpenEvent,
    required this.formatCurrency,
  });

  final String title;
  final List<_CreatorEventSnapshot> items;
  final ValueChanged<_CreatorEventSnapshot> onOpenEvent;
  final String Function(num value) formatCurrency;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const _CreatorEmptyState(
        title: 'No hay ventas para resumir',
        subtitle:
            'Cuando crees eventos y empiecen a moverse las boletas, veras aqui el comparativo.',
      );
    }

    final maxRevenue = items.fold<double>(
      0,
      (max, item) => item.estimatedRevenue > max ? item.estimatedRevenue : max,
    );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          ...items.map((snapshot) {
            final ratio = maxRevenue <= 0
                ? 0.16
                : (snapshot.estimatedRevenue / maxRevenue).clamp(0.16, 1.0);
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => onOpenEvent(snapshot),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              snapshot.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            formatCurrency(snapshot.estimatedRevenue),
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: AppTheme.brandPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 8,
                          backgroundColor: Colors.white.withValues(alpha: 0.08),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            snapshot.status == 'CONFIRMED'
                                ? AppTheme.brandPrimary
                                : snapshot.status == 'IN_PROGRESS'
                                ? AppTheme.accentViolet
                                : AppTheme.warning,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _CreatorEventListCard extends StatelessWidget {
  const _CreatorEventListCard({
    required this.snapshot,
    required this.onTap,
    required this.formatShortDate,
    required this.formatCurrency,
    required this.statusAccent,
    required this.daysLeftLabel,
  });

  final _CreatorEventSnapshot snapshot;
  final VoidCallback onTap;
  final String Function(DateTime? value) formatShortDate;
  final String Function(num value) formatCurrency;
  final Color statusAccent;
  final String daysLeftLabel;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: Ink(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppTheme.divider),
        ),
        child: Row(
          children: [
            Container(
              height: 82,
              width: 82,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppTheme.brandPrimary, AppTheme.brandGradientEnd],
                ),
              ),
              child: snapshot.imageUrl != null && snapshot.imageUrl!.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: Image.network(
                        snapshot.imageUrl!,
                        fit: BoxFit.cover,
                      ),
                    )
                  : const Icon(
                      Icons.music_note_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    snapshot.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${formatShortDate(snapshot.startTime)} • ${snapshot.siteName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      _CreatorPill(
                        label: snapshot.status,
                        accent: statusAccent,
                      ),
                      _CreatorPill(
                        label: daysLeftLabel,
                        accent: AppTheme.accentViolet,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatCurrency(snapshot.estimatedRevenue),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: AppTheme.brandPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${(snapshot.occupancyRate * 100).round()}%',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                Text(
                  'aforo',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppTheme.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CreatorPill extends StatelessWidget {
  const _CreatorPill({required this.label, required this.accent});

  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: accent,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _CreatorEmptyState extends StatelessWidget {
  const _CreatorEmptyState({
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppTheme.textSecondary,
              height: 1.5,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class _CreatorEventDetailPage extends StatelessWidget {
  const _CreatorEventDetailPage({required this.snapshot, this.onEdit});

  final _CreatorEventSnapshot snapshot;
  final VoidCallback? onEdit;

  String _formatCurrency(num value) {
    final absolute = value.abs().round().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < absolute.length; i++) {
      final reverseIndex = absolute.length - i;
      buffer.write(absolute[i]);
      if (reverseIndex > 1 && reverseIndex % 3 == 1) {
        buffer.write('.');
      }
    }
    return '${value < 0 ? '-' : ''}\$${buffer.toString()}';
  }

  String _daysLeftLabel() {
    if (snapshot.startTime == null) {
      return 'Fecha pendiente';
    }
    final difference = snapshot.startTime!.difference(DateTime.now()).inDays;
    if (difference < 0) {
      return 'Evento finalizado';
    }
    if (difference == 0) {
      return 'Sucede hoy';
    }
    return 'Faltan $difference dias';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Detalle Evento'),
        actions: [
          if (onEdit != null)
            FilledButton.tonalIcon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Editar'),
            ),
          const SizedBox(width: 12),
        ],
      ),
      body: Stack(
        children: [
          const _HomeBackdrop(),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 26),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: AppTheme.divider),
                  ),
                  child: Row(
                    children: [
                      Container(
                        height: 64,
                        width: 64,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppTheme.brandPrimary,
                              AppTheme.brandGradientEnd,
                            ],
                          ),
                        ),
                        child:
                            snapshot.imageUrl != null &&
                                snapshot.imageUrl!.isNotEmpty
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Image.network(
                                  snapshot.imageUrl!,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : const Icon(
                                Icons.music_note_rounded,
                                color: Colors.white,
                              ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              snapshot.name,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${snapshot.siteName} • ${_daysLeftLabel()}',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: AppTheme.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: AppTheme.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Aforo vendido',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          Text(
                            '${(snapshot.occupancyRate * 100).round()}%',
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  color: AppTheme.brandPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: snapshot.occupancyRate < 0
                              ? 0
                              : snapshot.occupancyRate > 1
                              ? 1
                              : snapshot.occupancyRate,
                          minHeight: 10,
                          backgroundColor: Colors.white.withValues(alpha: 0.08),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppTheme.brandPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _CreatorDetailMetric(
                              label: 'Vendidas',
                              value: '${snapshot.sold}',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _CreatorDetailMetric(
                              label: 'Disponibles',
                              value: '${snapshot.available}',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _CreatorDetailMetric(
                              label: 'Aforo total',
                              value: '${snapshot.totalCapacity}',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: AppTheme.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ingresos del evento',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _formatCurrency(snapshot.estimatedRevenue),
                        style: Theme.of(context).textTheme.displaySmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Precio base ${_formatCurrency(snapshot.ticketPrice)} | Max ${snapshot.maxTicketsPerUser} por usuario',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.textSecondary,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _CreatorRevenueLegend(
                              label: 'Vendidas',
                              value: _formatCurrency(
                                snapshot.sold * snapshot.ticketPrice,
                              ),
                              accent: AppTheme.brandPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _CreatorRevenueLegend(
                              label: 'Reservadas',
                              value: '${snapshot.reserved}',
                              accent: AppTheme.accentViolet,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _CreatorRevenueLegend(
                              label: 'Usadas',
                              value: '${snapshot.used}',
                              accent: AppTheme.brandGradientEnd,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (snapshot.description.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: AppTheme.divider),
                    ),
                    child: Text(
                      snapshot.description,
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(height: 1.6),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CreatorDetailMetric extends StatelessWidget {
  const _CreatorDetailMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CreatorRevenueLegend extends StatelessWidget {
  const _CreatorRevenueLegend({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: accent,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: AppTheme.textSecondary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
