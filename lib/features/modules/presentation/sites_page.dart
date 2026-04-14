import 'package:cached_network_image/cached_network_image.dart';
import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:electiva_movil/core/ui/responsive_layout.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';
import 'package:electiva_movil/features/modules/presentation/module_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

enum _SiteViewFilter {
  all('Todo'),
  active('Activos'),
  withEvents('Con eventos'),
  mapped('Con mapa'),
  ready('Listos');

  const _SiteViewFilter(this.label);

  final String label;
}

enum _SiteSortOption {
  recommended('Recomendado'),
  name('Nombre A-Z'),
  capacity('Capacidad'),
  events('Agenda');

  const _SiteSortOption(this.label);

  final String label;
}

class SitesPage extends StatefulWidget {
  const SitesPage({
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
  State<SitesPage> createState() => _SitesPageState();
}

class _SitesPageState extends State<SitesPage> {
  final NumberFormat _capacityFormatter = NumberFormat.decimalPattern('es_CO');
  final TextEditingController _searchController = TextEditingController();

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = const [];
  int _page = 1;
  final int _limit = 10;
  bool _all = true;
  int _totalPages = 1;
  String _searchQuery = '';
  _SiteViewFilter _selectedFilter = _SiteViewFilter.all;
  _SiteSortOption _selectedSort = _SiteSortOption.recommended;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_handleSearchChanged);
    _loadSites();
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_handleSearchChanged)
      ..dispose();
    super.dispose();
  }

  void _handleSearchChanged() {
    final nextQuery = _searchController.text.trim();
    if (nextQuery == _searchQuery) {
      return;
    }
    setState(() {
      _searchQuery = nextQuery;
    });
  }

  Future<void> _loadSites() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await widget.service.getSites(
        page: _page,
        limit: _limit,
        all: _all,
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

  Future<void> _openSiteForm({Map<String, dynamic>? initial}) async {
    final isEditing = initial != null;
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController(
      text: initial?['name']?.toString() ?? '',
    );
    final ubicationController = TextEditingController(
      text: initial?['ubication']?.toString() ?? '',
    );
    final directionController = TextEditingController(
      text: initial?['direction']?.toString() ?? '',
    );
    final imageUrlController = TextEditingController(
      text: _siteImageUrl(initial),
    );
    final latitudeController = TextEditingController(
      text: _formatCoordinateInput(initial?['latitude']),
    );
    final longitudeController = TextEditingController(
      text: _formatCoordinateInput(initial?['longitude']),
    );
    final phoneController = TextEditingController(
      text: initial?['phone']?.toString() ?? '',
    );
    final emailController = TextEditingController(
      text: initial?['email']?.toString() ?? '',
    );
    final capacityController = TextEditingController(
      text: initial?['capacity']?.toString() ?? '',
    );
    final statusOptions = <String>['ACTIVE', 'INACTIVE', 'ARCHIVED'];
    final initialStatus =
        (initial?['status']?.toString().trim().isNotEmpty ?? false)
        ? initial!['status'].toString().trim().toUpperCase()
        : 'ACTIVE';
    String selectedStatus = statusOptions.contains(initialStatus) ? initialStatus : 'ACTIVE';

    final submitResult = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (formContext, formSetState) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        isEditing ? 'Editar sede' : 'Crear sede',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppTheme.divider),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [AppTheme.surfaceRaised, AppTheme.surface],
                          ),
                        ),
                        child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 44,
                          width: 44,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: AppTheme.brandPrimary.withValues(
                              alpha: 0.14,
                            ),
                          ),
                          child: Icon(
                            isEditing
                                ? Icons.edit_location_alt_outlined
                                : Icons.add_business_outlined,
                            color: AppTheme.brandPrimary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isEditing
                                    ? 'Refina la ficha de la sede'
                                    : 'Crea una ficha visual mas completa',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Incluye portada, coordenadas y contacto para que la tarjeta se vea menos basica.',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  AnimatedBuilder(
                    animation: imageUrlController,
                    builder: (context, _) {
                      return _SiteImagePreview(
                        imageUrl: _normalizeOptionalText(
                          imageUrlController.text,
                        ),
                        height: 168,
                        emptyLabel: 'Agrega una portada para esta sede',
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  const _FormSectionLabel(
                    title: 'Identidad de la sede',
                    subtitle:
                        'Nombre, zona visible y recurso grafico principal.',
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
                  TextFormField(
                    controller: ubicationController,
                    decoration: const InputDecoration(
                      labelText: 'Ubicacion',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? 'La ubicacion es obligatoria'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  const _FormSectionLabel(
                    title: 'Ubicacion y acceso',
                    subtitle: 'Direccion publica y coordenadas para Maps.',
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: directionController,
                    decoration: const InputDecoration(
                      labelText: 'Direccion',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? 'La direccion es obligatoria'
                        : null,
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: imageUrlController,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'URL de imagen',
                      hintText: 'https://...',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final raw = (value ?? '').trim();
                      if (raw.isEmpty) {
                        return null;
                      }
                      final uri = Uri.tryParse(raw);
                      if (uri == null || !uri.hasScheme || !uri.hasAuthority) {
                        return 'La URL de imagen no es valida';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final stackFields = constraints.maxWidth < 520;
                      final latitudeField = TextFormField(
                        controller: latitudeController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Latitud',
                          hintText: '2.9386',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final raw = (value ?? '').trim();
                          final sibling = longitudeController.text.trim();
                          if (raw.isEmpty && sibling.isEmpty) {
                            return null;
                          }
                          if (raw.isEmpty || sibling.isEmpty) {
                            return 'Completa ambas';
                          }
                          final parsed = _parseCoordinate(raw);
                          if (parsed == null || parsed < -90 || parsed > 90) {
                            return 'Latitud invalida';
                          }
                          return null;
                        },
                      );
                      final longitudeField = TextFormField(
                        controller: longitudeController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Longitud',
                          hintText: '-75.2811',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final raw = (value ?? '').trim();
                          final sibling = latitudeController.text.trim();
                          if (raw.isEmpty && sibling.isEmpty) {
                            return null;
                          }
                          if (raw.isEmpty || sibling.isEmpty) {
                            return 'Completa ambas';
                          }
                          final parsed = _parseCoordinate(raw);
                          if (parsed == null || parsed < -180 || parsed > 180) {
                            return 'Longitud invalida';
                          }
                          return null;
                        },
                      );

                      if (stackFields) {
                        return Column(
                          children: [
                            latitudeField,
                            const SizedBox(height: 10),
                            longitudeField,
                          ],
                        );
                      }

                      return Row(
                        children: [
                          Expanded(child: latitudeField),
                          const SizedBox(width: 10),
                          Expanded(child: longitudeField),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  const _FormSectionLabel(
                    title: 'Contacto y operacion',
                    subtitle:
                        'Informacion publica que resume la capacidad de la sede.',
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Telefono',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final v = (value ?? '').trim();
                      if (v.isEmpty) {
                        return 'El telefono es obligatorio';
                      }
                      if (v.length < 10 || v.length > 12) {
                        return 'Debe tener entre 10 y 12 digitos';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final v = (value ?? '').trim();
                      if (v.isEmpty) {
                        return 'El email es obligatorio';
                      }
                      if (!v.contains('@')) {
                        return 'Email invalido';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: capacityController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Capacidad',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final number = int.tryParse((value ?? '').trim());
                      if (number == null || number <= 0) {
                        return 'Capacidad invalida';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  if (isEditing)
                    DropdownButtonFormField<String>(
                      value: selectedStatus,
                      decoration: const InputDecoration(
                        labelText: 'Estado',
                        border: OutlineInputBorder(),
                      ),
                      items: statusOptions
                          .map(
                            (status) => DropdownMenuItem<String>(
                              value: status,
                              child: Text(status),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) {
                          return;
                        }
                        formSetState(() {
                          selectedStatus = value;
                        });
                      },
                    ),
                  if (isEditing) const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () async {
                      if (!formKey.currentState!.validate()) {
                        return;
                      }

                      final body = <String, dynamic>{
                        'name': nameController.text.trim(),
                        'ubication': ubicationController.text.trim(),
                        'direction': directionController.text.trim(),
                        'imageUrl': _normalizeOptionalText(
                          imageUrlController.text,
                        ),
                        'latitude': _parseCoordinate(latitudeController.text),
                        'longitude': _parseCoordinate(longitudeController.text),
                        'phone': phoneController.text.trim(),
                        'email': emailController.text.trim(),
                        'capacity': int.parse(capacityController.text.trim()),
                      };

                      try {
                        late final Map<String, dynamic> result;
                        if (isEditing) {
                          body['status'] = selectedStatus;
                          final id = initial['id'] as int;
                          result = await widget.service.updateSite(id, body);
                        } else {
                          result = await widget.service.createSite(body);
                        }
                        
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop({
                            'saved': true,
                            'message':
                                result['__compatWarning']?.toString() ??
                                (isEditing
                                    ? 'Sitio actualizado'
                                    : 'Sitio creado'),
                          });
                        }
                      } on ApiException catch (error) {
                        if (sheetContext.mounted) {
                          showInfoSnackBar(sheetContext, error.message);
                        }
                      } catch (error) {
                        if (sheetContext.mounted) {
                          showInfoSnackBar(sheetContext, error.toString());
                        }
                      }
                    },
                    icon: Icon(
                      isEditing
                          ? Icons.save_outlined
                          : Icons.add_business_outlined,
                    ),
                    label: Text(isEditing ? 'Guardar cambios' : 'Crear sede'),
                  ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );

    if (submitResult?['saved'] == true) {
      if (mounted) {
        final message =
            submitResult?['message']?.toString() ?? 'Sitio guardado';
        showInfoSnackBar(context, message);
      }
      await _loadSites();
    }
  }

  Future<void> _deleteSite(Map<String, dynamic> item) async {
    final id = item['id'] as int?;
    if (id == null) {
      return;
    }

    final confirmed = await showConfirmDialog(
      context,
      title: 'Eliminar sede',
      message:
          'Esta accion eliminara la sede y puede afectar eventos asociados.',
      confirmLabel: 'Eliminar',
    );
    if (!confirmed) {
      return;
    }

    try {
      await widget.service.deleteSite(id);
      if (mounted) {
        showInfoSnackBar(context, 'Sitio eliminado');
      }
      await _loadSites();
    } catch (error) {
      if (mounted) {
        showInfoSnackBar(context, error.toString());
      }
    }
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

  double? _asDouble(dynamic value) {
    if (value is double) {
      return value;
    }
    if (value is num) {
      return value.toDouble();
    }
    if (value is String) {
      return double.tryParse(value);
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

  double? _parseCoordinate(String value) {
    final raw = value.trim().replaceAll(',', '.');
    if (raw.isEmpty) {
      return null;
    }
    return double.tryParse(raw);
  }

  String _formatCoordinateInput(dynamic value) {
    final parsed = _asDouble(value);
    if (parsed == null) {
      return '';
    }
    final text = parsed.toStringAsFixed(6);
    return text
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  String _formatCoordinateValue(dynamic value) {
    final parsed = _asDouble(value);
    if (parsed == null) {
      return '--';
    }
    return parsed.toStringAsFixed(5);
  }

  String _formatCapacity(dynamic value) {
    final parsed = _asInt(value);
    if (parsed == null) {
      return '--';
    }
    return _capacityFormatter.format(parsed);
  }

  String? _normalizeOptionalText(String value) {
    final normalized = value.trim();
    return normalized.isEmpty ? null : normalized;
  }

  String? _siteImageUrl(Map<String, dynamic>? item) {
    if (item == null) {
      return null;
    }
    final value = item['imageUrl']?.toString().trim();
    if (value == null || value.isEmpty) {
      return null;
    }
    return value;
  }

  String? _siteMapsUrl(Map<String, dynamic> item) {
    final value = item['mapsUrl']?.toString().trim();
    if (value != null && value.isNotEmpty) {
      return value;
    }

    final latitude = _asDouble(item['latitude']);
    final longitude = _asDouble(item['longitude']);
    if (latitude != null && longitude != null) {
      return 'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';
    }

    final direction = item['direction']?.toString().trim();
    final ubication = item['ubication']?.toString().trim();
    final query = [
      direction,
      ubication,
    ].whereType<String>().where((value) => value.isNotEmpty).join(', ');
    if (query.isEmpty) {
      return null;
    }
    return 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}';
  }

  String? _sitePhone(Map<String, dynamic> item) {
    final value = item['phone']?.toString().trim();
    return value == null || value.isEmpty ? null : value;
  }

  String? _siteEmail(Map<String, dynamic> item) {
    final value = item['email']?.toString().trim();
    if (value == null || value.isEmpty || !value.contains('@')) {
      return null;
    }
    return value;
  }

  bool _hasCoordinates(Map<String, dynamic> item) {
    return _asDouble(item['latitude']) != null &&
        _asDouble(item['longitude']) != null;
  }

  bool _isActiveSite(Map<String, dynamic> item) {
    final status = item['status']?.toString().trim().toUpperCase();
    return status == 'ACTIVE';
  }

  bool _isReadySite(Map<String, dynamic> item) {
    return _siteImageUrl(item) != null &&
        _hasCoordinates(item) &&
        _sitePhone(item) != null &&
        _siteEmail(item) != null;
  }

  int _siteQualityScore(Map<String, dynamic> item) {
    var points = 0;
    if (_siteImageUrl(item) != null) {
      points++;
    }
    if (_hasCoordinates(item)) {
      points++;
    }
    if (_sitePhone(item) != null) {
      points++;
    }
    if (_siteEmail(item) != null) {
      points++;
    }
    if (_eventsCount(item['events']) > 0) {
      points++;
    }
    return ((points / 5) * 100).round();
  }

  String _siteQualityLabel(int score) {
    if (score >= 100) {
      return 'Ficha completa';
    }
    if (score >= 80) {
      return 'Lista para publicar';
    }
    if (score >= 60) {
      return 'Buena base';
    }
    return 'Necesita trabajo';
  }

  String _normalizeSearchText(String value) {
    const replacements = {
      '\u00E1': 'a',
      '\u00E9': 'e',
      '\u00ED': 'i',
      '\u00F3': 'o',
      '\u00FA': 'u',
      '\u00E4': 'a',
      '\u00EB': 'e',
      '\u00EF': 'i',
      '\u00F6': 'o',
      '\u00FC': 'u',
      '\u00F1': 'n',
    };
    final lower = value.toLowerCase().trim();
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final char = String.fromCharCode(rune);
      buffer.write(replacements[char] ?? char);
    }
    return buffer.toString();
  }

  bool _matchesSearch(Map<String, dynamic> item, String query) {
    if (query.isEmpty) {
      return true;
    }

    final fields = <String>[
      item['name']?.toString() ?? '',
      item['ubication']?.toString() ?? '',
      item['direction']?.toString() ?? '',
      item['status']?.toString() ?? '',
      item['phone']?.toString() ?? '',
      item['email']?.toString() ?? '',
      if (_hasCoordinates(item))
        '${_formatCoordinateValue(item['latitude'])} ${_formatCoordinateValue(item['longitude'])}',
    ];

    final events = item['events'];
    if (events is List) {
      for (final event in events.whereType<Map>()) {
        fields.add(event['name']?.toString() ?? '');
        fields.add(event['type']?.toString() ?? '');
        fields.add(event['status']?.toString() ?? '');
      }
    }

    return fields.any((field) => _normalizeSearchText(field).contains(query));
  }

  List<Map<String, dynamic>> get _visibleItems {
    final query = _normalizeSearchText(_searchQuery);
    final items = _items.where((item) {
      if (!_matchesSearch(item, query)) {
        return false;
      }

      return switch (_selectedFilter) {
        _SiteViewFilter.all => true,
        _SiteViewFilter.active => _isActiveSite(item),
        _SiteViewFilter.withEvents => _eventsCount(item['events']) > 0,
        _SiteViewFilter.mapped => _hasCoordinates(item),
        _SiteViewFilter.ready => _isReadySite(item),
      };
    }).toList();

    items.sort((a, b) {
      return switch (_selectedSort) {
        _SiteSortOption.name =>
          (a['name']?.toString() ?? '').toLowerCase().compareTo(
            (b['name']?.toString() ?? '').toLowerCase(),
          ),
        _SiteSortOption.capacity => (_asInt(b['capacity']) ?? 0).compareTo(
          _asInt(a['capacity']) ?? 0,
        ),
        _SiteSortOption.events => _eventsCount(
          b['events'],
        ).compareTo(_eventsCount(a['events'])),
        _SiteSortOption.recommended => _compareRecommendedSites(a, b),
      };
    });

    return items;
  }

  int _compareRecommendedSites(Map<String, dynamic> a, Map<String, dynamic> b) {
    final qualityCompare = _siteQualityScore(b).compareTo(_siteQualityScore(a));
    if (qualityCompare != 0) {
      return qualityCompare;
    }

    final statusCompare = (_isActiveSite(b) ? 1 : 0).compareTo(
      _isActiveSite(a) ? 1 : 0,
    );
    if (statusCompare != 0) {
      return statusCompare;
    }

    final eventsCompare = _eventsCount(
      b['events'],
    ).compareTo(_eventsCount(a['events']));
    if (eventsCompare != 0) {
      return eventsCompare;
    }

    final capacityCompare = (_asInt(b['capacity']) ?? 0).compareTo(
      _asInt(a['capacity']) ?? 0,
    );
    if (capacityCompare != 0) {
      return capacityCompare;
    }

    return (a['name']?.toString() ?? '').toLowerCase().compareTo(
      (b['name']?.toString() ?? '').toLowerCase(),
    );
  }

  void _clearLocalControls() {
    final hasChanges =
        _searchQuery.isNotEmpty ||
        _selectedFilter != _SiteViewFilter.all ||
        _selectedSort != _SiteSortOption.recommended;
    if (!hasChanges) {
      return;
    }

    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedFilter = _SiteViewFilter.all;
      _selectedSort = _SiteSortOption.recommended;
    });
  }

  String get _localScopeHint {
    if (_all) {
      return 'Los filtros se aplican sobre el lote completo cargado.';
    }
    return 'Los filtros se aplican solo sobre la pagina $_page visible.';
  }

  String get _activeFilterLabel {
    return switch (_selectedFilter) {
      _SiteViewFilter.all => 'Sin filtro',
      _SiteViewFilter.active => 'Solo activos',
      _SiteViewFilter.withEvents => 'Solo con agenda',
      _SiteViewFilter.mapped => 'Solo georreferenciados',
      _SiteViewFilter.ready => 'Solo listos para publicar',
    };
  }

  Future<void> _openUri(Uri uri, {required String failureMessage}) async {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      showInfoSnackBar(context, failureMessage);
    }
  }

  Future<void> _openMapsUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      if (mounted) {
        showInfoSnackBar(context, 'El enlace de Maps no es valido');
      }
      return;
    }

    await _openUri(uri, failureMessage: 'No fue posible abrir Google Maps');
  }

  Future<void> _callSite(String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.isEmpty) {
      if (mounted) {
        showInfoSnackBar(context, 'El telefono de la sede no es valido');
      }
      return;
    }

    await _openUri(
      Uri(scheme: 'tel', path: digits),
      failureMessage: 'No fue posible abrir la llamada',
    );
  }

  Future<void> _emailSite(String email) async {
    await _openUri(
      Uri(
        scheme: 'mailto',
        path: email,
        queryParameters: const {'subject': 'Contacto desde Carivent'},
      ),
      failureMessage: 'No fue posible abrir el correo',
    );
  }

  Future<void> _copyCoordinates(String coordinates) async {
    await Clipboard.setData(ClipboardData(text: coordinates));
    if (mounted) {
      showInfoSnackBar(context, 'Coordenadas copiadas');
    }
  }

  int _eventsCount(dynamic events) {
    if (events is! List) {
      return 0;
    }
    return events.whereType<Map>().length;
  }

  int get _activeSitesCount {
    return _visibleItems.where(_isActiveSite).length;
  }

  int get _sitesWithEventsCount {
    return _visibleItems
        .where((item) => _eventsCount(item['events']) > 0)
        .length;
  }

  int get _readySitesCount {
    return _visibleItems.where(_isReadySite).length;
  }

  int get _totalCapacity {
    return _visibleItems.fold<int>(
      0,
      (sum, item) => sum + (_asInt(item['capacity']) ?? 0),
    );
  }

  String _countLabel(int count, String singular, String plural) {
    return '$count ${count == 1 ? singular : plural}';
  }

  String get _scopeLabel {
    return _all ? 'Coleccion completa' : 'Pagina $_page de $_totalPages';
  }

  bool get _showLegacySitesList => false;

  Widget _buildHeroSection(BuildContext context, ResponsiveLayoutData layout) {
    final theme = Theme.of(context);
    final visibleCount = _visibleItems.length;
    return Container(
      padding: EdgeInsets.all(layout.isPhone ? 20 : 28),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppTheme.divider),
        gradient: AppTheme.heroPanelGradient,
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 28,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: -52,
            right: -28,
            child: Container(
              height: 156,
              width: 156,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.brandPrimary.withValues(alpha: 0.08),
              ),
            ),
          ),
          Positioned(
            bottom: -76,
            left: -44,
            child: Container(
              height: 190,
              width: 190,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.accentTeal.withValues(alpha: 0.08),
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 780;
              final mainContent = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.storefront_rounded,
                          size: 16,
                          color: AppTheme.brandPrimary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'SEDES Y LOCACIONES',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Gestiona sedes como un catalogo editorial, no como un CRUD.',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontSize: stacked ? 28 : 34,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Busca, filtra, prioriza y revisa la calidad de cada ficha antes de abrirla al publico. La vista ahora combina operacion, georreferenciacion y completitud del contenido.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppTheme.textSecondary,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _HeroTag(
                        icon: Icons.grid_view_rounded,
                        label: '${_items.length} cargados',
                      ),
                      _HeroTag(
                        icon: Icons.tune_rounded,
                        label: '$visibleCount visibles',
                      ),
                      _HeroTag(
                        icon: Icons.verified_outlined,
                        label: '$_readySitesCount listas',
                      ),
                    ],
                  ),
                ],
              );

              final summaryPanel = _HeroMetricPanel(
                scopeLabel: _scopeLabel,
                activeSites: _activeSitesCount,
                totalCapacity: _capacityFormatter.format(_totalCapacity),
                sitesWithEvents: _sitesWithEventsCount,
                readySites: _readySitesCount,
                visibleSites: visibleCount,
                totalLoadedSites: _items.length,
                onCreate: !layout.isPhone && widget.canCreate
                    ? () => _openSiteForm()
                    : null,
              );

              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    mainContent,
                    const SizedBox(height: 20),
                    summaryPanel,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: mainContent),
                  const SizedBox(width: 20),
                  SizedBox(width: 300, child: summaryPanel),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildToolbarCard(BuildContext context, ResponsiveLayoutData layout) {
    final visibleCount = _visibleItems.length;
    final hasLocalControls =
        _searchQuery.isNotEmpty ||
        _selectedFilter != _SiteViewFilter.all ||
        _selectedSort != _SiteSortOption.recommended;

    return ModuleSectionCard(
      padding: EdgeInsets.all(layout.isPhone ? 16 : 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Exploracion del catalogo',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Busca por nombre, ubicacion, direccion, contacto o agenda. $_localScopeHint',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final stackSearch = constraints.maxWidth < 760;
              final searchField = TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Buscar sedes, correos, telefonos o eventos...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchQuery.isEmpty
                      ? null
                      : IconButton(
                          onPressed: _searchController.clear,
                          icon: const Icon(Icons.close_rounded),
                          tooltip: 'Limpiar busqueda',
                        ),
                ),
              );
              final sortField = DropdownButtonFormField<_SiteSortOption>(
                initialValue: _selectedSort,
                decoration: const InputDecoration(labelText: 'Orden'),
                items: _SiteSortOption.values
                    .map(
                      (option) => DropdownMenuItem<_SiteSortOption>(
                        value: option,
                        child: Text(option.label),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) {
                    return;
                  }
                  setState(() {
                    _selectedSort = value;
                  });
                },
              );

              if (stackSearch) {
                return Column(
                  children: [
                    searchField,
                    const SizedBox(height: 12),
                    sortField,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: searchField),
                  const SizedBox(width: 12),
                  Expanded(child: sortField),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _SiteViewFilter.values.map((filter) {
              return ChoiceChip(
                label: Text(filter.label),
                selected: _selectedFilter == filter,
                onSelected: (_) {
                  setState(() {
                    _selectedFilter = filter;
                  });
                },
              );
            }).toList(),
          ),
          if (hasLocalControls) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _clearLocalControls,
                icon: const Icon(Icons.restart_alt_rounded),
                label: const Text('Restablecer filtros'),
              ),
            ),
          ],
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 860;
              final overview = _ControlPanel(
                title: 'Vista local',
                subtitle: hasLocalControls
                    ? 'La lista ya esta refinada por busqueda, filtro u orden.'
                    : 'Estas viendo el resultado sin refinamientos locales.',
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ModuleInfoPill(
                      icon: Icons.visibility_outlined,
                      label: '$visibleCount de ${_items.length} visibles',
                    ),
                    ModuleInfoPill(
                      icon: Icons.filter_alt_outlined,
                      label: _activeFilterLabel,
                    ),
                    ModuleInfoPill(
                      icon: Icons.swap_vert_rounded,
                      label: _selectedSort.label,
                    ),
                  ],
                ),
              );
              final pagination = _ControlPanel(
                title: 'Paginacion',
                subtitle: _all
                    ? 'El catalogo completo esta activo.'
                    : 'Navega por lotes sin abandonar esta vista.',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ToolbarIconButton(
                      icon: Icons.chevron_left,
                      onPressed: _all || _page <= 1
                          ? null
                          : () {
                              setState(() {
                                _page -= 1;
                              });
                              _loadSites();
                            },
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$_page / $_totalPages',
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'pagina visible',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    _ToolbarIconButton(
                      icon: Icons.chevron_right,
                      onPressed: _all || _page >= _totalPages
                          ? null
                          : () {
                              setState(() {
                                _page += 1;
                              });
                              _loadSites();
                            },
                    ),
                  ],
                ),
              );
              final scope = _ControlPanel(
                title: 'Modo de consulta',
                subtitle:
                    'Alterna entre pagina actual y catalogo completo del backend.',
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceRaised,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppTheme.divider),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Modo all',
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _all
                                  ? 'Catalogo completo activo'
                                  : 'Vista paginada activa',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _all,
                        onChanged: (value) {
                          setState(() {
                            _all = value;
                            _page = 1;
                          });
                          _loadSites();
                        },
                      ),
                    ],
                  ),
                ),
              );

              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    overview,
                    const SizedBox(height: 12),
                    pagination,
                    const SizedBox(height: 12),
                    scope,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: overview),
                  const SizedBox(width: 14),
                  Expanded(child: pagination),
                  const SizedBox(width: 14),
                  Expanded(child: scope),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState(BuildContext context, ResponsiveLayoutData layout) {
    return Column(
      key: const ValueKey('sites-loading'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ModuleSectionCard(
          child: Row(
            children: [
              Container(
                height: 46,
                width: 46,
                decoration: BoxDecoration(
                  color: AppTheme.brandPrimary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cargando el catalogo de sedes',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Estamos preparando la nueva composicion con capacidad, contacto y eventos.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 960 ? 2 : 1;
            final spacing = 16.0;
            final itemWidth = columns == 1
                ? constraints.maxWidth
                : (constraints.maxWidth - spacing) / columns;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: List.generate(
                columns == 1 ? 2 : 4,
                (_) => SizedBox(
                  width: itemWidth,
                  child: _LoadingSiteCard(
                    imageHeight: layout.isPhone ? 210 : 228,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return ModuleSectionCard(
      key: const ValueKey('sites-empty'),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: AppTheme.brandPrimary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.storefront_outlined,
              color: AppTheme.brandPrimary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'No hay sedes para mostrar.',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'Cuando el backend entregue sedes apareceran aqui con una ficha mas rica: portada, capacidad, contacto y agenda.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppTheme.textSecondary,
              height: 1.55,
            ),
          ),
          if (widget.canCreate) ...[
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _openSiteForm,
              icon: const Icon(Icons.add_business_outlined),
              label: const Text('Crear primera sede'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCollectionHeader(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < 760;
        final visibleCount = _visibleItems.length;
        final titleBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Catalogo curado',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontSize: 20),
            ),
            const SizedBox(height: 6),
            Text(
              'Mostrando $visibleCount de ${_items.length} sedes dentro de $_scopeLabel.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppTheme.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        );
        final metrics = Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ModuleInfoPill(
              icon: Icons.bolt_outlined,
              label: _countLabel(_activeSitesCount, 'activo', 'activos'),
            ),
            ModuleInfoPill(
              icon: Icons.event_note_outlined,
              label: _countLabel(
                _sitesWithEventsCount,
                'sede con agenda',
                'sedes con agenda',
              ),
            ),
            ModuleInfoPill(
              icon: Icons.verified_outlined,
              label: '$_readySitesCount listas',
            ),
          ],
        );

        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [titleBlock, const SizedBox(height: 12), metrics],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: titleBlock),
            const SizedBox(width: 16),
            Flexible(
              child: Align(alignment: Alignment.centerRight, child: metrics),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSitesGrid(BuildContext context, ResponsiveLayoutData layout) {
    final visibleItems = _visibleItems;
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 960 ? 2 : 1;
        final spacing = 16.0;
        final itemWidth = columns == 1
            ? constraints.maxWidth
            : (constraints.maxWidth - spacing) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: visibleItems.map((item) {
            final mapsUrl = _siteMapsUrl(item);
            final phone = _sitePhone(item);
            final email = _siteEmail(item);
            final coordinatesText = _hasCoordinates(item)
                ? '${_formatCoordinateValue(item['latitude'])}, ${_formatCoordinateValue(item['longitude'])}'
                : null;
            return SizedBox(
              width: itemWidth,
              child: _SiteCard(
                item: item,
                imageHeight: layout.isPhone ? 210 : 228,
                capacityText: _formatCapacity(item['capacity']),
                coordinatesText: coordinatesText,
                eventsCount: _eventsCount(item['events']),
                qualityScore: _siteQualityScore(item),
                qualityLabel: _siteQualityLabel(_siteQualityScore(item)),
                onOpenMaps: mapsUrl != null
                    ? () => _openMapsUrl(mapsUrl)
                    : null,
                onCall: phone != null ? () => _callSite(phone) : null,
                onEmail: email != null ? () => _emailSite(email) : null,
                onCopyCoordinates: coordinatesText != null
                    ? () => _copyCoordinates(coordinatesText)
                    : null,
                onEdit: widget.canUpdate && _isOwner(item)
                    ? () => _openSiteForm(initial: item)
                    : null,
                onDelete: widget.canDelete && _isOwner(item)
                    ? () => _deleteSite(item)
                    : null,
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildContentState(BuildContext context, ResponsiveLayoutData layout) {
    final visibleItems = _visibleItems;

    if (_error != null && isNotFoundState(_error)) {
      return Container(
        key: const ValueKey('sites-not-found'),
        child: ModuleNotFoundState(
          title: 'Sedes no disponibles',
          description:
              'No encontramos la ruta de sedes o el backend devolvio 404 para esta consulta.',
          onRetry: _loadSites,
        ),
      );
    }

    if (_loading && _items.isEmpty) {
      return _buildLoadingState(context, layout);
    }

    if (_items.isEmpty) {
      return Column(
        key: const ValueKey('sites-empty-with-banner'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_error != null) ...[
            ErrorBanner(message: _error!),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: _loadSites,
              child: const Text('Reintentar'),
            ),
            const SizedBox(height: 16),
          ],
          _buildEmptyState(context),
        ],
      );
    }

    if (visibleItems.isEmpty) {
      return ModuleSectionCard(
        key: const ValueKey('sites-filter-empty'),
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 52,
              width: 52,
              decoration: BoxDecoration(
                color: AppTheme.brandPrimary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(
                Icons.manage_search_rounded,
                color: AppTheme.brandPrimary,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'No hay coincidencias con tu exploracion actual.',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Prueba con otra busqueda o restablece los filtros para volver a ver las ${_items.length} sedes cargadas.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppTheme.textSecondary,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _clearLocalControls,
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('Quitar filtros'),
            ),
          ],
        ),
      );
    }

    return Column(
      key: ValueKey(
        'sites-grid-${visibleItems.length}-$_loading-$_page-$_all-$_searchQuery-$_selectedFilter-$_selectedSort',
      ),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_error != null) ...[
          ErrorBanner(message: _error!),
          const SizedBox(height: 12),
        ],
        if (_loading) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: const LinearProgressIndicator(minHeight: 4),
          ),
          const SizedBox(height: 16),
        ],
        _buildCollectionHeader(context),
        const SizedBox(height: 14),
        _buildSitesGrid(context, layout),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sedes'),
        actions: [
          IconButton(
            onPressed: _loadSites,
            icon: const Icon(Icons.refresh),
            tooltip: 'Recargar',
          ),
        ],
      ),
      floatingActionButton: widget.canCreate
          ? FloatingActionButton.extended(
              heroTag: 'sites-create-fab',
              onPressed: _openSiteForm,
              icon: const Icon(Icons.add),
              label: const Text('Nueva sede'),
            )
          : null,
      body: ResponsivePageBody(
        builder: (context, layout) => RefreshIndicator(
          onRefresh: _loadSites,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              layout.pagePadding,
              12,
              layout.pagePadding,
              layout.pagePadding + 96,
            ),
            children: [
              _buildHeroSection(context, layout),
              const SizedBox(height: 16),
              _buildToolbarCard(context, layout),
              const SizedBox(height: 18),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: _buildContentState(context, layout),
              ),
              if (_showLegacySitesList) ...[
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 440) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Paginacion',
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
                                        _loadSites();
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
                                        _loadSites();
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
                                  _loadSites();
                                },
                              ),
                            ],
                          ),
                        ],
                      );
                    }

                    return Row(
                      children: [
                        const Text('Paginacion'),
                        const SizedBox(width: 10),
                        IconButton(
                          onPressed: _all || _page <= 1
                              ? null
                              : () {
                                  setState(() {
                                    _page -= 1;
                                  });
                                  _loadSites();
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
                                  _loadSites();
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
                            _loadSites();
                          },
                        ),
                      ],
                    );
                  },
                ),
                if (_loading) const Center(child: CircularProgressIndicator()),
                if (_error != null && isNotFoundState(_error)) ...[
                  ModuleNotFoundState(
                    title: 'Sitios no disponibles',
                    description:
                        'No encontramos la ruta de sedes o el backend devolvió 404 para esta consulta.',
                    onRetry: _loadSites,
                  ),
                ] else ...[
                  if (_error != null) ...[
                    ErrorBanner(message: _error!),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed: _loadSites,
                      child: const Text('Reintentar'),
                    ),
                  ],
                  if (!_loading && _error == null && _items.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No hay sedes para mostrar.'),
                      ),
                    ),
                  for (final item in _items) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _SiteImagePreview(
                              imageUrl: _siteImageUrl(item),
                              height: layout.regularCardImageHeight,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item['name']?.toString() ?? 'Sin nombre',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                StatusBadge(
                                  value:
                                      item['status']?.toString() ?? 'UNKNOWN',
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text('Ubicacion: ${item['ubication'] ?? '--'}'),
                            Text('Direccion: ${item['direction'] ?? '--'}'),
                            Text('Email: ${item['email'] ?? '--'}'),
                            Text('Capacidad: ${item['capacity'] ?? '--'}'),
                            if (_asDouble(item['latitude']) != null &&
                                _asDouble(item['longitude']) != null)
                              Text(
                                'Coordenadas: ${_formatCoordinateValue(item['latitude'])}, ${_formatCoordinateValue(item['longitude'])}',
                              ),
                            const SizedBox(height: 8),
                            _SiteEventsDetail(events: item['events']),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (_siteMapsUrl(item) case final mapsUrl?)
                                  OutlinedButton.icon(
                                    onPressed: () => _openMapsUrl(mapsUrl),
                                    icon: const Icon(Icons.map_outlined),
                                    label: const Text('Abrir Maps'),
                                  ),
                                if (widget.canUpdate && _isOwner(item))
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        _openSiteForm(initial: item),
                                    icon: const Icon(Icons.edit),
                                    label: const Text('Editar'),
                                  ),
                                if (widget.canDelete && _isOwner(item))
                                  OutlinedButton.icon(
                                    onPressed: () => _deleteSite(item),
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
            ],
          ),
        ),
      ),
    );
  }
}

