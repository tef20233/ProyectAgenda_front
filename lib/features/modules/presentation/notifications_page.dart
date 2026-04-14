import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:electiva_movil/core/ui/empty_notifications_state.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';
import 'package:electiva_movil/features/modules/presentation/module_widgets.dart';
import 'package:flutter/material.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({
    super.key,
    required this.service,
    required this.canCreate,
    required this.canRead,
    required this.canUpdate,
  });

  final ModulesService service;
  final bool canCreate;
  final bool canRead;
  final bool canUpdate;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  bool _loading = true;
  String? _error;
  bool _onlyUnread = false;
  List<Map<String, dynamic>> _items = const [];
  int _page = 1;
  final int _limit = 10;
  bool _all = true;
  int _totalPages = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!widget.canRead) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.service.getNotifications(
        page: _page,
        limit: _limit,
        all: _all,
        onlyUnread: _onlyUnread,
      );
      setState(() {
        _items = result.items;
        _totalPages = result.totalPages > 0 ? result.totalPages : 1;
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

  Future<void> _openCreateNotification() async {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController();
    final messageController = TextEditingController();
    final userIdController = TextEditingController();

    final created = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Crear notificación'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: titleController,
                    decoration: const InputDecoration(
                      labelText: 'Título',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? 'Título obligatorio'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: messageController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Mensaje',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? 'Mensaje obligatorio'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: userIdController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'User ID',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) =>
                        int.tryParse((value ?? '').trim()) == null
                        ? 'User ID inválido'
                        : null,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) {
                  return;
                }
                try {
                  await widget.service.createNotification(
                    title: titleController.text.trim(),
                    message: messageController.text.trim(),
                    userId: int.parse(userIdController.text.trim()),
                  );
                  if (context.mounted) {
                    showInfoSnackBar(context, 'Notificación creada');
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
              child: const Text('Crear'),
            ),
          ],
        );
      },
    );

    if (created == true) {
      await _load();
    }
  }

  Future<void> _markAsRead(Map<String, dynamic> item) async {
    final id = item['id'] as int?;
    if (id == null) {
      return;
    }
    final confirmed = await showConfirmDialog(
      context,
      title: 'Marcar como leída',
      message: 'La notificación se marcará como leída.',
      confirmLabel: 'Marcar',
    );
    if (!confirmed) {
      return;
    }
    try {
      await widget.service.markNotificationAsRead(id);
      if (mounted) {
        showInfoSnackBar(context, 'Notificación actualizada');
      }
      await _load();
    } catch (error) {
      if (mounted) {
        showInfoSnackBar(context, error.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: widget.canCreate
          ? FloatingActionButton.extended(
              heroTag: 'notifications-create-fab',
              onPressed: _openCreateNotification,
              icon: const Icon(Icons.add),
              label: const Text('Crear'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            if (widget.canRead)
              Row(
                children: [
                  const Text('Solo no leídas'),
                  Switch(
                    value: _onlyUnread,
                    onChanged: (value) {
                      setState(() {
                        _onlyUnread = value;
                        _page = 1;
                      });
                      _load();
                    },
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
                      _load();
                    },
                  ),
                ],
              ),
            if (widget.canRead)
              Row(
                children: [
                  IconButton(
                    onPressed: _all || _page <= 1
                        ? null
                        : () {
                            setState(() {
                              _page -= 1;
                            });
                            _load();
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
                            _load();
                          },
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            if (!widget.canRead)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No tienes permisos para ver notificaciones.'),
                ),
              ),
            if (_loading) const Center(child: CircularProgressIndicator()),
            if (_error != null && isNotFoundState(_error)) ...[
              ModuleNotFoundState(
                title: 'Notificaciones no disponibles',
                description:
                    'No encontramos la ruta de notificaciones o el backend respondió 404.',
                onRetry: _load,
              ),
            ] else ...[
              if (_error != null) ...[
                ErrorBanner(message: _error!),
                const SizedBox(height: 8),
              ],
              if (!_loading &&
                  _error == null &&
                  _items.isEmpty &&
                  widget.canRead)
                AppEmptyNotificationsView(
                  compact: true,
                  eyebrow: 'Modulo de notificaciones',
                  title: 'Bandeja vacia',
                  description:
                      'Todavia no hay notificaciones registradas. Cuando entre actividad nueva, aparecera aqui.',
                  actionLabel: 'Actualizar',
                  onAction: _load,
                  tags: const <String>[
                    'Sin envios',
                    'Sin alertas',
                    'Modulo limpio',
                  ],
                ),
              for (final item in _items) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['title']?.toString() ?? '--',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(item['message']?.toString() ?? '--'),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Spacer(),
                            if (widget.canUpdate)
                              OutlinedButton(
                                onPressed: () => _markAsRead(item),
                                child: const Text('Marcar leída'),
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
    );
  }
}
