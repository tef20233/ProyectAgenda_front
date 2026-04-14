import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';
import 'package:electiva_movil/features/modules/presentation/module_widgets.dart';
import 'package:flutter/material.dart';

class SecurityPage extends StatefulWidget {
  const SecurityPage({
    super.key,
    required this.service,
    required this.canReadRoles,
    required this.canReadPermissions,
    required this.canCreateRole,
    required this.canUpdateRole,
    required this.canDeleteRole,
    required this.canCreatePermission,
    required this.canAssignPermissions,
  });

  final ModulesService service;
  final bool canReadRoles;
  final bool canReadPermissions;
  final bool canCreateRole;
  final bool canUpdateRole;
  final bool canDeleteRole;
  final bool canCreatePermission;
  final bool canAssignPermissions;

  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _roles = const [];
  List<Map<String, dynamic>> _permissions = const [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rolesFuture = widget.canReadRoles
          ? widget.service.getRoles(all: true)
          : Future.value(
              PagedResult(
                items: const [],
                page: 1,
                limit: 10,
                total: 0,
                totalPages: 1,
                message: 'Sin permisos',
              ),
            );
      final permissionsFuture = widget.canReadPermissions
          ? widget.service.getPermissions(all: true)
          : Future.value(
              PagedResult(
                items: const [],
                page: 1,
                limit: 10,
                total: 0,
                totalPages: 1,
                message: 'Sin permisos',
              ),
            );

      final results = await Future.wait<PagedResult>([rolesFuture, permissionsFuture]);
      setState(() {
        _roles = results[0].items;
        _permissions = results[1].items;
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

  Future<void> _createRole() async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final created = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Crear rol'),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Nombre del rol',
                border: OutlineInputBorder(),
              ),
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Nombre obligatorio' : null,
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
                  await widget.service.createRole(controller.text.trim());
                  if (context.mounted) {
                    showInfoSnackBar(context, 'Rol creado');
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

  Future<void> _updateRole(Map<String, dynamic> role) async {
    final id = role['id'] as int?;
    if (id == null) {
      return;
    }
    final controller = TextEditingController(text: role['name']?.toString() ?? '');
    final formKey = GlobalKey<FormState>();
    final updated = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Actualizar rol'),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Nombre del rol',
                border: OutlineInputBorder(),
              ),
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Nombre obligatorio' : null,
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
                  await widget.service.updateRole(
                    id: id,
                    name: controller.text.trim(),
                  );
                  if (context.mounted) {
                    showInfoSnackBar(context, 'Rol actualizado');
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
              child: const Text('Guardar'),
            ),
          ],
        );
      },
    );
    if (updated == true) {
      await _load();
    }
  }

  Future<void> _deleteRole(Map<String, dynamic> role) async {
    final id = role['id'] as int?;
    if (id == null) {
      return;
    }
    final confirmed = await showConfirmDialog(
      context,
      title: 'Eliminar rol',
      message: '¿Seguro que deseas eliminar el rol ${role['name'] ?? ''}?',
      confirmLabel: 'Eliminar',
    );
    if (!confirmed) {
      return;
    }
    try {
      await widget.service.deleteRole(id);
      if (mounted) {
        showInfoSnackBar(context, 'Rol eliminado');
      }
      await _load();
    } catch (error) {
      if (mounted) {
        showInfoSnackBar(context, error.toString());
      }
    }
  }

  Future<void> _createPermission() async {
    final nameController = TextEditingController();
    String type = 'READ';
    final formKey = GlobalKey<FormState>();

    final created = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return AlertDialog(
              title: const Text('Crear permiso'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: nameController,
                      decoration: const InputDecoration(
                        labelText: 'Nombre',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) =>
                          (value ?? '').trim().isEmpty ? 'Nombre obligatorio' : null,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: type,
                      decoration: const InputDecoration(
                        labelText: 'Tipo',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'CREATE', child: Text('CREATE')),
                        DropdownMenuItem(value: 'READ', child: Text('READ')),
                        DropdownMenuItem(value: 'UPDATE', child: Text('UPDATE')),
                        DropdownMenuItem(value: 'DELETE', child: Text('DELETE')),
                      ],
                      onChanged: (value) {
                        setModalState(() {
                          type = value ?? 'READ';
                        });
                      },
                    ),
                  ],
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
                      await widget.service.createPermission(
                        name: nameController.text.trim(),
                        type: type,
                      );
                      if (context.mounted) {
                        showInfoSnackBar(context, 'Permiso creado');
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
      },
    );

    if (created == true) {
      await _load();
    }
  }

  Future<void> _assignPermissionsToRole() async {
    final roleIdController = TextEditingController();
    final permissionIdsController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final assigned = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Asignar permisos a rol'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: roleIdController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Role ID',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) =>
                      int.tryParse((value ?? '').trim()) == null ? 'Role ID inválido' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: permissionIdsController,
                  decoration: const InputDecoration(
                    labelText: 'Permission IDs (1,2,3)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final raw = (value ?? '').trim();
                    if (raw.isEmpty) {
                      return 'Debes ingresar IDs';
                    }
                    final ids = raw
                        .split(',')
                        .map((part) => int.tryParse(part.trim()))
                        .whereType<int>()
                        .toList();
                    if (ids.isEmpty) {
                      return 'Formato inválido';
                    }
                    return null;
                  },
                ),
              ],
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
                final ids = permissionIdsController.text
                    .split(',')
                    .map((part) => int.tryParse(part.trim()))
                    .whereType<int>()
                    .toList();
                try {
                  await widget.service.assignPermissionsToRole(
                    roleId: int.parse(roleIdController.text.trim()),
                    permissionIds: ids,
                  );
                  if (context.mounted) {
                    showInfoSnackBar(context, 'Permisos asignados');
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
              child: const Text('Asignar'),
            ),
          ],
        );
      },
    );
    if (assigned == true) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Security'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Roles'),
            Tab(text: 'Permisos'),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (widget.canCreateRole)
                  FilledButton.icon(
                    onPressed: _createRole,
                    icon: const Icon(Icons.add),
                    label: const Text('Crear rol'),
                  ),
                if (widget.canCreatePermission)
                  OutlinedButton.icon(
                    onPressed: _createPermission,
                    icon: const Icon(Icons.security_outlined),
                    label: const Text('Crear permiso'),
                  ),
                if (widget.canAssignPermissions)
                  OutlinedButton.icon(
                    onPressed: _assignPermissionsToRole,
                    icon: const Icon(Icons.link),
                    label: const Text('Asignar permisos'),
                  ),
              ],
            ),
          ),
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          if (_error != null && isNotFoundState(_error))
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Center(
                  child: ModuleNotFoundState(
                    title: 'Seguridad no disponible',
                    description:
                        'El backend devolvió 404 al consultar roles, permisos o asignaciones.',
                    onRetry: _load,
                  ),
                ),
              ),
            )
          else ...[
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: ErrorBanner(message: _error!),
              ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _RolesTab(
                    canReadRoles: widget.canReadRoles,
                    canUpdateRole: widget.canUpdateRole,
                    canDeleteRole: widget.canDeleteRole,
                    roles: _roles,
                    onEdit: _updateRole,
                    onDelete: _deleteRole,
                  ),
                  _PermissionsTab(
                    canReadPermissions: widget.canReadPermissions,
                    permissions: _permissions,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RolesTab extends StatelessWidget {
  const _RolesTab({
    required this.canReadRoles,
    required this.canUpdateRole,
    required this.canDeleteRole,
    required this.roles,
    required this.onEdit,
    required this.onDelete,
  });

  final bool canReadRoles;
  final bool canUpdateRole;
  final bool canDeleteRole;
  final List<Map<String, dynamic>> roles;
  final Future<void> Function(Map<String, dynamic> role) onEdit;
  final Future<void> Function(Map<String, dynamic> role) onDelete;

  @override
  Widget build(BuildContext context) {
    if (!canReadRoles) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No tienes permiso para listar roles.'),
        ),
      );
    }
    if (roles.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No hay roles.'),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemBuilder: (context, index) {
        final role = roles[index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  role['name']?.toString() ?? '--',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Text('Role ID: ${role['id'] ?? '--'}'),
                Text('Usuarios: ${(role['_count'] as Map?)?['users'] ?? '--'}'),
                Text(
                  'Permisos asignados: ${(role['_count'] as Map?)?['rolePermissions'] ?? '--'}',
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    if (canUpdateRole)
                      OutlinedButton(
                        onPressed: () => onEdit(role),
                        child: const Text('Editar'),
                      ),
                    if (canDeleteRole)
                      OutlinedButton(
                        onPressed: () => onDelete(role),
                        child: const Text('Eliminar'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemCount: roles.length,
    );
  }
}

class _PermissionsTab extends StatelessWidget {
  const _PermissionsTab({
    required this.canReadPermissions,
    required this.permissions,
  });

  final bool canReadPermissions;
  final List<Map<String, dynamic>> permissions;

  @override
  Widget build(BuildContext context) {
    if (!canReadPermissions) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No tienes permiso para listar permisos.'),
        ),
      );
    }
    if (permissions.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No hay permisos.'),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemBuilder: (context, index) {
        final permission = permissions[index];
        return Card(
          child: ListTile(
            title: Text(permission['name']?.toString() ?? '--'),
            subtitle: Text('ID: ${permission['id'] ?? '--'}'),
            trailing: StatusBadge(value: permission['type']?.toString() ?? 'READ'),
          ),
        );
      },
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemCount: permissions.length,
    );
  }
}