class _FormSectionLabel extends StatelessWidget {
  const _FormSectionLabel({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _HeroTag extends StatelessWidget {
  const _HeroTag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppTheme.brandPrimary),
          const SizedBox(width: 8),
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

class _HeroMetricPanel extends StatelessWidget {
  const _HeroMetricPanel({
    required this.scopeLabel,
    required this.activeSites,
    required this.totalCapacity,
    required this.sitesWithEvents,
    required this.readySites,
    required this.visibleSites,
    required this.totalLoadedSites,
    this.onCreate,
  });

  final String scopeLabel;
  final int activeSites;
  final String totalCapacity;
  final int sitesWithEvents;
  final int readySites;
  final int visibleSites;
  final int totalLoadedSites;
  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                height: 42,
                width: 42,
                decoration: BoxDecoration(
                  color: AppTheme.brandPrimary.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.analytics_outlined,
                  color: AppTheme.brandPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Resumen visible',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$visibleSites de $totalLoadedSites visibles | $scopeLabel',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Divider(color: AppTheme.divider.withValues(alpha: 0.9)),
          const SizedBox(height: 16),
          _HeroMetricRow(label: 'Activos', value: '$activeSites'),
          const SizedBox(height: 12),
          _HeroMetricRow(label: 'Capacidad total', value: totalCapacity),
          const SizedBox(height: 12),
          _HeroMetricRow(label: 'Sedes con agenda', value: '$sitesWithEvents'),
          const SizedBox(height: 12),
          _HeroMetricRow(label: 'Listos para publicar', value: '$readySites'),
          if (onCreate != null) ...[
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add_business_outlined),
              label: const Text('Nueva sede'),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroMetricRow extends StatelessWidget {
  const _HeroMetricRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: AppTheme.textSecondary),
          ),
        ),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _ControlPanel extends StatelessWidget {
  const _ControlPanel({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceRaised,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: onPressed == null
            ? AppTheme.surface
            : AppTheme.surfaceInteractive,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.divider),
      ),
      child: IconButton(onPressed: onPressed, icon: Icon(icon)),
    );
  }
}

class _SiteCard extends StatelessWidget {
  const _SiteCard({
    required this.item,
    required this.imageHeight,
    required this.capacityText,
    required this.coordinatesText,
    required this.eventsCount,
    required this.qualityScore,
    required this.qualityLabel,
    this.onOpenMaps,
    this.onCall,
    this.onEmail,
    this.onCopyCoordinates,
    this.onEdit,
    this.onDelete,
  });

