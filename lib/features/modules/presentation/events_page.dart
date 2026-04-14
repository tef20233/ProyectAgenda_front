import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:electiva_movil/core/ui/responsive_layout.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';
import 'package:electiva_movil/features/modules/presentation/module_widgets.dart';
import 'package:flutter/material.dart';

class EventsModulePage extends StatefulWidget {
  const EventsModulePage({
    super.key,
    required this.service,
    required this.canCreate,
    required this.canUpdate,
    required this.canDelete,
    required this.currentUserId,
    required this.isAdmin,
  });

  final ModulesService service;
  final bool canCreate;
  final bool canUpdate;
  final bool canDelete;
  final int? currentUserId;
  final bool isAdmin;

  @override
  State<EventsModulePage> createState() => _EventsModulePageState();
}

class _EventsModulePageState extends State<EventsModulePage> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = const [];
  List<Map<String, dynamic>> _sites = const [];
  int _page = 1;
  final int _limit = 10;
  bool _all = true;
  int _totalPages = 1;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final results = await Future.wait<PagedResult>([
        widget.service.getEvents(page: _page, limit: _limit, all: _all),
        widget.service.getSites(all: true),
      ]);

      final eventsResult = results[0];
      final sitesResult = results[1];

      setState(() {
        _items = eventsResult.items;
        _sites = sitesResult.items;
        _totalPages = eventsResult.totalPages > 0 ? eventsResult.totalPages : 1;
      });
    } catch (error) {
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

  Future<void> _openEventForm({Map<String, dynamic>? initial}) async {
    if (_sites.isEmpty) {
      showInfoSnackBar(
        context,
        'Necesitas al menos un sitio para crear un evento.',
      );
      return;
    }

    final isEditing = initial != null;
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(
      text: initial?['name']?.toString() ?? '',
    );
    final descriptionController = TextEditingController(
      text: initial?['description']?.toString() ?? '',
    );
    final imageUrlController = TextEditingController(
      text: initial?['imageUrl']?.toString() ?? '',
    );
    final priceController = TextEditingController(
      text: initial?['ticketPrice']?.toString() ?? '',
    );
    final maxTicketsController = TextEditingController(
      text: (initial?['maxTicketsPerUser'] ?? 1).toString(),
    );

    String selectedType = (initial?['type']?.toString() ?? 'PUBLIC')
        .toUpperCase();
    String selectedStatus = (initial?['status']?.toString() ?? 'PENDING')
        .toUpperCase();
    int selectedSiteId = (initial?['siteId'] is int)
        ? initial!['siteId'] as int
        : ((_sites.first['id'] as int?) ?? 0);
    DateTime? startDate = _parseDate(initial?['startTime']);
    DateTime? endDate = _parseDate(initial?['endTime']);

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final previewImageUrl = imageUrlController.text.trim();
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        isEditing ? 'Editar evento' : 'Crear evento',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outlineVariant,
                          ),
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerHighest,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              height: 44,
                              width: 44,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                color: Theme.of(context).colorScheme.surface,
                              ),
                              child: Icon(
                                Icons.image_outlined,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Imagen del evento',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Por ahora el backend acepta URL de imagen. Si luego quieres subir archivo desde galeria, aun faltaria un endpoint multipart.',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          height: 160,
                          color: Theme.of(context).colorScheme.surfaceContainer,
                          child: previewImageUrl.isNotEmpty
                              ? Image.network(
                                  previewImageUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => _EventImagePlaceholder(
                                    message:
                                        'No se pudo cargar la imagen desde esa URL.',
                                  ),
                                )
                              : const _EventImagePlaceholder(
                                  message:
                                      'Agrega la URL de la portada para previsualizarla.',
                                ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: imageUrlController,
                        keyboardType: TextInputType.url,
                        decoration: const InputDecoration(
                          labelText: 'URL de imagen',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) => setModalState(() {}),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Nombre',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => (value ?? '').trim().isEmpty
                            ? 'El nombre es obligatorio'
                            : null,
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: selectedType,
                        decoration: const InputDecoration(
                          labelText: 'Tipo',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'PUBLIC',
                            child: Text('PUBLIC'),
                          ),
                          DropdownMenuItem(
                            value: 'PRIVATE',
                            child: Text('PRIVATE'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value == null) {
                            return;
                          }
                          setModalState(() {
                            selectedType = value;
                          });
                        },
                      ),
                      const SizedBox(height: 10),
                      if (isEditing)
                        DropdownButtonFormField<String>(
                          initialValue: selectedStatus,
                          decoration: const InputDecoration(
                            labelText: 'Estado',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'PENDING',
                              child: Text('PENDING'),
                            ),
                            DropdownMenuItem(
                              value: 'IN_PROGRESS',
                              child: Text('IN_PROGRESS'),
                            ),
                            DropdownMenuItem(
                              value: 'CONFIRMED',
                              child: Text('CONFIRMED'),
                            ),
                            DropdownMenuItem(
                              value: 'CANCELLED',
                              child: Text('CANCELLED'),
                            ),
                            DropdownMenuItem(
                              value: 'COMPLETED',
                              child: Text('COMPLETED'),
                            ),
                            DropdownMenuItem(
                              value: 'ARCHIVED',
                              child: Text('ARCHIVED'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value == null) {
                              return;
                            }
                            setModalState(() {
                              selectedStatus = value;
                            });
                          },
                        ),
                      if (isEditing) const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        initialValue: selectedSiteId,
                        decoration: const InputDecoration(
                          labelText: 'Sitio',
                          border: OutlineInputBorder(),
                        ),
                        items: _sites
                            .map(
                              (site) => DropdownMenuItem<int>(
                                value: site['id'] as int?,
                                child: Text(site['name']?.toString() ?? '--'),
                              ),
                            )
                            .where((item) => item.value != null)
                            .cast<DropdownMenuItem<int>>()
                            .toList(),
                        onChanged: (value) {
                          if (value == null) {
                            return;
                          }
                          setModalState(() {
                            selectedSiteId = value;
                          });
                        },
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: descriptionController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Descripción',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => (value ?? '').trim().isEmpty
                            ? 'La descripción es obligatoria'
                            : null,
                      ),
                      const SizedBox(height: 10),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final stackFields = constraints.maxWidth < 520;
                          final priceField = TextFormField(
                            controller: priceController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Precio base',
                              border: OutlineInputBorder(),
                            ),
                            validator: (value) {
                              final raw = (value ?? '').trim();
                              if (raw.isEmpty) {
                                return null;
                              }
                              final parsed = double.tryParse(
                                raw.replaceAll(',', '.'),
                              );
                              if (parsed == null || parsed < 0) {
                                return 'Precio invalido';
                              }
                              return null;
                            },
                          );
                          final maxTicketsField = TextFormField(
                            controller: maxTicketsController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Max tickets por usuario',
                              border: OutlineInputBorder(),
                            ),
                            validator: (value) {
                              final parsed = int.tryParse((value ?? '').trim());
                              if (parsed == null || parsed < 1) {
                                return 'Minimo 1';
                              }
                              return null;
                            },
                          );

                          if (stackFields) {
                            return Column(
                              children: [
                                priceField,
                                const SizedBox(height: 10),
                                maxTicketsField,
                              ],
                            );
                          }

                          return Row(
                            children: [
                              Expanded(child: priceField),
                              const SizedBox(width: 10),
                              Expanded(child: maxTicketsField),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await pickDateTime(
                            context,
                            initialValue: startDate,
                          );
                          if (picked != null) {
                            setModalState(() {
                              startDate = picked;
                            });
                          }
                        },
                        icon: const Icon(Icons.schedule),
                        label: Text(
                          startDate == null
                              ? 'Seleccionar fecha/hora inicio'
                              : 'Inicio: ${formatHumanDate(startDate)}',
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await pickDateTime(
                            context,
                            initialValue: endDate,
                          );
                          if (picked != null) {
                            setModalState(() {
                              endDate = picked;
                            });
                          }
                        },
                        icon: const Icon(Icons.schedule_outlined),
                        label: Text(
                          endDate == null
                              ? 'Seleccionar fecha/hora fin'
                              : 'Fin: ${formatHumanDate(endDate)}',
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) {
                            return;
                          }
                          if (startDate == null || endDate == null) {
                            showInfoSnackBar(
                              context,
                              'Debes seleccionar fecha y hora de inicio y fin.',
                            );
                            return;
                          }
                          if (!endDate!.isAfter(startDate!)) {
                            showInfoSnackBar(
                              context,
                              'La fecha de fin debe ser mayor a la de inicio.',
                            );
                            return;
                          }

                          final body = <String, dynamic>{
                            'name': nameController.text.trim(),
                            'type': selectedType,
                            'description': descriptionController.text.trim(),
                            'imageUrl': imageUrlController.text.trim().isEmpty
                                ? null
                                : imageUrlController.text.trim(),
                            if (priceController.text.trim().isNotEmpty)
                              'ticketPrice': double.parse(
                                priceController.text.trim().replaceAll(
                                  ',',
                                  '.',
                                ),
                              ),
                            'maxTicketsPerUser': int.parse(
                              maxTicketsController.text.trim(),
                            ),
                            'startTime': formatIsoUtc(startDate!),
                            'endTime': formatIsoUtc(endDate!),
                            'siteId': selectedSiteId,
                            if (isEditing) 'status': selectedStatus,
                          };

                          try {
                            if (isEditing) {
                              final id = initial['id'] as int;
                              await widget.service.updateEvent(id, body);
                              if (context.mounted) {
                                showInfoSnackBar(context, 'Evento actualizado');
                              }
                            } else {
                              await widget.service.createEvent(body);
                              if (context.mounted) {
                                showInfoSnackBar(context, 'Evento creado');
                              }
                            }
                            if (context.mounted) {
                              Navigator.of(context).pop(true);
                            }
                          } on ApiException catch (error) {
                            if (context.mounted) {
                              showInfoSnackBar(context, error.message);
                            }
                          } catch (error) {
                            if (context.mounted) {
                              showInfoSnackBar(context, error.toString());
                            }
                          }
                        },
                        child: Text(
                          isEditing ? 'Guardar cambios' : 'Crear evento',
                        ),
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

    if (saved == true) {
      await _loadData();
    }
  }

  Future<void> _deleteEvent(Map<String, dynamic> item) async {
    final id = item['id'] as int?;
    if (id == null) {
      return;
    }

    final confirmed = await showConfirmDialog(
      context,
      title: 'Eliminar evento',
      message: 'Esta acción eliminará el evento.',
      confirmLabel: 'Eliminar',
    );
    if (!confirmed) {
      return;
    }

    try {
      await widget.service.deleteEvent(id);
      if (mounted) {
        showInfoSnackBar(context, 'Evento eliminado');
      }
      await _loadData();
    } catch (error) {
      if (mounted) {
        showInfoSnackBar(context, error.toString());
      }
    }
  }

  DateTime? _parseDate(dynamic value) {
    if (value is String) {
      return DateTime.tryParse(value);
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

  bool _isOwner(Map<String, dynamic> item) {
    if (widget.isAdmin) {
      return true;
    }
    final ownerId = _asInt(item['userId']);
    final me = widget.currentUserId;
    if (ownerId == null || me == null) {
      return false;
    }
    return ownerId == me;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Events'),
        actions: [
          IconButton(
            onPressed: _loadData,
            icon: const Icon(Icons.refresh),
            tooltip: 'Recargar',
          ),
        ],
      ),
      floatingActionButton: widget.canCreate
          ? FloatingActionButton.extended(
              heroTag: 'events-create-fab',
              onPressed: _openEventForm,
              icon: const Icon(Icons.add),
              label: const Text('Crear evento'),
            )
          : null,
      body: ResponsivePageBody(
        builder: (context, layout) => RefreshIndicator(
          onRefresh: _loadData,
          child: ListView(
            padding: EdgeInsets.all(layout.pagePadding),
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 440) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Paginación',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            IconButton(
                              onPressed: _all || _page <= 1
                                  ? null
                                  : () {
                                      setState(() {
                                        _page -= 1;
                                      });
                                      _loadData();
                                    },
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Text('$_page / $_totalPages'),
                            IconButton(
                              onPressed: _all || _page >= _totalPages
                                  ? null
                                  : () {
                                      setState(() {
                                        _page += 1;
                                      });
                                      _loadData();
                                    },
                              icon: const Icon(Icons.chevron_right),
                            ),
                            const Spacer(),
                            const Text('All'),
                            Switch(
                              value: _all,
                              onChanged: (value) {
                                setState(() {
                                  _all = value;
                                  _page = 1;
                                });
                                _loadData();
                              },
                            ),
                          ],
                        ),
                      ],
                    );
                  }

                  return Row(
                    children: [
                      const Text('Paginación'),
                      const SizedBox(width: 10),
                      IconButton(
                        onPressed: _all || _page <= 1
                            ? null
                            : () {
                                setState(() {
                                  _page -= 1;
                                });
                                _loadData();
                              },
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text('$_page / $_totalPages'),
                      IconButton(
                        onPressed: _all || _page >= _totalPages
                            ? null
                            : () {
                                setState(() {
                                  _page += 1;
                                });
                                _loadData();
                              },
                        icon: const Icon(Icons.chevron_right),
                      ),
                      const Spacer(),
                      const Text('All'),
                      Switch(
                        value: _all,
                        onChanged: (value) {
                          setState(() {
                            _all = value;
                            _page = 1;
                          });
                          _loadData();
                        },
                      ),
                    ],
                  );
                },
              ),
              if (_loading) const Center(child: CircularProgressIndicator()),
              if (_error != null && isNotFoundState(_error)) ...[
                ModuleNotFoundState(
                  title: 'Eventos no disponibles',
                  description:
                      'La consulta de eventos respondió 404. Revisa si el endpoint o el recurso cambió.',
                  onRetry: _loadData,
                ),
              ] else ...[
                if (_error != null) ...[
                  ErrorBanner(message: _error!),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: _loadData,
                    child: const Text('Reintentar'),
                  ),
                ],
                if (!_loading && _error == null && _items.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No hay eventos para mostrar.'),
                    ),
                  ),
                for (final item in _items) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if ((item['imageUrl']?.toString() ?? '')
                              .trim()
                              .isNotEmpty) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: SizedBox(
                                height: layout.regularCardImageHeight,
                                width: double.infinity,
                                child: Image.network(
                                  item['imageUrl'].toString(),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) =>
                                      const _EventImagePlaceholder(
                                        message:
                                            'No se pudo cargar la portada del evento.',
                                      ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item['name']?.toString() ?? 'Sin nombre',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ),
                              StatusBadge(
                                value: item['status']?.toString() ?? 'UNKNOWN',
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text('Tipo: ${item['type'] ?? '--'}'),
                          Text(
                            'Sitio: ${(item['site'] as Map?)?['name'] ?? '--'}',
                          ),
                          if ((item['ticketPrice']?.toString() ?? '')
                              .isNotEmpty)
                            Text('Precio base: ${item['ticketPrice']}'),
                          if ((item['maxTicketsPerUser']?.toString() ?? '')
                              .isNotEmpty)
                            Text(
                              'Max por usuario: ${item['maxTicketsPerUser']}',
                            ),
                          Text(
                            'Inicio: ${formatHumanDate(_parseDate(item['startTime']))}',
                          ),
                          Text(
                            'Fin: ${formatHumanDate(_parseDate(item['endTime']))}',
                          ),
                          if ((item['description']?.toString() ?? '')
                              .isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(item['description'].toString()),
                          ],
                          const SizedBox(height: 8),
                          _AgendaTimeline(agendas: item['agendas']),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            children: [
                              if (widget.canUpdate && _isOwner(item))
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _openEventForm(initial: item),
                                  icon: const Icon(Icons.edit),
                                  label: const Text('Editar'),
                                ),
                              if (widget.canDelete && _isOwner(item))
                                OutlinedButton.icon(
                                  onPressed: () => _deleteEvent(item),
                                  icon: const Icon(Icons.delete_outline),
                                  label: const Text('Eliminar'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EventImagePlaceholder extends StatelessWidget {
  const _EventImagePlaceholder({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.image_outlined,
              size: 30,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _AgendaTimeline extends StatelessWidget {
  const _AgendaTimeline({required this.agendas});

  final dynamic agendas;

  DateTime? _parseDate(dynamic value) {
    if (value is String) {
      return DateTime.tryParse(value);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (agendas is! List || agendas.isEmpty) {
      return const Text('Sin agenda registrada.');
    }

    final items = (agendas as List).whereType<Map>().toList()
      ..sort((a, b) {
        final aDate =
            _parseDate(a['startTime']) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final bDate =
            _parseDate(b['startTime']) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return aDate.compareTo(bDate);
      });

    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text('Agenda (${items.length})'),
      children: [
        for (final item in items)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule, size: 18),
            title: Text(item['activity']?.toString() ?? '--'),
            subtitle: Text(
              '${formatHumanDate(_parseDate(item['startTime']))} - ${formatHumanDate(_parseDate(item['endTime']))}',
            ),
            trailing: StatusBadge(
              value: item['status']?.toString() ?? 'PENDING',
            ),
          ),
      ],
    );
  }
}
