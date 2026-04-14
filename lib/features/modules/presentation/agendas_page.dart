import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';
import 'package:electiva_movil/features/modules/presentation/module_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

class AgendasPage extends StatefulWidget {
  const AgendasPage({
    super.key,
    required this.service,
    required this.canCreate,
    required this.canUpdate,
    required this.canDelete,
  });

  final ModulesService service;
  final bool canCreate;
  final bool canUpdate;
  final bool canDelete;

  @override
  State<AgendasPage> createState() => _AgendasPageState();
}

class _AgendasPageState extends State<AgendasPage> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _events = const [];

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
      final result = await widget.service.getEvents(all: true);
      setState(() => _events = result.items);
    } catch (error) {
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openCreateAgenda() async {
    final formKey = GlobalKey<FormState>();
    final activityController = TextEditingController();
    int? selectedEventId =
        _events.isNotEmpty ? (_events.first['id'] as int?) : null;
    DateTime? startTime;
    DateTime? endTime;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppTheme.brandPrimary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.event_note_rounded,
                              color: AppTheme.brandPrimary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Nueva actividad',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      DropdownButtonFormField<int>(
                        initialValue: selectedEventId,
                        decoration: const InputDecoration(labelText: 'Evento'),
                        items: _events
                            .map((e) => DropdownMenuItem<int>(
                                  value: e['id'] as int?,
                                  child: Text(e['name']?.toString() ?? '--'),
                                ))
                            .where((i) => i.value != null)
                            .cast<DropdownMenuItem<int>>()
                            .toList(),
                        validator: (v) =>
                            v == null ? 'Selecciona un evento' : null,
                        onChanged: (v) =>
                            setModalState(() => selectedEventId = v),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: activityController,
                        decoration:
                            const InputDecoration(labelText: 'Actividad'),
                        validator: (v) =>
                            (v ?? '').trim().isEmpty ? 'Obligatorio' : null,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final p =
                              await pickDateTime(context, initialValue: startTime);
                          if (p != null) setModalState(() => startTime = p);
                        },
                        icon: const Icon(Icons.schedule_rounded, size: 18),
                        label: Text(startTime == null
                            ? 'Seleccionar inicio'
                            : 'Inicio: ${formatHumanDate(startTime)}'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final p =
                              await pickDateTime(context, initialValue: endTime);
                          if (p != null) setModalState(() => endTime = p);
                        },
                        icon: const Icon(Icons.flag_rounded, size: 18),
                        label: Text(endTime == null
                            ? 'Seleccionar fin'
                            : 'Fin: ${formatHumanDate(endTime)}'),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;
                          if (startTime == null || endTime == null) {
                            showInfoSnackBar(context, 'Selecciona inicio y fin.');
                            return;
                          }
                          if (!endTime!.isAfter(startTime!)) {
                            showInfoSnackBar(
                                context, 'Fin debe ser mayor a inicio.');
                            return;
                          }
                          try {
                            final res = await widget.service.createAgenda({
                              'activity': activityController.text.trim(),
                              'eventId': selectedEventId!,
                              'startTime': formatIsoUtc(startTime!),
                              'endTime': formatIsoUtc(endTime!),
                            });
                            if (context.mounted) {
                              showInfoSnackBar(context,
                                  'Agenda creada. ID: ${res['id'] ?? '--'}');
                              Navigator.of(context).pop(true);
                            }
                          } on ApiException catch (e) {
                            if (context.mounted) showInfoSnackBar(context, e.message);
                          } catch (e) {
                            if (context.mounted) showInfoSnackBar(context, e.toString());
                          }
                        },
                        child: const Text('Crear actividad'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true) await _load();
  }

  Future<void> _openUpdateAgenda() async {
    final formKey = GlobalKey<FormState>();
    final agendaIdCtrl = TextEditingController();
    final eventIdCtrl = TextEditingController();
    final activityCtrl = TextEditingController();
    String status = 'PENDING';
    DateTime? startTime;
    DateTime? endTime;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppTheme.accentTeal.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(Icons.edit_calendar_rounded,
                                color: AppTheme.accentTeal, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Text('Editar agenda',
                              style: Theme.of(context).textTheme.titleLarge),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Usa el ID devuelto al crear la actividad.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: agendaIdCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Agenda ID'),
                        validator: (v) =>
                            int.tryParse((v ?? '').trim()) == null ? 'ID inválido' : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: eventIdCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Event ID'),
                        validator: (v) =>
                            int.tryParse((v ?? '').trim()) == null ? 'ID inválido' : null,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: activityCtrl,
                        decoration: const InputDecoration(labelText: 'Actividad'),
                        validator: (v) =>
                            (v ?? '').trim().isEmpty ? 'Obligatorio' : null,
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: status,
                        decoration: const InputDecoration(labelText: 'Estado'),
                        items: const [
                          DropdownMenuItem(value: 'PENDING', child: Text('PENDING')),
                          DropdownMenuItem(value: 'IN_PROGRESS', child: Text('IN_PROGRESS')),
                          DropdownMenuItem(value: 'CONFIRMED', child: Text('CONFIRMED')),
                          DropdownMenuItem(value: 'CANCELLED', child: Text('CANCELLED')),
                          DropdownMenuItem(value: 'COMPLETED', child: Text('COMPLETED')),
                          DropdownMenuItem(value: 'ARCHIVED', child: Text('ARCHIVED')),
                        ],
                        onChanged: (v) => setModalState(() => status = v ?? 'PENDING'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final p = await pickDateTime(context, initialValue: startTime);
                          if (p != null) setModalState(() => startTime = p);
                        },
                        icon: const Icon(Icons.schedule_rounded, size: 18),
                        label: Text(startTime == null
                            ? 'Seleccionar inicio'
                            : 'Inicio: ${formatHumanDate(startTime)}'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final p = await pickDateTime(context, initialValue: endTime);
                          if (p != null) setModalState(() => endTime = p);
                        },
                        icon: const Icon(Icons.flag_rounded, size: 18),
                        label: Text(endTime == null
                            ? 'Seleccionar fin'
                            : 'Fin: ${formatHumanDate(endTime)}'),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;
                          if (startTime == null || endTime == null) {
                            showInfoSnackBar(context, 'Selecciona inicio y fin.');
                            return;
                          }
                          if (!endTime!.isAfter(startTime!)) {
                            showInfoSnackBar(context, 'Fin debe ser mayor a inicio.');
                            return;
                          }
                          try {
                            await widget.service.updateAgenda(
                              int.parse(agendaIdCtrl.text.trim()),
                              {
                                'activity': activityCtrl.text.trim(),
                                'eventId': int.parse(eventIdCtrl.text.trim()),
                                'startTime': formatIsoUtc(startTime!),
                                'endTime': formatIsoUtc(endTime!),
                                'status': status,
                              },
                            );
                            if (context.mounted) {
                              showInfoSnackBar(context, 'Agenda actualizada');
                              Navigator.of(context).pop();
                            }
                          } on ApiException catch (e) {
                            if (context.mounted) showInfoSnackBar(context, e.message);
                          } catch (e) {
                            if (context.mounted) showInfoSnackBar(context, e.toString());
                          }
                        },
                        child: const Text('Actualizar'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    await _load();
  }

  Future<void> _deleteAgendaById() async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar agenda por ID'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Agenda ID'),
            validator: (v) =>
                int.tryParse((v ?? '').trim()) == null ? 'ID inválido' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.of(context).pop(true);
            },
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.service.deleteAgenda(int.parse(controller.text.trim()));
      if (mounted) showInfoSnackBar(context, 'Agenda eliminada');
      await _load();
    } catch (e) {
      if (mounted) showInfoSnackBar(context, e.toString());
    }
  }

  DateTime? _parseDate(dynamic value) =>
      value is String ? DateTime.tryParse(value) : null;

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
          onRefresh: _load,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              _buildSliverAppBar(),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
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
      expandedHeight: 160,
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
                  colors: [AppTheme.accentSky, AppTheme.brandPrimary],
                ),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Agenda',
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
                      : '${_events.length} ${_events.length == 1 ? 'evento' : 'eventos'}',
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
        background: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    const Color(0xFF0A1A2E),
                    AppTheme.accentSky.withValues(alpha: 0.35),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.6, 1.0],
                ),
              ),
            ),
            // Action chips
            if (widget.canCreate || widget.canUpdate || widget.canDelete)
              Positioned(
                left: 20,
                right: 20,
                bottom: 52,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      if (widget.canCreate)
                        _HeaderChipButton(
                          icon: Icons.add_rounded,
                          label: 'Crear',
                          color: AppTheme.brandPrimary,
                          onTap: _openCreateAgenda,
                        ),
                      if (widget.canCreate) const SizedBox(width: 8),
                      if (widget.canUpdate)
                        _HeaderChipButton(
                          icon: Icons.edit_rounded,
                          label: 'Editar',
                          color: AppTheme.accentTeal,
                          outlined: true,
                          onTap: _openUpdateAgenda,
                        ),
                      if (widget.canUpdate) const SizedBox(width: 8),
                      if (widget.canDelete)
                        _HeaderChipButton(
                          icon: Icons.delete_outline_rounded,
                          label: 'Eliminar',
                          color: AppTheme.error,
                          outlined: true,
                          onTap: _deleteAgendaById,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return SliverList(
        delegate: SliverChildBuilderDelegate(
          (_, i) => Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _SkeletonCard(height: 120, index: i),
          ),
          childCount: 4,
        ),
      );
    }

    return SliverList(
      delegate: SliverChildListDelegate([
        if (_error != null && isNotFoundState(_error))
          ModuleNotFoundState(
            title: 'Agenda no disponible',
            description: 'No se encontró agenda para este filtro.',
            onRetry: _load,
          ).animate().fadeIn(duration: 400.ms),
        if (_error != null && !isNotFoundState(_error)) ...[
          ErrorBanner(message: _error!).animate().fadeIn(duration: 400.ms),
          const SizedBox(height: 10),
        ],
        if (_error == null && _events.isEmpty)
          _EmptyState(
            icon: Icons.event_note_rounded,
            title: 'Sin agenda',
            subtitle: 'No hay eventos con actividades programadas.',
            accentColor: AppTheme.accentSky,
          ).animate().fadeIn(delay: 100.ms),
        for (int i = 0; i < _events.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _AgendaEventCard(
              event: _events[i],
              parseDate: _parseDate,
            )
                .animate()
                .fadeIn(
                  duration: 450.ms,
                  delay: Duration(milliseconds: 40 + i * 60),
                )
                .slideY(
                  begin: 0.15,
                  curve: Curves.easeOutCubic,
                  duration: 400.ms,
                  delay: Duration(milliseconds: 40 + i * 60),
                ),
          ),
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Agenda Event Card — timeline style
// ─────────────────────────────────────────────────────────────────────────────

class _AgendaEventCard extends StatefulWidget {
  const _AgendaEventCard({
    required this.event,
    required this.parseDate,
  });

  final Map<String, dynamic> event;
  final DateTime? Function(dynamic) parseDate;

  @override
  State<_AgendaEventCard> createState() => _AgendaEventCardState();
}

class _AgendaEventCardState extends State<_AgendaEventCard> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final agendas = widget.event['agendas'] is List
        ? (widget.event['agendas'] as List)
            .whereType<Map>()
            .toList()
        : <Map>[];
    final eventName = widget.event['name']?.toString() ?? '--';
    final eventStatus = widget.event['status']?.toString();

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.divider),
        boxShadow: [
          BoxShadow(
            color: AppTheme.brandPrimary.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Event header
            GestureDetector(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                color: AppTheme.surfaceRaised,
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppTheme.accentSky.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.event_rounded,
                        color: AppTheme.accentSky,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            eventName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${agendas.length} ${agendas.length == 1 ? 'actividad' : 'actividades'}',
                            style: textTheme.bodySmall?.copyWith(
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (eventStatus != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: StatusBadge(value: eventStatus),
                      ),
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 220),
                      child: const Icon(
                        Icons.expand_more_rounded,
                        color: AppTheme.textSecondary,
                        size: 22,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Agenda list
            AnimatedSize(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeInOutCubic,
              child: _expanded
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      child: agendas.isEmpty
                          ? Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceRaised,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppTheme.divider),
                              ),
                              child: Text(
                                'Sin actividades en agenda.',
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            )
                          : Column(
                              children: [
                                for (int i = 0; i < agendas.length; i++)
                                  _AgendaActivityItem(
                                    agenda: agendas[i],
                                    parseDate: widget.parseDate,
                                    isLast: i == agendas.length - 1,
                                  ),
                              ],
                            ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

class _AgendaActivityItem extends StatelessWidget {
  const _AgendaActivityItem({
    required this.agenda,
    required this.parseDate,
    required this.isLast,
  });

  final Map agenda;
  final DateTime? Function(dynamic) parseDate;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final statusStr = agenda['status']?.toString() ?? 'PENDING';
    final activity = agenda['activity']?.toString() ?? '--';
    final start = parseDate(agenda['startTime']);
    final end = parseDate(agenda['endTime']);

    final statusColor = switch (statusStr.toUpperCase()) {
      'COMPLETED' || 'CONFIRMED' => AppTheme.success,
      'IN_PROGRESS' => AppTheme.accentTeal,
      'CANCELLED' || 'ARCHIVED' => AppTheme.error,
      _ => AppTheme.warning,
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Timeline column
        Column(
          children: [
            Container(
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(top: 4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: statusColor,
                boxShadow: [
                  BoxShadow(
                    color: statusColor.withValues(alpha: 0.35),
                    blurRadius: 6,
                  ),
                ],
              ),
            ),
            if (!isLast)
              Container(
                width: 1.5,
                height: 44,
                color: AppTheme.divider,
              ),
          ],
        ),
        const SizedBox(width: 14),
        // Content
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.surfaceRaised,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: statusColor.withValues(alpha: 0.18)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          activity,
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge(value: statusStr),
                    ],
                  ),
                  if (start != null) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 13,
                          color: AppTheme.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${formatHumanDate(start)}${end != null ? '  →  ${formatHumanDate(end)}' : ''}',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared helpers (also used in payments_page)
// ─────────────────────────────────────────────────────────────────────────────

class _HeaderChipButton extends StatelessWidget {
  const _HeaderChipButton({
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
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: outlined
              ? null
              : LinearGradient(
                  colors: [color, color.withValues(alpha: 0.7)],
                ),
          color: outlined ? color.withValues(alpha: 0.08) : null,
          border: Border.all(
            color: outlined
                ? color.withValues(alpha: 0.40)
                : Colors.transparent,
          ),
          boxShadow: outlined
              ? null
              : [
                  BoxShadow(
                    color: color.withValues(alpha: 0.28),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: Colors.white),
            const SizedBox(width: 7),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({required this.height, required this.index});
  final double height;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.divider),
      ),
    )
        .animate(
          delay: Duration(milliseconds: index * 80),
          onPlay: (c) => c.repeat(reverse: true),
        )
        .fadeIn(duration: 300.ms)
        .then()
        .shimmer(
          duration: 1200.ms,
          color: AppTheme.brandPrimary.withValues(alpha: 0.08),
        );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accentColor,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60),
      child: Column(
        children: [
          Container(
            width: 86,
            height: 86,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accentColor.withValues(alpha: 0.15),
                  accentColor.withValues(alpha: 0.05),
                ],
              ),
              border: Border.all(color: accentColor.withValues(alpha: 0.25)),
            ),
            child: Icon(icon, size: 36, color: accentColor),
          )
              .animate()
              .scale(
                begin: const Offset(0.5, 0.5),
                duration: 600.ms,
                curve: Curves.elasticOut,
              ),
          const SizedBox(height: 20),
          Text(title,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700))
              .animate()
              .fadeIn(delay: 200.ms),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ).animate().fadeIn(delay: 320.ms),
        ],
      ),
    );
  }
}