  final Map<String, dynamic> item;
  final double imageHeight;
  final String capacityText;
  final String? coordinatesText;
  final int eventsCount;
  final int qualityScore;
  final String qualityLabel;
  final VoidCallback? onOpenMaps;
  final VoidCallback? onCall;
  final VoidCallback? onEmail;
  final VoidCallback? onCopyCoordinates;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final name = item['name']?.toString().trim().isNotEmpty ?? false
        ? item['name'].toString().trim()
        : 'Sin nombre';
    final ubication = item['ubication']?.toString().trim().isNotEmpty ?? false
        ? item['ubication'].toString().trim()
        : 'Ubicacion sin registrar';
    final direction = item['direction']?.toString().trim().isNotEmpty ?? false
        ? item['direction'].toString().trim()
        : 'Direccion sin registrar';
    final phone = item['phone']?.toString().trim().isNotEmpty ?? false
        ? item['phone'].toString().trim()
        : 'Sin telefono';
    final email = item['email']?.toString().trim().isNotEmpty ?? false
        ? item['email'].toString().trim()
        : 'Sin email';
    final hasCoordinates = coordinatesText != null;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppTheme.divider),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 24,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SiteCardMedia(
            imageUrl: item['imageUrl']?.toString(),
            height: imageHeight,
            name: name,
            ubication: ubication,
            direction: direction,
            status: item['status']?.toString() ?? 'UNKNOWN',
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _SiteStatChip(
                      icon: Icons.groups_rounded,
                      label: 'Cap. $capacityText',
                    ),
                    _SiteStatChip(
                      icon: Icons.event_available_outlined,
                      label: eventsCount == 0
                          ? 'Sin eventos'
                          : '$eventsCount eventos',
                    ),
                    if (hasCoordinates)
                      const _SiteStatChip(
                        icon: Icons.my_location_outlined,
                        label: 'Geo lista',
                      ),
                    if (onOpenMaps != null)
                      const _SiteStatChip(
                        icon: Icons.map_outlined,
                        label: 'Maps',
                      ),
                    _SiteStatChip(
                      icon: Icons.verified_outlined,
                      label: '$qualityScore%',
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _SiteQualityStrip(score: qualityScore, label: qualityLabel),
                const SizedBox(height: 14),
                _SiteFactRow(
                  icon: Icons.route_outlined,
                  label: 'Direccion',
                  value: direction,
                ),
                const SizedBox(height: 10),
                _SiteFactRow(
                  icon: Icons.call_outlined,
                  label: 'Telefono',
                  value: phone,
                ),
                const SizedBox(height: 10),
                _SiteFactRow(
                  icon: Icons.alternate_email,
                  label: 'Email',
                  value: email,
                ),
                if (hasCoordinates) ...[
                  const SizedBox(height: 10),
                  _SiteFactRow(
                    icon: Icons.explore_outlined,
                    label: 'Coordenadas',
                    value: coordinatesText!,
                    monospaced: true,
                  ),
                ],
                const SizedBox(height: 14),
                _SiteEventsDetail(events: item['events']),
                if (onOpenMaps != null ||
                    onCall != null ||
                    onEmail != null ||
                    onCopyCoordinates != null ||
                    onEdit != null ||
                    onDelete != null) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      if (onOpenMaps != null)
                        FilledButton.icon(
                          onPressed: onOpenMaps,
                          icon: const Icon(Icons.map_outlined),
                          label: const Text('Abrir Maps'),
                        ),
                      if (onCall != null)
                        OutlinedButton.icon(
                          onPressed: onCall,
                          icon: const Icon(Icons.call_outlined),
                          label: const Text('Llamar'),
                        ),
                      if (onEmail != null)
                        OutlinedButton.icon(
                          onPressed: onEmail,
                          icon: const Icon(Icons.mail_outline_rounded),
                          label: const Text('Correo'),
                        ),
                      if (onCopyCoordinates != null)
                        OutlinedButton.icon(
                          onPressed: onCopyCoordinates,
                          icon: const Icon(Icons.content_copy_outlined),
                          label: const Text('Copiar geo'),
                        ),
                      if (onEdit != null)
                        OutlinedButton.icon(
                          onPressed: onEdit,
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Editar'),
                        ),
                      if (onDelete != null)
                        OutlinedButton.icon(
                          onPressed: onDelete,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.error,
                            side: BorderSide(
                              color: AppTheme.error.withValues(alpha: 0.24),
                            ),
                          ),
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Eliminar'),
                        ),
                    ],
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

class _SiteCardMedia extends StatelessWidget {
  const _SiteCardMedia({
    required this.imageUrl,
    required this.height,
    required this.name,
    required this.ubication,
    required this.direction,
    required this.status,
  });

  final String? imageUrl;
  final double height;
  final String name;
  final String ubication;
  final String direction;
  final String status;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _SiteImagePreview(
              imageUrl: imageUrl,
              height: height,
              borderRadius: BorderRadius.zero,
              emptyLabel: 'Sin portada de la sede',
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.12, 0.82, 1],
                  colors: [
                    Colors.black.withValues(alpha: 0.12),
                    Colors.black.withValues(alpha: 0.18),
                    Colors.black.withValues(alpha: 0.76),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 16,
              left: 16,
              right: 116,
              child: _OverlayTag(icon: Icons.place_outlined, label: ubication),
            ),
            Positioned(top: 16, right: 16, child: StatusBadge(value: status)),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontSize: 22,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    direction,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white70,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverlayTag extends StatelessWidget {
  const _OverlayTag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.32),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppTheme.brandPrimary),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SiteStatChip extends StatelessWidget {
  const _SiteStatChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceRaised,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppTheme.brandPrimary),
          const SizedBox(width: 8),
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

class _SiteQualityStrip extends StatelessWidget {
  const _SiteQualityStrip({required this.score, required this.label});

  final int score;
  final String label;

  @override
  Widget build(BuildContext context) {
    final clampedScore = score.clamp(0, 100);
    final progress = clampedScore / 100;
    final accent = switch (clampedScore) {
      >= 80 => AppTheme.success,
      >= 60 => AppTheme.brandPrimary,
      >= 40 => AppTheme.warning,
      _ => AppTheme.error,
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceRaised,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Calidad de la ficha',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
              Text(
                '$clampedScore%',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              minHeight: 8,
              value: progress,
              backgroundColor: AppTheme.surface,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
        ],
      ),
    );
  }
}

class _SiteFactRow extends StatelessWidget {
  const _SiteFactRow({
    required this.icon,
    required this.label,
    required this.value,
    this.monospaced = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool monospaced;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceRaised,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 36,
            width: 36,
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: AppTheme.brandPrimary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontFamily: monospaced ? 'monospace' : null,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SiteImagePreview extends StatelessWidget {
  const _SiteImagePreview({
    required this.imageUrl,
    required this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
    this.emptyLabel = 'Sin imagen de la sede',
  });

  final String? imageUrl;
  final double height;
  final BorderRadius borderRadius;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: Container(
        height: height,
        width: double.infinity,
        color: AppTheme.surfaceMuted,
        child: imageUrl == null || imageUrl!.isEmpty
            ? _ImagePlaceholder(
                icon: Icons.photo_library_outlined,
                message: emptyLabel,
              )
            : CachedNetworkImage(
                imageUrl: imageUrl!,
                fit: BoxFit.cover,
                placeholder: (_, _) => const _ImagePlaceholder(
                  icon: Icons.image_search_outlined,
                  message: 'Cargando portada...',
                ),
                errorWidget: (_, _, _) => const _ImagePlaceholder(
                  icon: Icons.broken_image_outlined,
                  message: 'No se pudo cargar la imagen',
                ),
              ),
      ),
    );
  }
}

class _SiteEventsDetail extends StatelessWidget {
  const _SiteEventsDetail({required this.events});

  final dynamic events;

  @override
  Widget build(BuildContext context) {
    final items = events is List
        ? (events as List).whereType<Map>().toList()
        : const <Map>[];

    if (items.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.surfaceRaised,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.divider),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 40,
              width: 40,
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.event_busy_outlined,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Agenda aun vacia',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Esta sede todavia no tiene eventos asociados en esta respuesta.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceRaised,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          leading: Container(
            height: 42,
            width: 42,
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.calendar_month_outlined,
              color: AppTheme.brandPrimary,
            ),
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  'Eventos vinculados',
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.brandPrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: AppTheme.brandPrimary.withValues(alpha: 0.24),
                  ),
                ),
                child: Text(
                  '${items.length}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppTheme.brandPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              items.length == 1
                  ? '1 evento registrado dentro de la sede'
                  : '${items.length} eventos registrados dentro de la sede',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          children: [
            for (var index = 0; index < items.length; index++) ...[
              _SiteEventRow(item: items[index]),
              if (index != items.length - 1) const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: AppTheme.imagePlaceholderGradient,
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white70, size: 30),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SiteEventRow extends StatelessWidget {
  const _SiteEventRow({required this.item});

  final Map item;

  @override
  Widget build(BuildContext context) {
    final name = item['name']?.toString() ?? '--';
    final type = item['type']?.toString() ?? '--';
    final status = item['status']?.toString() ?? 'PENDING';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 38,
            width: 38,
            decoration: BoxDecoration(
              color: AppTheme.surfaceRaised,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.music_note_outlined,
              size: 18,
              color: AppTheme.brandPrimary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tipo: $type',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          StatusBadge(value: status),
        ],
      ),
    );
  }
}

class _LoadingSiteCard extends StatelessWidget {
  const _LoadingSiteCard({required this.imageHeight});

  final double imageHeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: imageHeight,
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppTheme.surfaceRaised, AppTheme.surfaceInteractive],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                _LoadingLine(widthFactor: 0.46, height: 16),
                SizedBox(height: 10),
                _LoadingLine(widthFactor: 0.82),
                SizedBox(height: 10),
                _LoadingLine(widthFactor: 0.68),
                SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _LoadingChip(width: 90),
                    _LoadingChip(width: 112),
                    _LoadingChip(width: 78),
                  ],
                ),
                SizedBox(height: 16),
                _LoadingLine(widthFactor: 0.92, height: 54),
                SizedBox(height: 10),
                _LoadingLine(widthFactor: 0.92, height: 54),
                SizedBox(height: 10),
                _LoadingLine(widthFactor: 0.92, height: 54),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingLine extends StatelessWidget {
  const _LoadingLine({required this.widthFactor, this.height = 12});

  final double widthFactor;
  final double height;

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: AppTheme.surfaceRaised,
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}

class _LoadingChip extends StatelessWidget {
  const _LoadingChip({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      width: width,
      decoration: BoxDecoration(
        color: AppTheme.surfaceRaised,
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}
