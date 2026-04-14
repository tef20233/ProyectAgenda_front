import 'dart:ui';

import 'dart:math' as math;

import 'package:electiva_movil/core/session/session_controller.dart';
import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:electiva_movil/core/ui/empty_notifications_state.dart';
import 'package:electiva_movil/core/ui/not_found_state.dart';
import 'package:electiva_movil/core/ui/responsive_layout.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';
import 'package:electiva_movil/features/modules/presentation/surveys_page.dart';
import 'package:electiva_movil/features/modules/presentation/ticket_purchase_dialog.dart';
import 'package:electiva_movil/features/public/data/public_catalog_service.dart';
import 'package:electiva_movil/core/ui/premium_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class PublicDashboardPage extends StatefulWidget {
  const PublicDashboardPage({
    super.key,
    required this.publicCatalogService,
    required this.modulesService,
    required this.onOpenLogin,
    required this.onOpenRegister,
    this.sessionController,
    this.onLogout,
    this.autoLoad = true,
  });

  final PublicCatalogService publicCatalogService;
  final ModulesService modulesService;
  final Future<void> Function() onOpenLogin;
  final Future<void> Function() onOpenRegister;
  final SessionController? sessionController;
  final Future<void> Function()? onLogout;
  final bool autoLoad;

  bool get isAuthenticated => sessionController?.isAuthenticated == true;

  @override
  State<PublicDashboardPage> createState() => _PublicDashboardPageState();
}

class _PublicDashboardPageState extends State<PublicDashboardPage> {
  static const int _exploreTabIndex = 0;
  static const int _ticketsTabIndex = 1;
  static const int _favoritesTabIndex = 2;
  static const int _profileTabIndex = 3;
  static const int _notificationsTabIndex = 4;
  static const String _unknownLocationLabel = 'Ubicacion por confirmar';

  static const _filters = <_CategoryFilter>[
    _CategoryFilter(
      label: 'Musica',
      icon: Icons.music_note_outlined,
      keywords: ['musica', 'music', 'concierto', 'festival'],
    ),
    _CategoryFilter(
      label: 'Tecnologia',
      icon: Icons.memory_outlined,
      keywords: ['tecnologia', 'tech', 'software', 'ia', 'ai'],
    ),
    _CategoryFilter(
      label: 'Negocios',
      icon: Icons.work_outline,
      keywords: ['negocio', 'business', 'networking', 'startup'],
    ),
    _CategoryFilter(
      label: 'Deporte',
      icon: Icons.sports_soccer_outlined,
      keywords: ['deporte', 'sport', 'futbol', 'running'],
    ),
    _CategoryFilter(
      label: 'Cultura',
      icon: Icons.theater_comedy_outlined,
      keywords: ['cultura', 'cultural', 'teatro', 'museo'],
    ),
    _CategoryFilter(
      label: 'Gastronomia',
      icon: Icons.restaurant_menu_outlined,
      keywords: ['gastronomia', 'food', 'cocina', 'comida'],
    ),
    _CategoryFilter(
      label: 'Arte',
      icon: Icons.palette_outlined,
      keywords: ['arte', 'art', 'exhibicion'],
    ),
    _CategoryFilter(
      label: 'Academico',
      icon: Icons.school_outlined,
      keywords: ['academico', 'academica', 'curso', 'taller'],
    ),
  ];

  final DateFormat _dateFormat = DateFormat('d MMM, HH:mm', 'es');
  final NumberFormat _currencyFormat = NumberFormat.currency(
    locale: 'es_CO',
    symbol: r'$',
    decimalDigits: 0,
  );
  final TextEditingController _searchController = TextEditingController();
  late final PageController _featuredPageController;
  late final PageController _ticketWalletController;
  late final PageController _notificationPriorityController;
  final ScrollController _discoverScrollController = ScrollController();
  final ValueNotifier<double> _featuredPage = ValueNotifier<double>(0);
  final ValueNotifier<double> _ticketWalletPage = ValueNotifier<double>(0);
  final ValueNotifier<double> _notificationPriorityPage = ValueNotifier<double>(
    0,
  );

  int _currentIndex = 0;
  int _ticketTab = 0;
  _NotificationFilter _notificationFilter = _NotificationFilter.all;
  bool _loading = true;
  String _search = '';
  String? _selectedCategory;
  String? _error;
  bool _publicCatalogUnavailable = false;
  bool _catalogNotFound = false;
  bool _ticketCreateForbidden = false;
  bool _guestProfileRedirectInFlight = false;
  final Set<String> _expandedNotificationKeys = <String>{};
  final Set<String> _favoriteEventIds = <String>{};

  List<Map<String, dynamic>> _events = const [];
  List<Map<String, dynamic>> _sites = const [];
  List<Map<String, dynamic>> _tickets = const [];
  List<Map<String, dynamic>> _notifications = const [];
  int _activeLoadId = 0;
  int _activePrivateLoadId = 0;
  late String _sessionFingerprint;
  _DiscoverFeedMode _discoverFeedMode = _DiscoverFeedMode.popular;
  bool _privateDataLoadedForSession = false;
  bool _privateDataRefreshScheduled = false;

  bool get _canCreateTicket => _hasPermission('CREATE_TICKET');
  bool get _canReadTickets => _hasPermission('READ_TICKETS');
  bool get _canReadNotifications => _hasPermission('READ_NOTIFICATIONS');
  bool get _canUpdateNotifications => _hasPermission('UPDATE_NOTIFICATION');
  bool get _canCreateSurveys => _hasPermission('CREATE_SURVEY');
  bool get _canReadSurveys => _hasPermission('READ_SURVEYS');
  bool get _canRespondSurveys => _hasPermission('CREATE_SURVEY_RESPONSE');
  bool get _canReadSurveyResponses => _hasPermission('READ_SURVEY_RESPONSES');
  bool get _canAccessSurveysModule =>
      _canCreateSurveys ||
      _canReadSurveys ||
      _canRespondSurveys ||
      _canReadSurveyResponses;
  bool get _isEmailVerified => true; // Always allow, no email verification required

  String get _displayName => widget.isAuthenticated
      ? widget.sessionController?.displayName ?? 'Usuario'
      : 'Invitado';

  String get _email => widget.sessionController?.session?.email ?? '--';

  String get _displayFirstName {
    final parts = _displayName
        .split(' ')
        .where((part) => part.trim().isNotEmpty)
        .toList(growable: false);
    return parts.isEmpty ? _displayName : parts.first;
  }

  String get _favoriteStorageKey {
    final userId =
        widget.sessionController?.session?.userId?.toString() ?? 'guest';
    return 'carivent.favorite.events.$userId';
  }

  @override
  void initState() {
    super.initState();
    _featuredPageController = PageController(viewportFraction: 0.84);
    _ticketWalletController = PageController(viewportFraction: 0.86);
    _notificationPriorityController = PageController(viewportFraction: 0.88);
    _sessionFingerprint = _buildSessionFingerprint();
    widget.sessionController?.addListener(_handleSessionControllerChanged);
    _hydrateFavorites();
    if (widget.autoLoad) {
      _loadDashboardData();
    }
  }

  @override
  void didUpdateWidget(covariant PublicDashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sessionController != widget.sessionController) {
      oldWidget.sessionController?.removeListener(
        _handleSessionControllerChanged,
      );
      widget.sessionController?.addListener(_handleSessionControllerChanged);
    }

    final shouldForceReload =
        oldWidget.sessionController != widget.sessionController ||
        (!oldWidget.autoLoad && widget.autoLoad);
    if (widget.autoLoad) {
      _reloadForSessionChange(force: shouldForceReload);
    } else {
      _sessionFingerprint = _buildSessionFingerprint();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _featuredPageController.dispose();
    _ticketWalletController.dispose();
    _notificationPriorityController.dispose();
    _featuredPage.dispose();
    _ticketWalletPage.dispose();
    _notificationPriorityPage.dispose();
    _discoverScrollController.dispose();
    widget.sessionController?.removeListener(_handleSessionControllerChanged);
    super.dispose();
  }

  bool _hasPermission(String permission) {
    if (!widget.isAuthenticated) {
      return false;
    }
    return widget.sessionController?.hasPermission(permission) ?? false;
  }

  String _buildSessionFingerprint() {
    final controller = widget.sessionController;
    if (controller == null) {
      return 'guest';
    }
    final session = controller.session;
    final permissions = controller.permissions.toList()..sort();
    return [
      controller.isAuthenticated ? 'auth' : 'guest',
      session?.userId?.toString() ?? '--',
      session?.token ?? '--',
      permissions.join(','),
    ].join('|');
  }

  void _handleSessionControllerChanged() {
    _reloadForSessionChange();
  }

  void _reloadForSessionChange({bool force = false}) {
    final nextFingerprint = _buildSessionFingerprint();
    if (!force && nextFingerprint == _sessionFingerprint) {
      return;
    }
    _sessionFingerprint = nextFingerprint;
    _privateDataLoadedForSession = false;
    _privateDataRefreshScheduled = false;
    _notificationFilter = _NotificationFilter.all;
    _expandedNotificationKeys.clear();
    _notificationPriorityPage.value = 0;
    _hydrateFavorites();
    if (!widget.autoLoad || !mounted) {
      return;
    }
    _loadDashboardData();
  }

  Future<void> _hydrateFavorites() async {
    if (!widget.isAuthenticated) {
      if (!mounted || _favoriteEventIds.isEmpty) {
        return;
      }
      setState(() {
        _favoriteEventIds.clear();
      });
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList(_favoriteStorageKey) ?? const <String>[];
    if (!mounted) {
      return;
    }
    setState(() {
      _favoriteEventIds
        ..clear()
        ..addAll(stored);
    });
  }

  Future<void> _persistFavorites() async {
    if (!widget.isAuthenticated) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final values = _favoriteEventIds.toList()..sort();
    await prefs.setStringList(_favoriteStorageKey, values);
  }

  String? _eventFavoriteKey(Map<String, dynamic> event) {
    final id = _asInt(event['id']);
    if (id != null) {
      return 'event:$id';
    }
    final name = event['name']?.toString().trim();
    if (name == null || name.isEmpty) {
      return null;
    }
    return 'event:${name.toLowerCase()}';
  }

  bool _isFavoriteEvent(Map<String, dynamic> event) {
    final key = _eventFavoriteKey(event);
    return key != null && _favoriteEventIds.contains(key);
  }

  Future<void> _toggleFavoriteEvent(Map<String, dynamic> event) async {
    if (!widget.isAuthenticated) {
      await _onFavoriteProtectedAction();
      return;
    }

    final key = _eventFavoriteKey(event);
    if (key == null) {
      return;
    }

    final added = !_favoriteEventIds.contains(key);
    setState(() {
      if (added) {
        _favoriteEventIds.add(key);
      } else {
        _favoriteEventIds.remove(key);
      }
    });
    await _persistFavorites();
    if (!mounted) {
      return;
    }
    _showSnack(
      added
          ? 'Evento guardado en favoritos.'
          : 'Evento eliminado de favoritos.',
    );
  }

  Future<void> _loadDashboardData() async {
    final loadId = ++_activeLoadId;
    setState(() {
      _loading = true;
      _error = null;
      _catalogNotFound = false;
    });

    try {
      await Future.wait<void>([
        _loadPublicCatalogData(loadId),
        _loadPrivateData(loadId),
      ]);
    } catch (error) {
      if (!mounted || loadId != _activeLoadId) {
        return;
      }
      setState(() {
        _error = _resolveCatalogError(error);
        _catalogNotFound = ApiException.isNotFound(error);
      });
    } finally {
      if (mounted && loadId == _activeLoadId) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadPublicCatalogData(int loadId) async {
    try {
      final responses = await Future.wait<PagedResult>([
        widget.publicCatalogService.getEvents(
          all: true,
          limit: 50,
          allowProtectedFallback: widget.isAuthenticated,
        ),
        widget.publicCatalogService.getSites(
          all: true,
          limit: 20,
          allowProtectedFallback: widget.isAuthenticated,
        ),
      ]);

      if (!mounted || loadId != _activeLoadId) {
        return;
      }

      setState(() {
        _events = responses[0].items;
        _sites = responses[1].items;
        _publicCatalogUnavailable = false;
        _catalogNotFound = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted || loadId != _activeLoadId) {
        return;
      }
      final isPublicCatalogUnavailable = _isPublicCatalogUnavailable(error);
      setState(() {
        _error = isPublicCatalogUnavailable
            ? null
            : _resolveCatalogError(error);
        _publicCatalogUnavailable = isPublicCatalogUnavailable;
        _catalogNotFound = ApiException.isNotFound(error);
        _events = const [];
        _sites = const [];
      });
    }
  }

  Future<void> _loadPrivateData(int loadId) async {
    if (!widget.isAuthenticated) {
      if (!mounted || loadId != _activeLoadId) {
        return;
      }
      setState(() {
        _tickets = const [];
        _notifications = const [];
        _privateDataLoadedForSession = false;
      });
      return;
    }

    final ticketRequest = _canReadTickets
        ? widget.modulesService.getTickets(all: true, limit: 30)
        : null;
    final notificationsRequest = _canReadNotifications
        ? widget.modulesService.getNotifications(all: true, limit: 40)
        : null;

    final ticketResult = ticketRequest == null
        ? null
        : await _safePagedRequest(ticketRequest);
    final notificationsResult = notificationsRequest == null
        ? null
        : await _safePagedRequest(notificationsRequest);

    if (!mounted || loadId != _activeLoadId) {
      return;
    }

    final hasSuccessfulPrivateLoad =
        ticketResult != null ||
        notificationsResult != null ||
        (!_canReadTickets && !_canReadNotifications);

    setState(() {
      if (_canReadTickets) {
        _tickets = ticketResult?.items ?? const [];
      } else {
        _tickets = const [];
      }
      if (_canReadNotifications) {
        _notifications = notificationsResult?.items ?? const [];
      } else {
        _notifications = const [];
      }
      _privateDataLoadedForSession = hasSuccessfulPrivateLoad;
      _privateDataRefreshScheduled = false;
    });
  }

  Future<void> _refreshPrivateData({bool showLoading = true}) async {
    if (!widget.isAuthenticated) {
      return;
    }

    final loadId = ++_activePrivateLoadId;
    if (showLoading && mounted) {
      setState(() {
        _loading = true;
      });
    }

    final ticketRequest = _canReadTickets
        ? widget.modulesService.getTickets(all: true, limit: 30)
        : null;
    final notificationsRequest = _canReadNotifications
        ? widget.modulesService.getNotifications(all: true, limit: 40)
        : null;

    try {
      final ticketResult = ticketRequest == null
          ? null
          : await _safePagedRequest(ticketRequest);
      final notificationsResult = notificationsRequest == null
          ? null
          : await _safePagedRequest(notificationsRequest);

      if (!mounted || loadId != _activePrivateLoadId) {
        return;
      }

      final hasSuccessfulPrivateLoad =
          ticketResult != null ||
          notificationsResult != null ||
          (!_canReadTickets && !_canReadNotifications);

      setState(() {
        if (_canReadTickets) {
          _tickets = ticketResult?.items ?? const [];
        } else {
          _tickets = const [];
        }
        if (_canReadNotifications) {
          _notifications = notificationsResult?.items ?? const [];
        } else {
          _notifications = const [];
        }
        _privateDataLoadedForSession = hasSuccessfulPrivateLoad;
        _privateDataRefreshScheduled = false;
      });
    } finally {
      if (showLoading && mounted && loadId == _activePrivateLoadId) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<PagedResult?> _safePagedRequest(Future<PagedResult> request) async {
    try {
      return await request;
    } catch (_) {
      return null;
    }
  }

  void _ensurePrivateDataVisible() {
    if (!widget.isAuthenticated ||
        !_canReadTickets ||
        _loading ||
        _privateDataLoadedForSession ||
        _privateDataRefreshScheduled) {
      return;
    }

    _privateDataRefreshScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _refreshPrivateData();
    });
  }

  DateTime? _parseDate(dynamic raw) {
    if (raw is String) {
      return DateTime.tryParse(raw)?.toLocal();
    }
    return null;
  }

  int? _asInt(dynamic raw) {
    if (raw is int) {
      return raw;
    }
    if (raw is num) {
      return raw.toInt();
    }
    if (raw is String) {
      return int.tryParse(raw);
    }
    return null;
  }

  double? _asDouble(dynamic raw) {
    if (raw is double) {
      return raw;
    }
    if (raw is num) {
      return raw.toDouble();
    }
    if (raw is String) {
      return double.tryParse(raw);
    }
    return null;
  }

  double? _eventUnitPrice(Map<String, dynamic> event) {
    return _asDouble(event['ticketPrice']) ??
        _asDouble(event['price']) ??
        _asDouble(event['amount']);
  }

  String? _normalizedDisplayText(dynamic value) {
    final raw = value?.toString().trim();
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return raw
        .replaceAll(RegExp(r'\s*,\s*'), ', ')
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  String _capitalizeWord(String value) {
    if (value.isEmpty) {
      return value;
    }
    if (RegExp(r'^\d+$').hasMatch(value)) {
      return value;
    }
    final lower = value.toLowerCase();
    return '${lower[0].toUpperCase()}${lower.substring(1)}';
  }

  String? _normalizedCityLabel(dynamic value) {
    final normalized = _normalizedDisplayText(value);
    if (normalized == null) {
      return null;
    }
    return normalized.split(' ').map(_capitalizeWord).join(' ');
  }

  String _formatCurrency(double? value) {
    if (value == null || value <= 0) {
      return 'Gratis';
    }
    return _currencyFormat.format(value);
  }

  String _eventSiteName(Map<String, dynamic> event) {
    final site = event['site'];
    if (site is Map) {
      final name = site['name']?.toString().trim();
      if (name != null && name.isNotEmpty) {
        return name;
      }
    }
    return '--';
  }

  String _eventLocation(Map<String, dynamic> event) {
    final site = event['site'];
    if (site is! Map) {
      return _unknownLocationLabel;
    }

    final city = _normalizedCityLabel(site['city'] ?? site['ubication']);
    final address = _normalizedDisplayText(
      site['address'] ?? site['direction'],
    );
    final parts = [
      if (city != null && city.isNotEmpty) city,
      if (address != null && address.isNotEmpty) address,
    ];
    return parts.isEmpty ? _unknownLocationLabel : parts.join(' | ');
  }

  String _eventCity(Map<String, dynamic> event) {
    final site = event['site'];
    if (site is! Map) {
      return _unknownLocationLabel;
    }
    final city = _normalizedCityLabel(site['city'] ?? site['ubication']);
    if (city == null || city.isEmpty) {
      return _unknownLocationLabel;
    }
    return city;
  }

  String? _eventImageUrl(Map<String, dynamic> event) {
    const candidates = [
      'imageUrl',
      'image',
      'coverUrl',
      'bannerUrl',
      'posterUrl',
      'thumbnailUrl',
      'photoUrl',
    ];
    for (final key in candidates) {
      final value = event[key]?.toString().trim();
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }
    return null;
  }

  List<Color> _eventPalette(Map<String, dynamic> event) {
    const palettes = [
      [
        AppTheme.brandGradientEnd,
        AppTheme.brandLavender,
        _FestivalPalette.plum,
      ],
      [
        AppTheme.brandPrimary,
        AppTheme.brandGradientEnd,
        AppTheme.brandLavender,
      ],
      [_FestivalPalette.blue, _FestivalPalette.plum, AppTheme.brandLavender],
      [AppTheme.brandGradientEnd, AppTheme.accentSky, AppTheme.accentViolet],
    ];
    final seed = (_asInt(event['id']) ?? (event['name'] ?? '').hashCode).abs();
    return palettes[seed % palettes.length];
  }

  String _eventDescription(Map<String, dynamic> event) {
    final description = event['description']?.toString().trim();
    if (description == null || description.isEmpty) {
      return 'Este evento aun no tiene una descripcion publicada.';
    }
    return description;
  }

  String _eventHeroTag(
    Map<String, dynamic> event, {
    String surface = 'default',
  }) {
    final id = _asInt(event['id']);
    if (id != null) {
      return 'event-hero-$surface-$id';
    }
    return 'event-hero-$surface-${(event['name'] ?? '').toString().toLowerCase()}';
  }

  String _eventOrganizerLabel(Map<String, dynamic> event) {
    const keys = ['organizerName', 'organizer', 'host', 'createdByName'];
    for (final key in keys) {
      final value = event[key]?.toString().trim();
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }
    return 'Curado por Carivent';
  }

  List<Map<String, dynamic>> _relatedEventsFor(Map<String, dynamic> event) {
    final currentId = _asInt(event['id']);
    final currentType = (event['type'] ?? '').toString().trim().toLowerCase();
    final currentCity = _eventCity(event).toLowerCase();
    final sorted = [..._events];
    sorted.removeWhere((item) => _asInt(item['id']) == currentId);
    sorted.sort((a, b) {
      int score(Map<String, dynamic> item) {
        var value = 0;
        if ((item['type'] ?? '').toString().trim().toLowerCase() ==
            currentType) {
          value += 4;
        }
        if (_eventCity(item).toLowerCase() == currentCity) {
          value += 3;
        }
        value += _discoverPopularityScore(item).round();
        return value;
      }

      return score(b).compareTo(score(a));
    });
    return sorted.take(6).toList(growable: false);
  }

  String _siteName(Map<String, dynamic> site) {
    final name = site['name']?.toString().trim();
    return name == null || name.isEmpty ? '--' : name;
  }

  String _siteCity(Map<String, dynamic> site) {
    final city = _normalizedCityLabel(site['city'] ?? site['ubication']);
    return city == null || city.isEmpty ? _unknownLocationLabel : city;
  }

  String _siteAddress(Map<String, dynamic> site) {
    final address = _normalizedDisplayText(
      site['address'] ?? site['direction'],
    );
    return address == null || address.isEmpty ? '--' : address;
  }

  int? _siteCapacity(Map<String, dynamic> site) {
    return _asInt(site['capacity'] ?? site['maxCapacity'] ?? site['aforo']);
  }

  String _siteStatus(Map<String, dynamic> site) {
    final status = site['status']?.toString().trim().toUpperCase();
    return status == null || status.isEmpty ? 'ACTIVE' : status;
  }

  String? _siteImageUrl(Map<String, dynamic> site) {
    const candidates = [
      'imageUrl',
      'image',
      'photoUrl',
      'coverUrl',
      'thumbnailUrl',
      'photo',
    ];
    for (final key in candidates) {
      final value = site[key]?.toString().trim();
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }
    return null;
  }

  String? _siteDisplayImageUrl(Map<String, dynamic> site) {
    final directImage = _siteImageUrl(site);
    if (directImage != null && directImage.isNotEmpty) {
      return directImage;
    }

    final embeddedEvents = site['events'];
    if (embeddedEvents is List) {
      for (final raw in embeddedEvents) {
        if (raw is! Map) {
          continue;
        }
        final event = raw.map((key, value) => MapEntry(key.toString(), value));
        final imageUrl = _eventImageUrl(event);
        if (imageUrl != null && imageUrl.isNotEmpty) {
          return imageUrl;
        }
      }
    }

    final siteId = _asInt(site['id']);
    if (siteId == null) {
      return null;
    }

    for (final event in _events) {
      if (_asInt(event['siteId']) != siteId &&
          _asInt((event['site'] as Map?)?['id']) != siteId) {
        continue;
      }

      final imageUrl = _eventImageUrl(event);
      if (imageUrl != null && imageUrl.isNotEmpty) {
        return imageUrl;
      }
    }

    return null;
  }

  double? _siteLatitude(Map<String, dynamic> site) {
    return _asDouble(site['latitude']);
  }

  double? _siteLongitude(Map<String, dynamic> site) {
    return _asDouble(site['longitude']);
  }

  String? _siteMapsUrl(Map<String, dynamic> site) {
    const candidates = [
      'mapsUrl',
      'mapUrl',
      'googleMapsUrl',
      'mapsLink',
      'googleMapsLink',
    ];
    for (final key in candidates) {
      final value = site[key]?.toString().trim();
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }
    return null;
  }

  Map<String, dynamic>? _eventSite(Map<String, dynamic> event) {
    final site = event['site'];
    if (site is Map<String, dynamic>) {
      return site;
    }
    if (site is Map) {
      return site.map((key, value) => MapEntry(key.toString(), value));
    }
    return null;
  }

  Future<void> _openExternalMapUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('El enlace de Maps no es valido.')),
        );
      }
      return;
    }

    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No fue posible abrir Google Maps.')),
      );
    }
  }

  List<Color> _sitePalette(Map<String, dynamic> site) {
    const palettes = <List<Color>>[
      [AppTheme.accentIndigo, AppTheme.brandPrimary, AppTheme.accentViolet],
      [
        AppTheme.surfaceMuted,
        AppTheme.accentDeepViolet,
        AppTheme.brandGradientEnd,
      ],
      [AppTheme.accentIndigo, AppTheme.accentSky, AppTheme.accentTeal],
      [
        AppTheme.surfaceInteractive,
        AppTheme.brandPrimary,
        AppTheme.brandGradientEnd,
      ],
    ];
    final seed = (_asInt(site['id']) ?? _siteName(site).hashCode).abs();
    return palettes[seed % palettes.length];
  }

  int _siteVisibleEventsCount(Map<String, dynamic> site) {
    final siteId = _asInt(site['id']);
    if (siteId == null) {
      return 0;
    }
    return _events.where((event) {
      if (_asInt(event['siteId']) == siteId) {
        return true;
      }
      final eventSite = event['site'];
      if (eventSite is Map) {
        return _asInt(eventSite['id']) == siteId;
      }
      return false;
    }).length;
  }

  String _resolveCatalogError(Object error) {
    if (error is ApiException) {
      if (error.statusCode == 404) {
        return 'El backend no expone endpoints publicos. Crea /public/events y /public/sites.';
      }
      if (!widget.isAuthenticated &&
          (error.statusCode == 401 || error.statusCode == 403)) {
        return 'El catalogo publico requiere endpoints sin token. Solicita /public/events y /public/sites.';
      }
      return error.toString();
    }
    return error.toString();
  }

  bool _isPublicCatalogUnavailable(Object error) {
    if (widget.isAuthenticated || error is! ApiException) {
      return false;
    }
    return error.statusCode == 404 ||
        error.statusCode == 401 ||
        error.statusCode == 403;
  }

  String _formatDate(dynamic raw) {
    final date = _parseDate(raw);
    if (date == null) {
      return '--';
    }
    return _dateFormat.format(date);
  }

  String _notificationIdentity(Map<String, dynamic> item) {
    final id = _asInt(item['id']);
    if (id != null) {
      return 'notification-$id';
    }
    return [
      item['title'] ?? '--',
      item['message'] ?? '--',
      item['createdAt'] ?? item['updatedAt'] ?? '--',
    ].join('|');
  }

  DateTime? _notificationDate(Map<String, dynamic> item) {
    return _parseDate(item['createdAt']) ??
        _parseDate(item['updatedAt']) ??
        _parseDate(item['date']) ??
        _parseDate(item['timestamp']);
  }

  String _notificationTitle(Map<String, dynamic> item) {
    final title = item['title']?.toString().trim();
    if (title != null && title.isNotEmpty) {
      return title;
    }
    return 'Notificacion';
  }

  String _notificationMessage(Map<String, dynamic> item) {
    final message = item['message']?.toString().trim();
    if (message != null && message.isNotEmpty) {
      return message;
    }
    return 'No hay mas detalle disponible para esta alerta.';
  }

  String _notificationRelativeTime(Map<String, dynamic> item) {
    final date = _notificationDate(item);
    if (date == null) {
      return 'Sin fecha';
    }
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inMinutes < 1) {
      return 'Ahora';
    }
    if (diff.inMinutes < 60) {
      return 'Hace ${diff.inMinutes} min';
    }
    final sameDay =
        date.year == now.year && date.month == now.month && date.day == now.day;
    if (sameDay) {
      return 'Hace ${diff.inHours} h';
    }
    final yesterday = now.subtract(const Duration(days: 1));
    final wasYesterday =
        date.year == yesterday.year &&
        date.month == yesterday.month &&
        date.day == yesterday.day;
    final hourFormat = DateFormat('h:mm a', 'es');
    if (wasYesterday) {
      return 'Ayer, ${hourFormat.format(date).toLowerCase()}';
    }
    if (diff.inDays < 7) {
      return DateFormat('EEE, h:mm a', 'es').format(date);
    }
    return _dateFormat.format(date);
  }

  String _notificationSectionLabel(Map<String, dynamic> item) {
    final date = _notificationDate(item);
    if (date == null) {
      return 'Anteriores';
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;
    if (diff <= 0) {
      return 'Hoy';
    }
    if (diff == 1) {
      return 'Ayer';
    }
    if (diff < 7) {
      return 'Esta semana';
    }
    return 'Anteriores';
  }

  _NotificationKind _notificationKind(Map<String, dynamic> item) {
    final haystack = [
      item['title']?.toString() ?? '',
      item['message']?.toString() ?? '',
      item['status']?.toString() ?? '',
    ].join(' ').toLowerCase();

    bool containsAny(List<String> values) =>
        values.any((value) => haystack.contains(value));

    if (containsAny([
      'compra',
      'pago',
      'payment',
      'transaccion',
      'cobro',
      'pendiente',
      'receipt',
    ])) {
      return _NotificationKind.purchase;
    }
    if (containsAny([
      'ticket',
      'boleta',
      'entrada',
      'qr',
      'acceso',
      'asistencia',
    ])) {
      return _NotificationKind.ticket;
    }
    if (containsAny([
      'recordatorio',
      'empieza',
      'hoy',
      'faltan',
      'pronto',
      'reminder',
    ])) {
      return _NotificationKind.reminder;
    }
    if (containsAny([
      'evento',
      'horario',
      'cambio',
      'reprogram',
      'site',
      'lugar',
      'venue',
      'cancelado',
    ])) {
      return _NotificationKind.event;
    }
    return _NotificationKind.general;
  }

  _NotificationVisuals _notificationVisuals(Map<String, dynamic> item) {
    return switch (_notificationKind(item)) {
      _NotificationKind.purchase => const _NotificationVisuals(
        label: 'Compras',
        actionLabel: 'Ver compra',
        icon: Icons.receipt_long_outlined,
        accent: Color(0xFFF59E0B),
        gradient: [Color(0xCC7C3AED), Color(0xCCEA580C)],
      ),
      _NotificationKind.ticket => const _NotificationVisuals(
        label: 'Tickets',
        actionLabel: 'Ver ticket',
        icon: Icons.confirmation_num_outlined,
        accent: Color(0xFF60A5FA),
        gradient: [Color(0xCC2563EB), Color(0xCC8B5CF6)],
      ),
      _NotificationKind.event => const _NotificationVisuals(
        label: 'Eventos',
        actionLabel: 'Ver evento',
        icon: Icons.calendar_month_outlined,
        accent: Color(0xFFEC4899),
        gradient: [Color(0xCC7C3AED), Color(0xCCEC4899)],
      ),
      _NotificationKind.reminder => const _NotificationVisuals(
        label: 'Recordatorio',
        actionLabel: 'Abrir evento',
        icon: Icons.notifications_active_outlined,
        accent: Color(0xFF22D3EE),
        gradient: [Color(0xCC0891B2), Color(0xCC6366F1)],
      ),
      _NotificationKind.general => const _NotificationVisuals(
        label: 'Actualizacion',
        actionLabel: 'Revisar',
        icon: Icons.info_outline_rounded,
        accent: Color(0xFFA78BFA),
        gradient: [Color(0xCC334155), Color(0xCC6366F1)],
      ),
    };
  }

  bool _matchesNotificationFilter(Map<String, dynamic> item) {
    return switch (_notificationFilter) {
      _NotificationFilter.all => true,
      _NotificationFilter.unread => _isUnread(item),
      _NotificationFilter.purchases =>
        _notificationKind(item) == _NotificationKind.purchase,
      _NotificationFilter.tickets =>
        _notificationKind(item) == _NotificationKind.ticket,
      _NotificationFilter.events =>
        _notificationKind(item) == _NotificationKind.event ||
            _notificationKind(item) == _NotificationKind.reminder,
    };
  }

  List<Map<String, dynamic>> _sortNotificationsByDate(
    Iterable<Map<String, dynamic>> notifications,
  ) {
    final sorted = notifications.toList();
    sorted.sort((a, b) {
      final dateA =
          _notificationDate(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
      final dateB =
          _notificationDate(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
      return dateB.compareTo(dateA);
    });
    return sorted;
  }

  double _notificationPriorityScore(Map<String, dynamic> item) {
    final haystack = [
      _notificationTitle(item),
      _notificationMessage(item),
      item['status']?.toString() ?? '',
    ].join(' ').toLowerCase();

    var score = _isUnread(item) ? 26.0 : 8.0;
    switch (_notificationKind(item)) {
      case _NotificationKind.purchase:
        score += 20;
      case _NotificationKind.ticket:
        score += 17;
      case _NotificationKind.event:
        score += 15;
      case _NotificationKind.reminder:
        score += 14;
      case _NotificationKind.general:
        score += 10;
    }
    if (haystack.contains('pendiente') || haystack.contains('pending')) {
      score += 12;
    }
    if (haystack.contains('confirmado') || haystack.contains('confirmed')) {
      score += 7;
    }
    if (haystack.contains('hoy') || haystack.contains('cambio')) {
      score += 8;
    }
    final date = _notificationDate(item);
    if (date != null) {
      final diff = DateTime.now().difference(date);
      if (diff.inHours < 6) {
        score += 9;
      } else if (diff.inDays > 7) {
        score -= 6;
      }
    }
    return score;
  }

  List<Map<String, dynamic>> _priorityNotifications(
    List<Map<String, dynamic>> notifications,
  ) {
    if (notifications.isEmpty) {
      return const [];
    }
    final sorted = [...notifications];
    sorted.sort((a, b) {
      final scoreCompare = _notificationPriorityScore(
        b,
      ).compareTo(_notificationPriorityScore(a));
      if (scoreCompare != 0) {
        return scoreCompare;
      }
      final dateA =
          _notificationDate(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
      final dateB =
          _notificationDate(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
      return dateB.compareTo(dateA);
    });
    final urgent = sorted.where(
      (item) => _notificationPriorityScore(item) >= 30,
    );
    final source = urgent.isEmpty ? sorted : urgent.toList();
    return source.take(4).toList();
  }

  bool _isNotificationExpanded(Map<String, dynamic> item) {
    return _expandedNotificationKeys.contains(_notificationIdentity(item));
  }

  void _toggleNotificationExpanded(Map<String, dynamic> item) {
    final key = _notificationIdentity(item);
    setState(() {
      if (_expandedNotificationKeys.contains(key)) {
        _expandedNotificationKeys.remove(key);
      } else {
        _expandedNotificationKeys.add(key);
      }
    });
  }

  void _setNotificationFilter(_NotificationFilter filter) {
    if (_notificationFilter == filter) {
      return;
    }
    setState(() {
      _notificationFilter = filter;
      _notificationPriorityPage.value = 0;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_notificationPriorityController.hasClients) {
        _notificationPriorityController.jumpToPage(0);
      }
    });
  }

  Future<void> _handleNotificationPrimaryAction(
    Map<String, dynamic> item,
  ) async {
    switch (_notificationKind(item)) {
      case _NotificationKind.purchase:
      case _NotificationKind.ticket:
        _onDestinationSelected(_ticketsTabIndex);
      case _NotificationKind.event:
      case _NotificationKind.reminder:
        _onDestinationSelected(_exploreTabIndex);
      case _NotificationKind.general:
        if (_isUnread(item) && _canUpdateNotifications) {
          await _markAsRead(item);
        } else {
          _toggleNotificationExpanded(item);
        }
    }
  }

  bool _matchesCategory(Map<String, dynamic> event) {
    if (_selectedCategory == null) {
      return true;
    }

    final filter = _filters.firstWhere(
      (entry) => entry.label == _selectedCategory,
      orElse: () => const _CategoryFilter(
        label: '',
        icon: Icons.circle_outlined,
        keywords: <String>[],
      ),
    );

    if (filter.keywords.isEmpty) {
      return true;
    }

    final values = <String>[
      event['name']?.toString() ?? '',
      event['description']?.toString() ?? '',
      event['type']?.toString() ?? '',
      (event['site'] as Map?)?['name']?.toString() ?? '',
    ].join(' ').toLowerCase();

    return filter.keywords.any((keyword) => values.contains(keyword));
  }

  List<Map<String, dynamic>> _filteredEvents() {
    final query = _search.trim().toLowerCase();
    final events = _events.where((event) {
      final fields = [
        event['name']?.toString() ?? '',
        event['description']?.toString() ?? '',
        event['type']?.toString() ?? '',
        event['status']?.toString() ?? '',
        (event['site'] as Map?)?['name']?.toString() ?? '',
      ];
      final matchesQuery =
          query.isEmpty ||
          fields.any((value) => value.toLowerCase().contains(query));
      return matchesQuery && _matchesCategory(event);
    }).toList();

    events.sort((a, b) {
      final aDate =
          _parseDate(a['startTime']) ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate =
          _parseDate(b['startTime']) ?? DateTime.fromMillisecondsSinceEpoch(0);
      return aDate.compareTo(bDate);
    });
    return events;
  }

  bool _isSameDay(DateTime left, DateTime right) {
    return left.year == right.year &&
        left.month == right.month &&
        left.day == right.day;
  }

  double _discoverPopularityScore(Map<String, dynamic> event) {
    final now = DateTime.now();
    final start = _parseDate(event['startTime']);
    final hoursDistance = start == null
        ? 999.0
        : (start.difference(now).inHours).abs().toDouble();
    final status = (event['status'] ?? '').toString().toUpperCase();
    final type = (event['type'] ?? '').toString().toUpperCase();
    final price = _eventUnitPrice(event) ?? 0;

    return (140 - hoursDistance.clamp(0, 140)) +
        (status.contains('PUBLIC') ? 18 : 0) +
        (type.isNotEmpty ? 8 : 0) +
        (price <= 0 ? 6 : 3);
  }

  List<Map<String, dynamic>> _eventsForDiscoverFeed(
    List<Map<String, dynamic>> events,
  ) {
    final now = DateTime.now();
    switch (_discoverFeedMode) {
      case _DiscoverFeedMode.popular:
        final sorted = [...events];
        sorted.sort(
          (a, b) => _discoverPopularityScore(
            b,
          ).compareTo(_discoverPopularityScore(a)),
        );
        return sorted;
      case _DiscoverFeedMode.today:
        final sameDay = events.where((event) {
          final start = _parseDate(event['startTime']);
          return start != null && _isSameDay(start, now);
        }).toList();
        return sameDay.isEmpty ? events : sameDay;
      case _DiscoverFeedMode.upcoming:
        final upcoming = events.where((event) {
          final start = _parseDate(event['startTime']);
          return start == null ||
              !start.isBefore(now.subtract(const Duration(hours: 2)));
        }).toList();
        return upcoming.isEmpty ? events : upcoming;
      case _DiscoverFeedMode.recent:
        final sorted = [...events];
        sorted.sort((a, b) {
          final left = _asInt(a['id']) ?? 0;
          final right = _asInt(b['id']) ?? 0;
          return right.compareTo(left);
        });
        return sorted;
    }
  }

  List<Map<String, dynamic>> _favoriteEvents(
    List<Map<String, dynamic>> events,
  ) {
    return events.where(_isFavoriteEvent).toList(growable: false);
  }

  List<Map<String, dynamic>> _homeTrendingEvents(
    List<Map<String, dynamic>> events,
  ) {
    final sorted = [...events];
    sorted.sort(
      (a, b) =>
          _discoverPopularityScore(b).compareTo(_discoverPopularityScore(a)),
    );
    return sorted.take(10).toList(growable: false);
  }

  List<Map<String, dynamic>> _homeUpcomingEvents(
    List<Map<String, dynamic>> events,
  ) {
    final sorted = [...events];
    sorted.sort((a, b) {
      final left =
          _parseDate(a['startTime']) ?? DateTime.fromMillisecondsSinceEpoch(0);
      final right =
          _parseDate(b['startTime']) ?? DateTime.fromMillisecondsSinceEpoch(0);
      return left.compareTo(right);
    });
    return sorted.take(8).toList(growable: false);
  }

  Future<void> _openDiscoverFilters() async {
    var pendingCategory = _selectedCategory;
    var pendingMode = _discoverFeedMode;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 24, 14, 14),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xE6171F33),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ajustar descubrimiento',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Refina categorias y ritmo de exploracion.',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: const Color(0xFF94A3B8)),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Modo',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _DiscoverFeedMode.values.map((mode) {
                              return _DiscoverFilterChip(
                                label: mode.label,
                                active: pendingMode == mode,
                                onTap: () {
                                  setModalState(() {
                                    pendingMode = mode;
                                  });
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Categorias',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _DiscoverFilterChip(
                                label: 'Todas',
                                active: pendingCategory == null,
                                onTap: () {
                                  setModalState(() {
                                    pendingCategory = null;
                                  });
                                },
                              ),
                              for (final filter in _filters)
                                _DiscoverFilterChip(
                                  label: filter.label,
                                  icon: filter.icon,
                                  active: pendingCategory == filter.label,
                                  onTap: () {
                                    setModalState(() {
                                      pendingCategory = filter.label;
                                    });
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () {
                                    setState(() {
                                      _selectedCategory = null;
                                      _discoverFeedMode =
                                          _DiscoverFeedMode.popular;
                                    });
                                    Navigator.of(sheetContext).pop();
                                  },
                                  child: const Text('Limpiar'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton(
                                  onPressed: () {
                                    setState(() {
                                      _selectedCategory = pendingCategory;
                                      _discoverFeedMode = pendingMode;
                                    });
                                    Navigator.of(sheetContext).pop();
                                  },
                                  child: const Text('Aplicar'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _jumpDiscoverTo(double offset) async {
    if (!_discoverScrollController.hasClients) {
      return;
    }
    await _discoverScrollController.animateTo(
      offset,
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
    );
  }

  bool _isUnread(Map<String, dynamic> item) {
    final value = item['isRead'];
    if (value is bool) {
      return !value;
    }
    final status = (item['status'] ?? '').toString().toUpperCase();
    if (status.contains('UNREAD') || status.contains('PENDING')) {
      return true;
    }
    return item['readAt'] == null;
  }

  _TicketStatus _ticketStatus(Map<String, dynamic> item) {
    final status = (item['status'] ?? '').toString().toUpperCase();
    if (status == 'AVAILABLE') {
      return _TicketStatus.active;
    }
    if (item['validated'] == true ||
        status == 'VALIDATED' ||
        status.contains('USED')) {
      return _TicketStatus.used;
    }
    if (status.contains('EXPIRED') ||
        status.contains('CANCEL') ||
        status.contains('FAILED') ||
        status.contains('REFUND')) {
      return _TicketStatus.expired;
    }
    return _TicketStatus.active;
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

  bool _blocksNewPurchase(Map<String, dynamic> ticket) {
    final status = (ticket['status'] ?? '').toString().toUpperCase();
    return !(status.contains('CANCEL') ||
        status.contains('FAILED') ||
        status.contains('REFUND') ||
        status.contains('EXPIRED'));
  }

  int? _ticketEventId(Map<String, dynamic> ticket) {
    final direct = _asInt(ticket['eventId']);
    if (direct != null) {
      return direct;
    }
    final event = ticket['event'];
    if (event is Map) {
      return _asInt(event['id']);
    }
    return null;
  }

  bool _hasTicketForEvent(int eventId) {
    for (final ticket in _tickets) {
      if (_ticketEventId(ticket) == eventId && _blocksNewPurchase(ticket)) {
        return true;
      }
    }
    return false;
  }

  bool _canCancelTicket(Map<String, dynamic> ticket) {
    final status = (ticket['status'] ?? '').toString().toUpperCase();
    return _ticketStatus(ticket) == _TicketStatus.active &&
        (status.contains('PENDING') ||
            status.contains('PAID') ||
            status.contains('ACTIVE'));
  }

  String _ticketQr(Map<String, dynamic> item) {
    const keys = ['codeQr', 'codeQR', 'qrCode', 'code'];
    for (final key in keys) {
      final value = item[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return '';
  }

  Map<String, dynamic> _ticketEvent(Map<String, dynamic> ticket) {
    final event = ticket['event'];
    if (event is Map<String, dynamic>) {
      return event;
    }
    if (event is Map) {
      return Map<String, dynamic>.from(event);
    }
    return const <String, dynamic>{};
  }

  String _ticketEventName(Map<String, dynamic> ticket) {
    final event = _ticketEvent(ticket);
    final name = event['name']?.toString().trim();
    return (name == null || name.isEmpty) ? 'Evento' : name;
  }

  String _ticketDateLabel(Map<String, dynamic> ticket) {
    final event = _ticketEvent(ticket);
    return _formatDate(event['startTime']);
  }

  String _ticketLocationLabel(Map<String, dynamic> ticket) {
    final event = _ticketEvent(ticket);
    return _eventSiteName(event);
  }

  String _ticketAddressLabel(Map<String, dynamic> ticket) {
    final event = _ticketEvent(ticket);
    return _eventLocation(event);
  }

  String? _ticketImageUrl(Map<String, dynamic> ticket) {
    final event = _ticketEvent(ticket);
    final direct = _eventImageUrl(event);
    if (direct != null && direct.isNotEmpty) {
      return direct;
    }

    final eventId = _asInt(event['id'] ?? ticket['eventId']);
    if (eventId != null) {
      for (final item in _events) {
        if (_asInt(item['id']) != eventId) {
          continue;
        }
        final catalogImage = _eventImageUrl(item);
        if (catalogImage != null && catalogImage.isNotEmpty) {
          return catalogImage;
        }
      }
    }

    final targetName = event['name']?.toString().trim().toLowerCase();
    if (targetName == null || targetName.isEmpty) {
      return null;
    }

    for (final item in _events) {
      final itemName = item['name']?.toString().trim().toLowerCase();
      if (itemName != targetName) {
        continue;
      }
      final catalogImage = _eventImageUrl(item);
      if (catalogImage != null && catalogImage.isNotEmpty) {
        return catalogImage;
      }
    }

    return null;
  }

  String _ticketQuantityLabel(Map<String, dynamic> ticket) {
    final quantity = _asInt(ticket['quantity']) ?? 1;
    return 'Cantidad: $quantity';
  }

  List<Map<String, dynamic>> _sortTicketsByDate(
    Iterable<Map<String, dynamic>> tickets, {
    bool ascending = true,
  }) {
    final sorted = tickets.toList();
    sorted.sort((a, b) {
      final left =
          _parseDate(_ticketEvent(a)['startTime']) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final right =
          _parseDate(_ticketEvent(b)['startTime']) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return ascending ? left.compareTo(right) : right.compareTo(left);
    });
    return sorted;
  }

  void _showSnack(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _onProtectedAction() async {
    _showSnack('Inicia sesion para continuar.');
    await widget.onOpenLogin();
  }

  Future<void> _onFavoriteProtectedAction() async {
    _showSnack('Crea una cuenta o inicia sesion para guardar favoritos.');
    await widget.onOpenLogin();
  }

  Future<void> _onEmailVerificationRequired({bool openProfile = false}) async {
    _showSnack(
      'Verifica tu correo antes de comprar tickets. Si no te llego el email, usa "Solicitar verificacion" en acceso.',
    );
    if (!openProfile || !mounted || _currentIndex == _profileTabIndex) {
      return;
    }
    setState(() {
      _currentIndex = _profileTabIndex;
    });
  }

  Future<void> _buyTicket(Map<String, dynamic> event) async {
    if (!widget.isAuthenticated) {
      await _onProtectedAction();
      return;
    }
    if (!_canCreateTicket || _ticketCreateForbidden) {
      _showSnack('Tu usuario no tiene permiso para comprar tickets.');
      return;
    }
    final eventId = _asInt(event['id']);
    if (eventId == null) {
      _showSnack('No se pudo identificar el evento.');
      return;
    }
    if (_hasTicketForEvent(eventId)) {
      _showSnack('Ya tienes ticket para este evento.');
      return;
    }
    Map<String, dynamic>? capacity;
    try {
      capacity = await widget.modulesService.getPublicEventCapacity(eventId);
    } catch (_) {}

    if (!mounted) {
      return;
    }
    final purchase = await showTicketPurchaseDialog(
      context,
      eventName: (event['name'] ?? 'Evento').toString(),
      capacity: capacity,
      unitPrice: _eventUnitPrice(event),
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
      _showSnack('Ticket creado en PENDING. Espera confirmacion del admin.');
      await _loadDashboardData();
    } catch (error) {
      if (error is ApiException && error.statusCode == 403) {
        if (mounted) {
          setState(() {
            _ticketCreateForbidden = true;
          });
        }
        _showSnack(
          'El backend rechazo CREATE_TICKET para tu usuario. Pide el permiso y vuelve a iniciar sesion.',
        );
        return;
      }
      _showSnack(error.toString());
    }
  }

  Future<void> _openSurveysModule() async {
    if (!widget.isAuthenticated) {
      await _onProtectedAction();
      return;
    }
    if (!_canAccessSurveysModule) {
      _showSnack('Tu cuenta no tiene acceso al modulo de encuestas.');
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SurveysPage(
          service: widget.modulesService,
          canCreate: _canCreateSurveys,
          canRead: _canReadSurveys,
          canRespond: _canRespondSurveys,
          canReadResponses: _canReadSurveyResponses,
        ),
      ),
    );
  }

  Future<void> _handleEventPrimaryAction(
    Map<String, dynamic> event, {
    String? heroTag,
  }) async {
    final eventId = _asInt(event['id']);
    final hasTicket = eventId != null && _hasTicketForEvent(eventId);
    final canBuy =
        widget.isAuthenticated &&
        _isEmailVerified &&
        _canCreateTicket &&
        !_ticketCreateForbidden &&
        !hasTicket;

    if (canBuy) {
      await _buyTicket(event);
      return;
    }
    if (hasTicket) {
      _onDestinationSelected(_ticketsTabIndex);
      return;
    }

    await _showEventDetails(event, heroTag: heroTag);
  }

  String _eventPrimaryLabel(
    Map<String, dynamic> event, {
    bool compact = false,
  }) {
    final hasTicket = _hasTicketForEvent(_asInt(event['id']) ?? -1);
    final canBuy =
        widget.isAuthenticated &&
        _isEmailVerified &&
        _canCreateTicket &&
        !_ticketCreateForbidden &&
        !hasTicket;
    if (canBuy) {
      return compact ? 'Comprar' : 'Comprar ticket';
    }
    if (hasTicket) {
      return compact ? 'Ver ticket' : 'Ver mis tickets';
    }
    return 'Ver detalle';
  }

  Future<void> _showEventDetails(
    Map<String, dynamic> event, {
    String? heroTag,
  }) async {
    final eventId = _asInt(event['id']);
    final hasTicket = eventId != null && _hasTicketForEvent(eventId);
    final canBuy =
        widget.isAuthenticated &&
        _isEmailVerified &&
        _canCreateTicket &&
        !_ticketCreateForbidden &&
        !hasTicket;
    final canPromptLogin = !widget.isAuthenticated;
    final canOpenTickets = hasTicket;

    final actionLabel = canBuy
        ? 'Comprar ticket'
        : canOpenTickets
        ? 'Ver mis tickets'
        : canPromptLogin
        ? 'Iniciar sesion'
        : null;
    final helperMessage = canOpenTickets
        ? 'Ya tienes una boleta para este evento.'
        : canBuy
        ? 'Puedes comprar tu boleta desde aqui.'
        : canPromptLogin
        ? 'Inicia sesion para comprar y guardar tickets.'
        : 'Revisa la informacion del evento.';

    final eventSite = _eventSite(event);
    final relatedEvents = _relatedEventsFor(event);

    await Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        transitionDuration: 420.ms,
        reverseTransitionDuration: 300.ms,
        pageBuilder: (routeContext, animation, secondaryAnimation) {
          return _EventDetailPage(
            event: event,
            heroTag: heroTag ?? _eventHeroTag(event, surface: 'detail'),
            imageUrl: _eventImageUrl(event),
            palette: _eventPalette(event),
            category: (event['type'] ?? 'Evento').toString(),
            dateLabel: _formatDate(event['startTime']),
            siteName: _eventSiteName(event),
            locationLabel: _eventLocation(event),
            cityLabel: _eventCity(event),
            siteLatitude: eventSite == null ? null : _siteLatitude(eventSite),
            siteLongitude: eventSite == null ? null : _siteLongitude(eventSite),
            siteMapsUrl: eventSite == null ? null : _siteMapsUrl(eventSite),
            priceLabel: _formatCurrency(_eventUnitPrice(event)),
            description: _eventDescription(event),
            organizerLabel: _eventOrganizerLabel(event),
            helperMessage: helperMessage,
            actionLabel: actionLabel,
            isFavorite: _isFavoriteEvent(event),
            relatedEvents: relatedEvents,
            onToggleFavorite: () => _toggleFavoriteEvent(event),
            onPrimaryAction: () async {
              if (canBuy) {
                await _buyTicket(event);
                return;
              }
              if (canOpenTickets) {
                _onDestinationSelected(_ticketsTabIndex);
                return;
              }
              if (canPromptLogin) {
                await _onProtectedAction();
                return;
              }
            },
            onOpenRelatedEvent: (item) => _showEventDetails(
              item,
              heroTag: _eventHeroTag(item, surface: 'detail-related'),
            ),
            onToggleRelatedFavorite: _toggleFavoriteEvent,
            isRelatedFavorite: _isFavoriteEvent,
            relatedDateLabel: (item) => _formatDate(item['startTime']),
            relatedCityLabel: _eventCity,
            relatedPalette: _eventPalette,
            relatedImageUrl: _eventImageUrl,
            relatedHeroTag: (item) =>
                _eventHeroTag(item, surface: 'detail-related'),
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  Future<void> _showSiteDetails(Map<String, dynamic> site) async {
    final title = _siteName(site);
    final city = _siteCity(site);
    final address = _siteAddress(site);
    final capacity = _siteCapacity(site);
    final status = _siteStatus(site);
    final imageUrl = _siteDisplayImageUrl(site);
    final latitude = _siteLatitude(site);
    final longitude = _siteLongitude(site);
    final mapsUrl = _siteMapsUrl(site);
    final hasCoords = latitude != null && longitude != null;
    final hasMapsUrl = mapsUrl != null && mapsUrl.isNotEmpty;
    final palette = _sitePalette(site);
    final visibleEvents = _siteVisibleEventsCount(site);
    final canOpenEvents = visibleEvents > 0;
    final helperMessage = canOpenEvents
        ? 'Este lugar ya tiene $visibleEvents evento${visibleEvents == 1 ? '' : 's'} visible${visibleEvents == 1 ? '' : 's'} en el catalogo.'
        : 'Aun no hay eventos visibles en este lugar, pero ya esta listo para recibir experiencias.';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final navigator = Navigator.of(sheetContext);

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 24, 12, 12),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFFE5E7EB)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1A0F172A),
                    blurRadius: 28,
                    offset: Offset(0, 18),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _SiteHeroVisual(
                      siteName: title,
                      city: city,
                      status: status,
                      imageUrl: imageUrl,
                      palette: palette,
                      height: 184,
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        const _TagBadge(
                          label: 'RECINTO',
                          color: Color(0xFF5A32CC),
                        ),
                        _TagBadge(
                          label: status,
                          color: const Color(0xFF3B82F6),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      title,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: const Color(0xFF0F172A),
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Un espacio preparado para experiencias en $city. Revisa su ubicacion, capacidad y si ya tiene eventos visibles en Carivent.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFF475569),
                        height: 1.55,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _DetailRow(
                      icon: Icons.location_city_outlined,
                      label: 'Ciudad',
                      value: city,
                    ),
                    _DetailRow(
                      icon: Icons.map_outlined,
                      label: 'Direccion',
                      value: address,
                    ),
                    if (hasCoords)
                      _DetailRow(
                        icon: Icons.my_location_outlined,
                        label: 'Coordenadas',
                        value:
                            '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}',
                      ),
                    _DetailRow(
                      icon: Icons.groups_rounded,
                      label: 'Capacidad',
                      value: capacity == null
                          ? 'Capacidad flexible'
                          : '$capacity personas',
                    ),
                    _DetailRow(
                      icon: Icons.local_activity_outlined,
                      label: 'Eventos visibles',
                      value: '$visibleEvents',
                    ),
                    _DetailRow(
                      icon: Icons.verified_outlined,
                      label: 'Estado',
                      value: status,
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F7FF),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        helperMessage,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: const Color(0xFF334155),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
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
                                  color: const Color(0xFFE9F0FF),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.location_on_rounded,
                                  color: Color(0xFF2563EB),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      hasCoords
                                          ? 'Como llegar'
                                          : hasMapsUrl
                                          ? 'Mapa disponible'
                                          : 'Mapa aun no disponible',
                                      style: Theme.of(context)
                                          .textTheme.titleMedium
                                          ?.copyWith(
                                            color: const Color(0xFF0F172A),
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      hasCoords
                                          ? 'Abre la ubicacion del recinto directamente en Google Maps.'
                                          : hasMapsUrl
                                          ? 'Usa el enlace del lugar para abrir la ruta en Google Maps.'
                                          : 'Todavia no hay una ruta disponible para abrir este lugar en mapas.',
                                      style: Theme.of(context)
                                          .textTheme.bodySmall
                                          ?.copyWith(
                                            color: const Color(0xFF64748B),
                                            height: 1.5,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (hasMapsUrl) ...[
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              onPressed: () => _openExternalMapUrl(mapsUrl),
                              icon: const Icon(Icons.map_outlined),
                              label: const Text('Abrir mapa'),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => navigator.pop(),
                            child: const Text('Cerrar'),
                          ),
                        ),
                        if (canOpenEvents) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              onPressed: () async {
                                navigator.pop();
                                setState(() {
                                  _searchController.text = title;
                                  _search = title;
                                  _currentIndex = _exploreTabIndex;
                                });
                                await _jumpDiscoverTo(520);
                              },
                              child: const Text('Ver eventos'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showTicketDetailsSheet(Map<String, dynamic> ticket) async {
    final qrCode = _ticketQr(ticket);
    final eventName = _ticketEventName(ticket);
    final dateLabel = _ticketDateLabel(ticket);
    final locationLabel = _ticketLocationLabel(ticket);
    final addressLabel = _ticketAddressLabel(ticket);
    final quantityLabel = _ticketQuantityLabel(ticket);
    final paymentLabel = _paymentStatus(ticket);
    final status = _ticketStatus(ticket);
    final (statusLabel, accentColor) = switch (status) {
      _TicketStatus.active => ('ACTIVO', const Color(0xFF3B82F6)),
      _TicketStatus.used => ('USADO', const Color(0xFF22C55E)),
      _TicketStatus.expired => ('VENCIDO', const Color(0xFFF43F5E)),
    };

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 24, 14, 14),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xE6171F33),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _WalletStatusBadge(
                              label: statusLabel,
                              color: accentColor,
                            ),
                            const Spacer(),
                            IconButton(
                              onPressed: () => Navigator.of(sheetContext).pop(),
                              icon: const Icon(
                                Icons.close_rounded,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          eventName,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$dateLabel - $locationLabel',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: const Color(0xFFCBD5E1)),
                        ),
                        const SizedBox(height: 20),
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: _WalletQrPoster(
                              qrCode: qrCode,
                              title: eventName,
                              subtitle: '$dateLabel · $locationLabel',
                              imageUrl: _ticketImageUrl(ticket),
                              scale: 1.18,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        _WalletDetailLine(
                          icon: Icons.confirmation_num_outlined,
                          label: 'Ticket',
                          value: '#${ticket['id'] ?? '--'}',
                        ),
                        _WalletDetailLine(
                          icon: Icons.groups_2_outlined,
                          label: 'Cantidad',
                          value: quantityLabel.replaceFirst('Cantidad: ', ''),
                        ),
                        _WalletDetailLine(
                          icon: Icons.payments_outlined,
                          label: 'Pago',
                          value: paymentLabel,
                        ),
                        _WalletDetailLine(
                          icon: Icons.location_on_outlined,
                          label: 'Direccion',
                          value: addressLabel,
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () =>
                                    Navigator.of(sheetContext).pop(),
                                child: const Text('Cerrar'),
                              ),
                            ),
                            if (qrCode.isNotEmpty) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton(
                                  onPressed: () {
                                    Navigator.of(sheetContext).pop();
                                    _showTicketQrFullscreen(
                                      qrCode: qrCode,
                                      title: eventName,
                                      subtitle: '$dateLabel · $locationLabel',
                                      imageUrl: _ticketImageUrl(ticket),
                                    );
                                  },
                                  child: const Text('QR completo'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showTicketQrFullscreen({
    required String qrCode,
    required String title,
    required String subtitle,
    String? imageUrl,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(20),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                decoration: BoxDecoration(
                  color: const Color(0xE8141418),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _WalletQrPoster(
                      qrCode: qrCode,
                      title: title,
                      subtitle: subtitle,
                      imageUrl: imageUrl,
                      scale: 1.42,
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: const Text('Listo'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _cancelTicket(Map<String, dynamic> ticket) async {
    final ticketId = _asInt(ticket['id']);
    if (ticketId == null) {
      _showSnack('No se pudo identificar la boleta.');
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
      await widget.modulesService.cancelTicket(ticketId);
      _showSnack('Boleta cancelada.');
      await _loadDashboardData();
    } catch (error) {
      _showSnack(error.toString());
    }
  }

  Future<void> _markAsRead(Map<String, dynamic> notification) async {
    if (!_canUpdateNotifications) {
      return;
    }
    final id = _asInt(notification['id']);
    if (id == null) {
      return;
    }
    try {
      await widget.modulesService.markNotificationAsRead(id);
      if (!mounted) {
        return;
      }
      setState(() {
        _notifications = _notifications.map((entry) {
          if (_asInt(entry['id']) != id) {
            return entry;
          }
          return {...entry, 'isRead': true, 'status': 'READ'};
        }).toList();
      });
    } catch (error) {
      _showSnack(error.toString());
    }
  }

  void _onDestinationSelected(int index) {
    if (!widget.isAuthenticated && index == _profileTabIndex) {
      _openGuestProfileAccess();
      return;
    }

    setState(() {
      _currentIndex = index;
    });
    if (widget.isAuthenticated &&
        (index == _ticketsTabIndex ||
            index == _notificationsTabIndex ||
            index == _profileTabIndex)) {
      _loadDashboardData();
    }
  }

  void _openGuestProfileAccess() {
    if (widget.isAuthenticated || _guestProfileRedirectInFlight) {
      return;
    }

    _guestProfileRedirectInFlight = true;
    widget.onOpenLogin().whenComplete(() {
      if (!mounted) {
        return;
      }

      _guestProfileRedirectInFlight = false;
      if (widget.isAuthenticated) {
        setState(() {
          _currentIndex = _profileTabIndex;
        });
        _loadDashboardData();
        return;
      }

      if (_currentIndex == _profileTabIndex) {
        setState(() {
          _currentIndex = _exploreTabIndex;
        });
      }
    });
  }

  List<Map<String, dynamic>> _monthEvents(List<Map<String, dynamic>> events) {
    final now = DateTime.now();
    return events.where((event) {
      final date = _parseDate(event['startTime']);
      if (date == null) return false;
      return date.year == now.year && date.month == now.month;
    }).toList(growable: false);
  }

  Widget _buildMonthEventsCarousel() {
    final events = _monthEvents(_events);

    if (_loading && _events.isEmpty) {
      return const PremiumEventCardShimmer();
    }

    if (events.isEmpty) {
      return const _DiscoverEmptyCard(
        title: 'Sin eventos este mes',
        subtitle: 'Cuando se publiquen eventos para el mes actual apareceran aqui.',
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 280,
          child: ValueListenableBuilder<double>(
            valueListenable: _featuredPage,
            builder: (context, page, _) {
              return NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.metrics is PageMetrics) {
                    final p = (n.metrics as PageMetrics).page ?? page;
                    if ((_featuredPage.value - p).abs() > 0.001) {
                      _featuredPage.value = p;
                    }
                  }
                  return false;
                },
                child: PageView.builder(
                  controller: _featuredPageController,
                  itemCount: events.length,
                  itemBuilder: (context, index) {
                    final event = events[index];
                    final delta = (index - page).abs().clamp(0.0, 1.0);
                    final scale = 1.0 - (delta * 0.06);
                    final opacity = 1.0 - (delta * 0.25);
                    return Transform.scale(
                      scale: scale,
                      child: Opacity(
                        opacity: opacity,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: _HeroParallaxEventCard(
                            title: event['name']?.toString() ?? '--',
                            venue: event['place']?['name']?.toString() ??
                                event['site']?['name']?.toString() ??
                                'Lugar por confirmar',
                            city: _eventCity(event),
                            dateText: _formatDate(event['startTime']),
                            priceText: _formatCurrency(_eventUnitPrice(event)),
                            category:
                                (event['type'] ?? 'Evento').toString().toUpperCase(),
                            imageUrl: _eventImageUrl(event),
                            height: 280,
                            heroTag: _eventHeroTag(event, surface: 'month-carousel'),
                            onTap: () => _showEventDetails(
                              event,
                              heroTag: _eventHeroTag(event, surface: 'month-carousel'),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
        if (events.length > 1) ...[
          const SizedBox(height: 12),
          ValueListenableBuilder<double>(
            valueListenable: _featuredPage,
            builder: (context, page, _) => _DiscoverPageIndicator(
              itemCount: events.length,
              page: page,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSurveyModuleSection() {
    final accessBadges = <Widget>[
      if (_canReadSurveys)
        const _DiscoverSurfaceBadge(
          label: 'Lectura',
          icon: Icons.visibility_outlined,
          inverted: true,
        ),
      if (_canRespondSurveys)
        const _DiscoverSurfaceBadge(
          label: 'Responder',
          icon: Icons.rate_review_outlined,
          inverted: true,
        ),
      if (_canReadSurveyResponses)
        const _DiscoverSurfaceBadge(
          label: 'Respuestas',
          icon: Icons.insights_outlined,
          inverted: true,
        ),
      if (_canCreateSurveys)
        const _DiscoverSurfaceBadge(
          label: 'Crear',
          icon: Icons.add_chart_rounded,
          inverted: true,
        ),
    ];

    final intro = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _DiscoverSurfaceBadge(
          label: widget.isAuthenticated ? 'Modulo interno' : 'Acceso protegido',
          icon: widget.isAuthenticated
              ? Icons.dashboard_customize_outlined
              : Icons.lock_outline_rounded,
          inverted: true,
        ),
        const SizedBox(height: 14),
        Text(
          'Encuestas',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: _FestivalPalette.ink,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          widget.isAuthenticated
              ? 'Centraliza feedback, calificaciones y respuestas sin salir del inicio. Si tu cuenta tiene permisos, desde aqui entras directo al modulo.'
              : 'Abre tu cuenta para responder encuestas despues de cada evento y dejar una valoracion mas util que un simple like.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: _FestivalPalette.inkSoft,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: accessBadges.isNotEmpty
              ? accessBadges
              : const [
                  _DiscoverSurfaceBadge(
                    label: 'Feedback',
                    icon: Icons.chat_bubble_outline_rounded,
                    inverted: true,
                  ),
                  _DiscoverSurfaceBadge(
                    label: 'Estrellas',
                    icon: Icons.star_outline_rounded,
                    inverted: true,
                  ),
                  _DiscoverSurfaceBadge(
                    label: 'Post evento',
                    icon: Icons.event_available_outlined,
                    inverted: true,
                  ),
                ],
        ),
      ],
    );

    final stats = Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        const _DiscoverStatPill(
          data: _DiscoverStatData(value: '1-5', label: 'Calificacion'),
        ),
        const _DiscoverStatPill(
          data: _DiscoverStatData(value: 'Libre', label: 'Comentario'),
        ),
        _DiscoverStatPill(
          data: _DiscoverStatData(
            value: widget.isAuthenticated
                ? (_canAccessSurveysModule ? 'Activa' : 'Bloqueada')
                : 'Login',
            label: 'Entrada',
          ),
        ),
      ],
    );

    final actions = Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        if (widget.isAuthenticated && _canAccessSurveysModule)
          _DiscoverAccentButton(
            label: 'Abrir encuestas',
            icon: Icons.poll_outlined,
            onTap: _openSurveysModule,
          )
        else if (!widget.isAuthenticated) ...[
          _DiscoverGhostButton(label: 'Entrar', onTap: widget.onOpenLogin),
          _DiscoverAccentButton(
            label: 'Crear cuenta',
            icon: Icons.person_add_alt_1_rounded,
            onTap: widget.onOpenRegister,
          ),
        ] else
          _DiscoverGhostButton(
            label: 'Ver perfil',
            onTap: () async => _onDestinationSelected(_profileTabIndex),
          ),
      ],
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            color: _FestivalPalette.paperSoft,
            border: Border.all(color: _FestivalPalette.line),
            boxShadow: const [
              BoxShadow(
                color: Color(0x16141414),
                blurRadius: 28,
                offset: Offset(0, 18),
              ),
            ],
          ),
          child: Stack(
            children: [
              const Positioned(
                top: -26,
                left: -18,
                child: Opacity(
                  opacity: 0.94,
                  child: _FestivalSunburst(
                    size: 112,
                    color: _FestivalPalette.orange,
                    rays: 14,
                  ),
                ),
              ),
              Positioned(
                right: -12,
                top: 18,
                child: Opacity(
                  opacity: 0.9,
                  child: _FestivalStripeCircle(
                    size: 92,
                    baseColor: _FestivalPalette.coral,
                    stripeColor: _FestivalPalette.yellow,
                  ),
                ),
              ),
              Positioned(
                right: 0,
                left: 0,
                bottom: -1,
                child: Opacity(
                  opacity: 0.94,
                  child: _FestivalScallopBand(
                    color: _FestivalPalette.blue,
                    height: 22,
                    bumpRadius: 15,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    intro,
                    const SizedBox(height: 18),
                    stats,
                    const SizedBox(height: 18),
                    actions,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Row(
      children: [
        Expanded(
          child: _DiscoverSearchBar(
            controller: _searchController,
            onChanged: (value) {
              setState(() {
                _search = value;
              });
            },
            onClear: () {
              setState(() {
                _searchController.clear();
                _search = '';
              });
            },
          ),
        ),
        const SizedBox(width: 10),
        _DiscoverFilterButton(onTap: _openDiscoverFilters),
      ],
    );
  }

  Widget _buildCategoryChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          _DiscoverCategoryChip(
            label: 'Todas',
            icon: Icons.apps_rounded,
            active: _selectedCategory == null,
            onTap: () => setState(() => _selectedCategory = null),
          ),
          for (final filter in _filters) ...[
            const SizedBox(width: 8),
            _DiscoverCategoryChip(
              label: filter.label,
              icon: filter.icon,
              active: _selectedCategory == filter.label,
              onTap: () => setState(() {
                _selectedCategory =
                    _selectedCategory == filter.label ? null : filter.label;
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDiscoverHeader() {
    final filtered = _filteredEvents();
    final resultCount = filtered.length;
    final categoryLabel = _selectedCategory ?? 'Todas';
    final modeLabel = _discoverFeedMode.label;
    final unreadCount = _notifications.where(_isUnread).length;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _FestivalPalette.paperSoft,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _FestivalPalette.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x18000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── TOP ROW: greeting + actions ──────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.isAuthenticated
                          ? 'Hola, $_displayFirstName'
                          : 'Catalogo publico',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _FestivalPalette.inkSoft,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Explora eventos',
                      style: Theme.of(
                        context,
                      ).textTheme.headlineSmall?.copyWith(
                        color: _FestivalPalette.ink,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.isAuthenticated && _canReadNotifications) ...[
                    _DiscoverIconButton(
                      icon: Icons.notifications_none_rounded,
                      badge: unreadCount > 0 ? unreadCount.toString() : null,
                      onTap: () =>
                          _onDestinationSelected(_notificationsTabIndex),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (widget.isAuthenticated)
                    _DiscoverProfilePill(
                      label: _displayFirstName,
                      onTap: () => _onDestinationSelected(_profileTabIndex),
                    )
                  else ...[
                    _DiscoverGhostButton(
                      label: 'Entrar',
                      onTap: widget.onOpenLogin,
                    ),
                    const SizedBox(width: 8),
                    _DiscoverAccentButton(
                      label: 'Registro',
                      icon: Icons.person_add_alt_1_rounded,
                      onTap: widget.onOpenRegister,
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          // ── SUBTITLE ─────────────────────────────────────────────
          Text(
            'Filtra y descubre los mejores eventos cerca de ti.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _FestivalPalette.inkSoft,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          // ── STATS ROW ────────────────────────────────────────────
          Row(
            children: [
              _buildDiscoverStatChip(
                Icons.confirmation_num_outlined,
                '$resultCount ${resultCount == 1 ? 'resultado' : 'resultados'}',
              ),
              const SizedBox(width: 8),
              _buildDiscoverStatChip(
                Icons.category_outlined,
                categoryLabel,
              ),
              const SizedBox(width: 8),
              _buildDiscoverStatChip(Icons.tune_rounded, modeLabel),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDiscoverStatChip(IconData icon, String label) {
    return Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: _FestivalPalette.paper,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _FestivalPalette.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: AppTheme.brandPrimary),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: _FestivalPalette.ink,
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiscoverFeedModes() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _DiscoverFeedMode.values.map((mode) {
          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: _DiscoverFeedChip(
              label: mode.label,
              active: _discoverFeedMode == mode,
              onTap: () => setState(() => _discoverFeedMode = mode),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _discoverSectionHeader(
    String title,
    String subtitle, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < 520;
        final copy = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: _FestivalPalette.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: _FestivalPalette.inkSoft,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        );

        final actionButton = actionLabel != null && onAction != null
            ? TextButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.arrow_outward_rounded, size: 16),
                label: Text(actionLabel),
                style: TextButton.styleFrom(
                  foregroundColor: _FestivalPalette.coral,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              )
            : null;

        if (actionButton == null) {
          return copy;
        }

        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [copy, const SizedBox(height: 10), actionButton],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: copy),
            const SizedBox(width: 12),
            actionButton,
          ],
        );
      },
    );
  }

  Widget _buildFeaturedSites() {
    if (_sites.isEmpty) {
      return const _DiscoverEmptyCard(
        title: 'Aun no hay lugares destacados',
        subtitle:
            'Los espacios publicados por el backend apareceran en este carrusel.',
      );
    }

    return SizedBox(
      height: 214,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemBuilder: (context, index) {
          final site = _sites[index];
          return SizedBox(
            width: 260,
            child: _SiteMiniCard(
              site: site,
              imageUrl: _siteDisplayImageUrl(site),
              palette: _sitePalette(site),
              onTap: () => _showSiteDetails(site),
            ),
          );
        },
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemCount: _sites.length.clamp(0, 8),
      ),
    );
  }

  Widget _buildPublicCta() {
    if (widget.isAuthenticated) {
      return const SizedBox.shrink();
    }
    return _LoginCtaCard(
      onLogin: widget.onOpenLogin,
      onRegister: widget.onOpenRegister,
    );
  }

  Widget _buildPublicCatalogInfo() {
    if (widget.isAuthenticated || !_publicCatalogUnavailable) {
      return const SizedBox.shrink();
    }
    return _InfoCard(
      message:
          'Catalogo publico en configuracion del backend. Inicia sesion para ver eventos disponibles ahora.',
      actionLabel: 'Iniciar sesion',
      onAction: widget.onOpenLogin,
    );
  }

  Widget _buildCatalogNotFoundState() {
    return AppNotFoundView(
      compact: true,
      eyebrow: 'Catalogo 404',
      title: 'El catalogo no esta disponible',
      description:
          'No encontramos la ruta de eventos o espacios. El backend devolvio 404 para esta consulta.',
      actionLabel: 'Reintentar',
      onAction: _loadDashboardData,
      secondaryActionLabel: widget.isAuthenticated ? null : 'Entrar',
      onSecondaryAction: widget.isAuthenticated ? null : widget.onOpenLogin,
    );
  }

  Widget _buildEventList(List<Map<String, dynamic>> events) {
    if (_loading && _events.isEmpty) {
      return const _DiscoverFeedSkeleton();
    }

    if (!_loading && events.isEmpty) {
      return const _DiscoverEmptyCard(
        title: 'No encontramos eventos',
        subtitle: 'Prueba otro modo, otra categoria o una busqueda distinta.',
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth > 960
            ? 960.0
            : constraints.maxWidth;

        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              children: [
                for (var index = 0; index < events.length; index++) ...[
                  _DiscoverEventGridCard(
                        event: events[index],
                        heroTag: _eventHeroTag(
                          events[index],
                          surface: 'discover-grid',
                        ),
                        imageUrl: _eventImageUrl(events[index]),
                        palette: _eventPalette(events[index]),
                        dateLabel: _formatDate(events[index]['startTime']),
                        locationLabel: _eventLocation(events[index]),
                        priceLabel: _formatCurrency(
                          _eventUnitPrice(events[index]),
                        ),
                        action: _buildEventAction(
                          events[index],
                          heroTag: _eventHeroTag(
                            events[index],
                            surface: 'discover-grid',
                          ),
                        ),
                        reverseLayout: index.isOdd,
                        favorite: _isFavoriteEvent(events[index]),
                        onFavoriteTap: () =>
                            _toggleFavoriteEvent(events[index]),
                        onTap: () => _showEventDetails(
                          events[index],
                          heroTag: _eventHeroTag(
                            events[index],
                            surface: 'discover-grid',
                          ),
                        ),
                      )
                      .animate(delay: (90 + index * 75).ms)
                      .fadeIn(
                        begin: 0,
                        duration: 320.ms,
                        curve: Curves.easeOutCubic,
                      )
                      .moveX(
                        begin: index.isEven ? -84 : 84,
                        end: 0,
                        duration: 560.ms,
                        curve: Curves.easeOutCubic,
                      )
                      .scaleXY(
                        begin: 0.97,
                        end: 1,
                        duration: 460.ms,
                        curve: Curves.easeOutCubic,
                      ),
                  if (index != events.length - 1) const SizedBox(height: 18),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEventAction(
    Map<String, dynamic> event, {
    required String heroTag,
  }) {
    return _DiscoverEditorialActionButton(
      onPressed: () => _handleEventPrimaryAction(event, heroTag: heroTag),
      label: _eventPrimaryLabel(event, compact: true),
    );
  }

  Widget _buildDiscoverTab() {
    final filtered = _filteredEvents();
    final discoverFeed = _eventsForDiscoverFeed(filtered);

    if (_catalogNotFound) {
      return RefreshIndicator(
        onRefresh: _loadDashboardData,
        child: ListView(
          controller: _discoverScrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 140),
          children: [
            _buildDiscoverHeader().animate().fadeIn(duration: 300.ms),
            const SizedBox(height: 20),
            _buildSearchBar()
                .animate(delay: 80.ms)
                .fadeIn(duration: 420.ms)
                .slideY(begin: 0.08, end: 0),
            const SizedBox(height: 22),
            _buildCatalogNotFoundState()
                .animate(delay: 120.ms)
                .fadeIn(duration: 360.ms)
                .slideY(begin: 0.06, end: 0),
            if (!widget.isAuthenticated) ...[
              const SizedBox(height: 24),
              _buildPublicCta().animate(delay: 160.ms).fadeIn(duration: 420.ms),
            ],
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadDashboardData,
      child: ListView(
        controller: _discoverScrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 140),
        children: [
          _buildDiscoverHeader().animate().fadeIn(duration: 300.ms),
          const SizedBox(height: 20),
          _buildSearchBar()
              .animate(delay: 80.ms)
              .fadeIn(duration: 420.ms)
              .slideY(begin: 0.08, end: 0),
          if (!widget.isAuthenticated && _publicCatalogUnavailable) ...[
            const SizedBox(height: 14),
            _buildPublicCatalogInfo(),
          ],
          const SizedBox(height: 18),
          _buildCategoryChips(),
          const SizedBox(height: 18),
          _buildDiscoverFeedModes(),
          const SizedBox(height: 28),
          _discoverSectionHeader(
            'Eventos del mes',
            'Lo que esta pasando este mes en el catalogo.',
          ).animate(delay: 60.ms).fadeIn(duration: 380.ms),
          const SizedBox(height: 14),
          _buildMonthEventsCarousel()
              .animate(delay: 100.ms)
              .fadeIn(duration: 480.ms),
          const SizedBox(height: 28),
          _discoverSectionHeader(
            'Catalogo completo',
            'Explora conciertos, festivales, teatro y experiencias con filtros rapidos.',
            actionLabel: 'Inicio',
            onAction: () => _onDestinationSelected(_exploreTabIndex),
          ),
          const SizedBox(height: 14),
          if (_loading && _events.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 14),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (_error != null) _ErrorCard(message: _error!),
          _buildEventList(discoverFeed),
          const SizedBox(height: 30),
          _discoverSectionHeader(
            'Espacios recomendados',
            'Recintos y venues que ya aportan contexto al catalogo de eventos.',
          ),
          const SizedBox(height: 14),
          _buildFeaturedSites(),
          if (!widget.isAuthenticated) ...[
            const SizedBox(height: 30),
            _buildPublicCta().animate(delay: 120.ms).fadeIn(duration: 500.ms),
          ],
          const SizedBox(height: 30),
          _buildSurveyModuleSection()
              .animate(delay: 80.ms)
              .fadeIn(duration: 420.ms),
        ],
      ),
    );
  }

  Widget _buildFavoritesTab() {
    if (!widget.isAuthenticated) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 132),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _FestivalPalette.paperWarm,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: const Color(0x55A6471A)),
                      ),
                      child: Text(
                        'Coleccion privada',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: _FestivalPalette.ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Favoritos',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            color: _FestivalPalette.coral,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tus guardados solo se activan cuando entras con una cuenta real.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _FestivalPalette.inkSoft,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _DiscoverGlassButton(
                onTap: () => _onDestinationSelected(_exploreTabIndex),
                child: const Icon(
                  Icons.explore_outlined,
                  color: _FestivalPalette.coral,
                  size: 20,
                ),
              ),
            ],
          ).animate().fadeIn(duration: 320.ms).slideY(begin: 0.06, end: 0),
          const SizedBox(height: 20),
          _FavoritesGuestPanel(
                onLogin: widget.onOpenLogin,
                onRegister: widget.onOpenRegister,
              )
              .animate(delay: 70.ms)
              .fadeIn(duration: 360.ms)
              .slideY(begin: 0.06, end: 0),
        ],
      );
    }

    final favorites = _homeUpcomingEvents(_favoriteEvents(_events));

    return RefreshIndicator(
      onRefresh: _loadDashboardData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 140),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _FestivalPalette.paperWarm,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: const Color(0x55A6471A)),
                      ),
                      child: Text(
                        'Coleccion privada',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: _FestivalPalette.ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Favoritos',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            color: _FestivalPalette.coral,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Guarda eventos para volver rapido a los que mas te interesan.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _FestivalPalette.inkSoft,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _DiscoverGlassButton(
                onTap: () => _onDestinationSelected(_exploreTabIndex),
                child: const Icon(
                  Icons.explore_outlined,
                  color: _FestivalPalette.coral,
                  size: 20,
                ),
              ),
            ],
          ).animate().fadeIn(duration: 320.ms).slideY(begin: 0.06, end: 0),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              color: _FestivalPalette.paperSoft,
              border: Border.all(color: _FestivalPalette.line),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x12141414),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  height: 54,
                  width: 54,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: const LinearGradient(
                      colors: [
                        _FestivalPalette.yellow,
                        _FestivalPalette.orange,
                      ],
                    ),
                  ),
                  child: const Icon(
                    Icons.favorite_rounded,
                    color: _FestivalPalette.ink,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${favorites.length} evento${favorites.length == 1 ? '' : 's'} guardado${favorites.length == 1 ? '' : 's'}',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: _FestivalPalette.ink,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tu shortlist visual vive aqui para retomar compras o revisar detalles despues.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: _FestivalPalette.inkSoft,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ).animate(delay: 70.ms).fadeIn(duration: 360.ms).slideY(begin: 0.06, end: 0),
          const SizedBox(height: 24),
          if (favorites.isEmpty)
            const _DiscoverEmptyCard(
                  title: 'Aun no has guardado eventos',
                  subtitle:
                      'Toca el corazon en Inicio o Explorar y apareceran aqui tus planes favoritos.',
                )
                .animate(delay: 120.ms)
                .fadeIn(duration: 360.ms)
                .slideY(begin: 0.06, end: 0)
          else
            Column(
              children: [
                for (var i = 0; i < favorites.length; i++) ...[
                  PremiumEventCard(
                    title: favorites[i]['name']?.toString() ?? '--',
                    venue: favorites[i]['place']?['name']?.toString() ?? 'Lugar...',
                    city: _eventCity(favorites[i]),
                    dateText: _formatDate(favorites[i]['startTime']),
                    priceText: _formatCurrency(_eventUnitPrice(favorites[i])),
                    category: (favorites[i]['type'] ?? 'Evento').toString().toUpperCase(),
                    imageUrl: _eventImageUrl(favorites[i]),
                    height: 320,
                    onTap: () => _showEventDetails(
                      favorites[i],
                      heroTag: _eventHeroTag(favorites[i], surface: 'favorites-list'),
                    ),
                    onFavoriteTap: () => _toggleFavoriteEvent(favorites[i]),
                    isFavorite: true,
                  ),
                  const SizedBox(height: 20),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildTicketWalletHeader(
    List<Map<String, dynamic>> activeTickets,
    List<Map<String, dynamic>> usedTickets,
    List<Map<String, dynamic>> expiredTickets,
  ) {
    final nextTicket = activeTickets.isEmpty
        ? null
        : _sortTicketsByDate(activeTickets).first;

    return _WalletHeader(
      displayName: _displayName,
      activeCount: activeTickets.length,
      usedCount: usedTickets.length,
      expiredCount: expiredTickets.length,
      nextEventLabel: nextTicket == null
          ? 'Sin evento proximo'
          : _ticketDateLabel(nextTicket),
    );
  }

  Widget _buildTicketStatsRow({
    required int activeCount,
    required int usedCount,
    required int expiredCount,
  }) {
    return Row(
      children: [
        Expanded(
          child: _WalletStatCard(
            count: activeCount,
            label: 'Activos',
            active: _ticketTab == 0,
            color: const Color(0xFF3B82F6),
            onTap: () => setState(() => _ticketTab = 0),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _WalletStatCard(
            count: usedCount,
            label: 'Usados',
            active: _ticketTab == 1,
            color: const Color(0xFF14B8A6),
            onTap: () => setState(() => _ticketTab = 1),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _WalletStatCard(
            count: expiredCount,
            label: 'Vencidos',
            active: _ticketTab == 2,
            color: const Color(0xFFF43F5E),
            onTap: () => setState(() => _ticketTab = 2),
          ),
        ),
      ],
    );
  }

  Widget _buildActiveTicketCarousel(List<Map<String, dynamic>> activeTickets) {
    if (activeTickets.isEmpty) {
      return const _DiscoverEmptyCard(
        title: 'Todavia no tienes pases activos',
        subtitle:
            'Cuando compres una boleta, aparecera aqui como wallet digital.',
      );
    }

    return ValueListenableBuilder<double>(
      valueListenable: _ticketWalletPage,
      builder: (context, currentPage, _) {
        return Column(
          children: [
            SizedBox(
              height: 410,
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification.depth != 0) {
                    return false;
                  }
                  final metrics = notification.metrics;
                  if (metrics is! PageMetrics) {
                    return false;
                  }
                  final page = metrics.page ?? currentPage;
                  if ((_ticketWalletPage.value - page).abs() > 0.001) {
                    _ticketWalletPage.value = page;
                  }
                  return false;
                },
                child: PageView.builder(
                  controller: _ticketWalletController,
                  itemCount: activeTickets.length,
                  itemBuilder: (context, index) {
                    final ticket = activeTickets[index];
                    final delta = (index - currentPage).abs().clamp(0.0, 1.2);
                    final scale = 1 - (delta * 0.08);
                    final verticalOffset = delta * 18;

                    return Transform.translate(
                      offset: Offset(0, verticalOffset),
                      child: Transform.scale(
                        scale: scale,
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: index == activeTickets.length - 1 ? 0 : 10,
                          ),
                          child: _WalletTicketCard(
                            ticket: ticket,
                            qrCode: _ticketQr(ticket),
                            paymentStatus: _paymentStatus(ticket),
                            dateLabel: _ticketDateLabel(ticket),
                            locationLabel: _ticketLocationLabel(ticket),
                            addressLabel: _ticketAddressLabel(ticket),
                            imageUrl: _ticketImageUrl(ticket),
                            palette: _eventPalette(_ticketEvent(ticket)),
                            focusFactor: 1 - (delta * 0.5),
                            onTap: () => _showTicketDetailsSheet(ticket),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 14),
            _DiscoverPageIndicator(
              itemCount: activeTickets.length,
              page: currentPage,
            ),
          ],
        );
      },
    );
  }

  Widget _buildTicketFilterTabs() {
    return _WalletFilterTabs(
      currentIndex: _ticketTab,
      onChanged: (index) => setState(() => _ticketTab = index),
    );
  }

  Widget _buildTicketHistoryList(List<Map<String, dynamic>> tickets) {
    if (!_loading && tickets.isEmpty) {
      return const _DiscoverEmptyCard(
        title: 'No hay tickets en esta vista',
        subtitle:
            'Cambia de filtro o compra una nueva boleta para llenar tu wallet.',
      );
    }

    return Column(
      children: [
        for (var i = 0; i < tickets.length; i++)
          Dismissible(
                key: ValueKey('wallet-ticket-${tickets[i]['id']}-$_ticketTab'),
                direction: _canCancelTicket(tickets[i])
                    ? DismissDirection.horizontal
                    : DismissDirection.startToEnd,
                confirmDismiss: (direction) async {
                  if (direction == DismissDirection.startToEnd) {
                    await _showTicketDetailsSheet(tickets[i]);
                    return false;
                  }
                  if (direction == DismissDirection.endToStart &&
                      _canCancelTicket(tickets[i])) {
                    await _cancelTicket(tickets[i]);
                    return false;
                  }
                  return false;
                },
                background: const _WalletSwipeAction(
                  alignment: Alignment.centerLeft,
                  icon: Icons.visibility_rounded,
                  label: 'Ver ticket',
                  color: Color(0xFF3B82F6),
                ),
                secondaryBackground: _canCancelTicket(tickets[i])
                    ? const _WalletSwipeAction(
                        alignment: Alignment.centerRight,
                        icon: Icons.cancel_outlined,
                        label: 'Cancelar',
                        color: Color(0xFFF43F5E),
                      )
                    : null,
                child: _WalletHistoryCard(
                  ticket: tickets[i],
                  qrCode: _ticketQr(tickets[i]),
                  paymentStatus: _paymentStatus(tickets[i]),
                  dateLabel: _ticketDateLabel(tickets[i]),
                  locationLabel: _ticketLocationLabel(tickets[i]),
                  imageUrl: _ticketImageUrl(tickets[i]),
                  palette: _eventPalette(_ticketEvent(tickets[i])),
                  status: _ticketStatus(tickets[i]),
                  onTap: () => _showTicketDetailsSheet(tickets[i]),
                ),
              )
              .animate(delay: (70 + i * 55).ms)
              .fadeIn(duration: 360.ms)
              .slideY(begin: 0.08, end: 0),
      ],
    );
  }

  Widget _buildTicketsTab() {
    if (!widget.isAuthenticated) {
      return _TicketGuestPanel(
        onLogin: widget.onOpenLogin,
        onRegister: widget.onOpenRegister,
      );
    }

    if (!_canReadTickets) {
      return const _DiscoverEmptyCard(
        title: 'Sin permiso para tickets',
        subtitle: 'Tu usuario no tiene habilitado READ_TICKETS.',
      );
    }

    _ensurePrivateDataVisible();

    final activeTickets = _sortTicketsByDate(
      _tickets.where((ticket) => _ticketStatus(ticket) == _TicketStatus.active),
    );
    final usedTickets = _sortTicketsByDate(
      _tickets.where((ticket) => _ticketStatus(ticket) == _TicketStatus.used),
      ascending: false,
    );
    final expiredTickets = _sortTicketsByDate(
      _tickets.where(
        (ticket) => _ticketStatus(ticket) == _TicketStatus.expired,
      ),
      ascending: false,
    );
    final visibleTickets = switch (_ticketTab) {
      0 => activeTickets,
      1 => usedTickets,
      _ => expiredTickets,
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 140),
      children: [
        _buildTicketWalletHeader(
          activeTickets,
          usedTickets,
          expiredTickets,
        ).animate().fadeIn(duration: 340.ms).slideY(begin: 0.08, end: 0),
        const SizedBox(height: 18),
        _buildTicketStatsRow(
          activeCount: activeTickets.length,
          usedCount: usedTickets.length,
          expiredCount: expiredTickets.length,
        ),
        const SizedBox(height: 26),
        _discoverSectionHeader(
          'Wallet activa',
          'Tus pases listos para entrar. Desliza y toca la portada para girar el ticket.',
          actionLabel: activeTickets.isEmpty ? null : 'Ver historial',
          onAction: activeTickets.isEmpty
              ? null
              : () => setState(() => _ticketTab = 1),
        ),
        const SizedBox(height: 14),
        if (_loading && _tickets.isNotEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 14),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        _buildActiveTicketCarousel(activeTickets),
        const SizedBox(height: 28),
        _discoverSectionHeader(
          'Historial',
          'Cambia entre activos, usados y vencidos. Desliza para acciones rapidas.',
        ),
        const SizedBox(height: 14),
        _buildTicketFilterTabs(),
        const SizedBox(height: 16),
        _buildTicketHistoryList(visibleTickets),
      ],
    );
  }

  Widget _buildNotificationsHeader(List<Map<String, dynamic>> notifications) {
    final unreadCount = notifications.where(_isUnread).length;
    final weekCount = notifications.where((item) {
      final date = _notificationDate(item);
      return date != null && DateTime.now().difference(date).inDays < 7;
    }).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _FestivalPalette.paperWarm,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0x55A6471A)),
                    ),
                    child: Text(
                      widget.isAuthenticated
                          ? '/// TU CENTRO DE ALERTAS ///'
                          : '/// ALERTAS CARIVENT ///',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _FestivalPalette.ink,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    widget.isAuthenticated
                        ? 'Todo lo importante, sin perder el ritmo.'
                        : 'Las novedades buenas viven aqui.',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: _FestivalPalette.ink,
                      fontWeight: FontWeight.w800,
                      height: 1.02,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.isAuthenticated
                        ? 'Pagos, tickets y cambios de eventos en una sola vista, sin ruido ni bloques de mas.'
                        : 'Inicia sesion para seguir tickets, pagos y recordatorios sin perderte nada.',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: _FestivalPalette.inkSoft,
                      height: 1.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            if (widget.isAuthenticated) ...[
              _DiscoverIconButton(
                icon: Icons.refresh_rounded,
                onTap: _loadDashboardData,
              ),
            ] else
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _DiscoverGhostButton(
                    label: 'Entrar',
                    onTap: widget.onOpenLogin,
                  ),
                  _DiscoverAccentButton(
                    label: 'Registro',
                    icon: Icons.person_add_alt_1_rounded,
                    onTap: widget.onOpenRegister,
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            color: _FestivalPalette.paperSoft,
            border: Border.all(color: _FestivalPalette.line),
            boxShadow: const [
              BoxShadow(
                color: Color(0x16141414),
                blurRadius: 24,
                offset: Offset(0, 14),
              ),
            ],
          ),
          child: Stack(
            children: [
              const Positioned(
                left: -18,
                top: -18,
                child: Opacity(
                  opacity: 0.92,
                  child: _FestivalSunburst(
                    size: 96,
                    color: _FestivalPalette.orange,
                    rays: 13,
                  ),
                ),
              ),
              Positioned(
                right: -16,
                bottom: -14,
                child: Opacity(
                  opacity: 0.9,
                  child: _FestivalStripeCircle(
                    size: 82,
                    baseColor: _FestivalPalette.coral,
                    stripeColor: _FestivalPalette.yellow,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _WalletHeaderPill(
                      icon: Icons.mark_email_unread_outlined,
                      label: '$unreadCount sin leer',
                    ),
                    _WalletHeaderPill(
                      icon: Icons.schedule_rounded,
                      label: '$weekCount esta semana',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNotificationFilterBar() {
    return _NotificationFilterBar(
      current: _notificationFilter,
      onChanged: _setNotificationFilter,
    );
  }

  Widget _buildPriorityNotificationsCarousel(
    List<Map<String, dynamic>> notifications,
  ) {
    if (notifications.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _NotificationSectionHeader(
          title: 'Prioridad',
          subtitle: 'Lo que requiere atencion primero',
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 212,
          child: ValueListenableBuilder<double>(
            valueListenable: _notificationPriorityPage,
            builder: (context, page, _) {
              return NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification.depth != 0 ||
                      notification.metrics.axis != Axis.horizontal) {
                    return false;
                  }
                  final metrics = notification.metrics;
                  if (metrics is! PageMetrics) {
                    return false;
                  }
                  final nextPage = metrics.page ?? 0;
                  if ((_notificationPriorityPage.value - nextPage).abs() >
                      0.001) {
                    _notificationPriorityPage.value = nextPage;
                  }
                  return false;
                },
                child: PageView.builder(
                  controller: _notificationPriorityController,
                  itemCount: notifications.length,
                  itemBuilder: (context, index) {
                    final item = notifications[index];
                    final delta = (page - index).abs().clamp(0.0, 1.0);
                    return Padding(
                      padding: EdgeInsets.only(
                        right: index == notifications.length - 1 ? 0 : 10,
                      ),
                      child: Transform.scale(
                        scale: 1 - (delta * 0.06),
                        alignment: Alignment.center,
                        child: _PriorityNotificationCard(
                          item: item,
                          visuals: _notificationVisuals(item),
                          unread: _isUnread(item),
                          timeLabel: _notificationRelativeTime(item),
                          onTap: () => _toggleNotificationExpanded(item),
                          onAction: () =>
                              _handleNotificationPrimaryAction(item),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildNotificationList(List<Map<String, dynamic>> notifications) {
    return Column(
      children: [
        for (var i = 0; i < notifications.length; i++)
          Dismissible(
            key: ValueKey(
              'notification-${_notificationIdentity(notifications[i])}-${_notificationFilter.name}',
            ),
            direction: DismissDirection.horizontal,
            confirmDismiss: (direction) async {
              if (direction == DismissDirection.startToEnd) {
                if (_isUnread(notifications[i]) && _canUpdateNotifications) {
                  await _markAsRead(notifications[i]);
                } else {
                  _toggleNotificationExpanded(notifications[i]);
                }
              } else {
                _toggleNotificationExpanded(notifications[i]);
              }
              return false;
            },
            background: _NotificationSwipeAction(
              alignment: Alignment.centerLeft,
              icon: _isUnread(notifications[i]) && _canUpdateNotifications
                  ? Icons.drafts_outlined
                  : Icons.unfold_more_rounded,
              label: _isUnread(notifications[i]) && _canUpdateNotifications
                  ? 'Marcar leida'
                  : 'Expandir',
              colors: const [Color(0xFF0F766E), Color(0xFF2563EB)],
            ),
            secondaryBackground: const _NotificationSwipeAction(
              alignment: Alignment.centerRight,
              icon: Icons.auto_awesome_outlined,
              label: 'Ver detalle',
              colors: [Color(0xFF7C3AED), Color(0xFFEC4899)],
            ),
            child: _PulseNotificationCard(
              item: notifications[i],
              visuals: _notificationVisuals(notifications[i]),
              unread: _isUnread(notifications[i]),
              expanded: _isNotificationExpanded(notifications[i]),
              timeLabel: _notificationRelativeTime(notifications[i]),
              onTap: () => _toggleNotificationExpanded(notifications[i]),
              onPrimaryAction: () =>
                  _handleNotificationPrimaryAction(notifications[i]),
              onMarkRead: _isUnread(notifications[i]) && _canUpdateNotifications
                  ? () => _markAsRead(notifications[i])
                  : null,
            ),
          ).animate(delay: (70 + i * 50).ms).fadeIn().slideY(begin: 0.08, end: 0),
      ],
    );
  }

  Widget _buildNotificationsTab() {
    final sortedNotifications = _sortNotificationsByDate(_notifications);

    if (!widget.isAuthenticated) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 132),
        children: [
          _buildNotificationsHeader(const []),
          const SizedBox(height: 20),
          _NotificationGuestPanel(
            onLogin: widget.onOpenLogin,
            onRegister: widget.onOpenRegister,
          ),
        ],
      );
    }
    if (!_canReadNotifications) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 132),
        children: [
          _buildNotificationsHeader(sortedNotifications),
          const SizedBox(height: 20),
          const _DiscoverEmptyCard(
            title: 'Sin permiso para notificaciones',
            subtitle: 'Tu usuario no tiene habilitado READ_NOTIFICATIONS.',
          ),
        ],
      );
    }

    final filteredNotifications = sortedNotifications
        .where(_matchesNotificationFilter)
        .toList();
    final hasAnyNotifications = sortedNotifications.isNotEmpty;
    final priorityNotifications = _priorityNotifications(filteredNotifications);
    final sections = <MapEntry<String, List<Map<String, dynamic>>>>[];
    const labels = ['Hoy', 'Ayer', 'Esta semana', 'Anteriores'];
    for (final label in labels) {
      final items = filteredNotifications
          .where((item) => _notificationSectionLabel(item) == label)
          .toList();
      if (items.isNotEmpty) {
        sections.add(MapEntry(label, items));
      }
    }

    final emptySubtitle = hasAnyNotifications
        ? switch (_notificationFilter) {
            _NotificationFilter.all =>
              'No tienes notificaciones pendientes por ahora.',
            _NotificationFilter.unread =>
              'No hay alertas sin leer. Tu bandeja esta al dia.',
            _NotificationFilter.purchases =>
              'No hay novedades de compras o pagos recientes.',
            _NotificationFilter.tickets =>
              'No hay movimientos recientes relacionados con tickets.',
            _NotificationFilter.events =>
              'No hay recordatorios ni cambios de eventos por ahora.',
          }
        : 'Tu bandeja esta en silencio. Cuando llegue actividad nueva, aparecera aqui con prioridad y contexto.';
    final emptyTitle = hasAnyNotifications
        ? switch (_notificationFilter) {
            _NotificationFilter.all => 'Todo al dia',
            _NotificationFilter.unread => 'Sin alertas sin leer',
            _NotificationFilter.purchases => 'Sin novedades de compras',
            _NotificationFilter.tickets => 'Sin movimientos de tickets',
            _NotificationFilter.events => 'Sin cambios de eventos',
          }
        : 'Pulse en silencio';
    final emptyTags = hasAnyNotifications
        ? switch (_notificationFilter) {
            _NotificationFilter.all => const <String>[
              'Bandeja limpia',
              'Sin urgencias',
              'Pulso estable',
            ],
            _NotificationFilter.unread => const <String>[
              'Todo leido',
              'Sin pendientes',
              'Estado limpio',
            ],
            _NotificationFilter.purchases => const <String>[
              'Sin pagos nuevos',
              'Compras quietas',
              'Caja al dia',
            ],
            _NotificationFilter.tickets => const <String>[
              'Sin cambios',
              'Tickets estables',
              'Wallet quieta',
            ],
            _NotificationFilter.events => const <String>[
              'Sin recordatorios',
              'Sin cambios',
              'Agenda calma',
            ],
          }
        : const <String>['Sin alertas', 'Modo descanso', 'Bandeja limpia'];

    return RefreshIndicator(
      onRefresh: _loadDashboardData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 132),
        children: [
          _buildNotificationsHeader(
            sortedNotifications,
          ).animate().fadeIn(duration: 420.ms).slideY(begin: 0.06, end: 0),
          if (hasAnyNotifications ||
              _notificationFilter != _NotificationFilter.all) ...[
            const SizedBox(height: 18),
            _buildNotificationFilterBar()
                .animate(delay: 80.ms)
                .fadeIn(duration: 420.ms)
                .slideY(begin: 0.06, end: 0),
          ],
          if (!hasAnyNotifications && !_loading) const SizedBox(height: 22),
          if (_loading) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: const LinearProgressIndicator(
                minHeight: 3,
                color: Color(0xFF8B5CF6),
                backgroundColor: Color(0x3311182B),
              ),
            ),
          ],
          if (priorityNotifications.isNotEmpty) ...[
            const SizedBox(height: 22),
            _buildPriorityNotificationsCarousel(priorityNotifications)
                .animate(delay: 200.ms)
                .fadeIn(duration: 420.ms)
                .slideY(begin: 0.06, end: 0),
          ],
          const SizedBox(height: 24),
          if (!_loading && filteredNotifications.isEmpty)
            AppEmptyNotificationsView(
                  compact: true,
                  eyebrow: 'Pulse Center',
                  title: emptyTitle,
                  description: emptySubtitle,
                  actionLabel: 'Actualizar bandeja',
                  onAction: _loadDashboardData,
                  tags: emptyTags,
                )
                .animate(delay: 220.ms)
                .fadeIn(duration: 420.ms)
                .slideY(begin: 0.06, end: 0),
          for (var i = 0; i < sections.length; i++) ...[
            _NotificationSectionHeader(
              title: sections[i].key,
              subtitle: '${sections[i].value.length} alertas',
            ),
            const SizedBox(height: 12),
            _buildNotificationList(sections[i].value),
            if (i != sections.length - 1) const SizedBox(height: 18),
          ],
        ],
      ),
    );
  }

  Widget _buildProfileTab() {
    if (!widget.isAuthenticated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        _openGuestProfileAccess();
      });
      return const SizedBox.shrink();
    }

    final initials = _displayName
        .split(' ')
        .where((part) => part.trim().isNotEmpty)
        .take(2)
        .map((part) => part.trim().substring(0, 1).toUpperCase())
        .join();
    final nameParts = _displayName
        .split(' ')
        .where((part) => part.trim().isNotEmpty)
        .map((part) => part.trim())
        .toList(growable: false);
    final firstName = nameParts.isEmpty ? null : nameParts.first;
    final role = widget.sessionController?.role ?? 'guest';
    final roleLabel = role
        .replaceAll('_', ' ')
        .split(' ')
        .where((part) => part.trim().isNotEmpty)
        .map(
          (part) =>
              '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}',
        )
        .join(' ');
    final emailVerified =
        widget.sessionController?.session?.emailVerified == true;
    final activeTicketCount = _tickets
        .where((ticket) => _ticketStatus(ticket) == _TicketStatus.active)
        .length;
    final unreadCount = _notifications.where(_isUnread).length;
    final permissionCount = widget.sessionController?.permissions.length ?? 0;
    final nextTicketLabel = activeTicketCount > 0
        ? 'Tu wallet tiene $activeTicketCount ticket${activeTicketCount == 1 ? '' : 's'} activo${activeTicketCount == 1 ? '' : 's'}.'
        : 'Todavia no tienes tickets activos en tu wallet.';
    final accountHighlights = <String>[
      emailVerified
          ? 'Correo verificado y listo para recuperar acceso sin friccion.'
          : 'Correo pendiente de verificacion para cerrar la cuenta.',
      unreadCount > 0
          ? 'Tienes $unreadCount alerta${unreadCount == 1 ? '' : 's'} sin leer.'
          : 'Tu centro de alertas esta al dia.',
      '$permissionCount permiso${permissionCount == 1 ? '' : 's'} disponible${permissionCount == 1 ? '' : 's'} para este perfil.',
    ];

    return RefreshIndicator(
      onRefresh: _loadDashboardData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 132),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _FestivalPalette.paperWarm,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: const Color(0x55A6471A)),
                      ),
                      child: Text(
                        'Carivent ID - Hola ${firstName ?? 'Usuario'}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: _FestivalPalette.ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Perfil',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            color: _FestivalPalette.coral,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Tu centro de cuenta, accesos y actividad en una sola vista.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _FestivalPalette.inkSoft,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (_canReadNotifications) ...[
                const SizedBox(width: 12),
                _DiscoverIconButton(
                  icon: Icons.notifications_none_rounded,
                  badge: unreadCount > 0 ? unreadCount.toString() : null,
                  onTap: () => _onDestinationSelected(_notificationsTabIndex),
                ),
              ],
            ],
          ).animate().fadeIn(duration: 320.ms).slideY(begin: 0.06, end: 0),
          const SizedBox(height: 18),
          _ProfileHeroCard(
                displayName: _displayName,
                email: _email,
                initials: initials.isEmpty ? 'U' : initials,
                activeTicketCount: activeTicketCount,
                unreadCount: unreadCount,
                nextTicketLabel: nextTicketLabel,
                onTicketsTap: () => _onDestinationSelected(_ticketsTabIndex),
                onNotificationsTap: () =>
                    _onDestinationSelected(_notificationsTabIndex),
              )
              .animate(delay: 60.ms)
              .fadeIn(duration: 380.ms)
              .slideY(begin: 0.06, end: 0),
          if (_loading) ...[
            const SizedBox(height: 18),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: const LinearProgressIndicator(
                minHeight: 3,
                color: Color(0xFF8B5CF6),
                backgroundColor: Color(0x3311182B),
              ),
            ),
          ],
          const SizedBox(height: 26),
          _discoverSectionHeader(
                'Accesos rapidos',
                'Salta a las areas que usas a diario sin perder el contexto de tu cuenta.',
              )
              .animate(delay: 100.ms)
              .fadeIn(duration: 360.ms)
              .slideY(begin: 0.06, end: 0),
          const SizedBox(height: 14),
          _ProfileMenuTile(
                icon: Icons.explore_outlined,
                title: 'Explorar eventos',
                subtitle:
                    'Abre el catalogo completo y filtra experiencias por ritmo o categoria.',
                badge: '${_events.length} en vivo',
                accent: const Color(0xFF3B82F6),
                onTap: () => _onDestinationSelected(_exploreTabIndex),
              )
              .animate(delay: 140.ms)
              .fadeIn(duration: 360.ms)
              .slideY(begin: 0.06, end: 0),
          _ProfileMenuTile(
                icon: Icons.confirmation_num_outlined,
                title: 'Event Wallet',
                subtitle:
                    'Abre QR, revisa pagos y sigue el estado de tus tickets.',
                badge:
                    '$activeTicketCount activo${activeTicketCount == 1 ? '' : 's'}',
                accent: const Color(0xFF8B5CF6),
                onTap: () => _onDestinationSelected(_ticketsTabIndex),
              )
              .animate(delay: 190.ms)
              .fadeIn(duration: 360.ms)
              .slideY(begin: 0.06, end: 0),
          _ProfileMenuTile(
                icon: Icons.notifications_active_outlined,
                title: 'Pulse Center',
                subtitle:
                    'Controla recordatorios, compras y cambios recientes.',
                badge: unreadCount > 0
                    ? '$unreadCount sin leer'
                    : 'Todo al dia',
                accent: const Color(0xFF22D3EE),
                onTap: () => _onDestinationSelected(_notificationsTabIndex),
              )
              .animate(delay: 240.ms)
              .fadeIn(duration: 360.ms)
              .slideY(begin: 0.06, end: 0),
          const SizedBox(height: 18),
          _ProfileStatusPanel(
                icon: emailVerified
                    ? Icons.verified_user_outlined
                    : Icons.mark_email_unread_outlined,
                accent: emailVerified
                    ? const Color(0xFF14B8A6)
                    : const Color(0xFFF59E0B),
                title: emailVerified
                    ? 'Cuenta lista para moverse'
                    : 'Cuenta aun pendiente',
                subtitle:
                    'El estado de acceso, la actividad y tus permisos viven aqui para que no tengas que salir de perfil.',
                highlights: accountHighlights,
              )
              .animate(delay: 290.ms)
              .fadeIn(duration: 360.ms)
              .slideY(begin: 0.06, end: 0),
          const SizedBox(height: 18),
          _GradientActionButton(
                label: 'Cerrar sesion',
                icon: Icons.logout_rounded,
                onTap: widget.onLogout ?? () {},
              )
              .animate(delay: 340.ms)
              .fadeIn(duration: 360.ms)
              .slideY(begin: 0.06, end: 0),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (_currentIndex) {
      _exploreTabIndex => _buildDiscoverTab(),
      _ticketsTabIndex => _buildTicketsTab(),
      _favoritesTabIndex => _buildFavoritesTab(),
      _notificationsTabIndex => _buildNotificationsTab(),
      _ => _buildProfileTab(),
    };
    const background = _DiscoverBackground();

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBody: true,
      body: Stack(
        children: [
          background,
          Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topLeft,
                radius: 1.35,
                colors: [
                  const Color(0xFF1A1230).withOpacity(0.8),
                  const Color(0xFF0D0917).withOpacity(0.4),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          SafeArea(
            child: ResponsivePageBody(builder: (context, layout) => body),
          ),
        ],
      ),
      bottomNavigationBar: Builder(
        builder: (context) {
          final layout = ResponsiveLayoutData.fromWidth(
            MediaQuery.sizeOf(context).width,
          );
          return _AnimatedBottomBar(
            currentIndex: _currentIndex,
            onChanged: _onDestinationSelected,
          );
        },
      ),
    );
  }
}

class _FadeSlideIn extends StatefulWidget {
  final Widget child;
  final int delay;

  const _FadeSlideIn({required this.child, required this.delay});

  @override
  State<_FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<_FadeSlideIn> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOut,
      opacity: _visible ? 1 : 0,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeOutCubic,
        offset: _visible ? Offset.zero : const Offset(0, 0.05),
        child: widget.child,
      ),
    );
  }
}

class _AnimatedBottomBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onChanged;

  const _AnimatedBottomBar({
    required this.currentIndex,
    required this.onChanged,
  });

  static const items = [
    (Icons.search_rounded, 'Explorar'),
    (Icons.confirmation_number_rounded, 'Tickets'),
    (Icons.favorite_rounded, 'Favoritos'),
    (Icons.person_rounded, 'Perfil'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: LinearGradient(
          colors: [
            Colors.white.withOpacity(0.08),
            Colors.white.withOpacity(0.04),
          ],
        ),
        border: Border.all(color: Colors.white.withOpacity(0.10)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.35),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: const Color(0xFF8B5CF6).withOpacity(0.12),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: List.generate(items.length, (index) {
          final item = items[index];
          final isActive = index == currentIndex;

          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(index),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: isActive
                      ? const LinearGradient(
                          colors: [Color(0xFF7C3AED), Color(0xFFB794F6)],
                        )
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      item.$1,
                      size: 20,
                      color: Colors.white.withOpacity(isActive ? 1 : 0.60),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                      child: isActive
                          ? Row(
                              children: [
                                const SizedBox(width: 8),
                                Text(
                                  item.$2,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}


class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 22,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.5,
      ),
    );
  }
}

enum _TicketStatus { active, used, expired }

enum _DiscoverFeedMode {
  popular('Populares'),
  today('Hoy'),
  upcoming('Proximos'),
  recent('Nuevos');

  const _DiscoverFeedMode(this.label);

  final String label;
}

enum _NotificationFilter {
  all('Todas'),
  unread('No leidas'),
  purchases('Pagos'),
  tickets('Tickets'),
  events('Eventos');

  const _NotificationFilter(this.label);

  final String label;
}

enum _NotificationKind { purchase, ticket, event, reminder, general }

class _NotificationVisuals {
  const _NotificationVisuals({
    required this.label,
    required this.actionLabel,
    required this.icon,
    required this.accent,
    required this.gradient,
  });

  final String label;
  final String actionLabel;
  final IconData icon;
  final Color accent;
  final List<Color> gradient;
}

class _CategoryFilter {
  const _CategoryFilter({
    required this.label,
    required this.icon,
    required this.keywords,
  });

  final String label;
  final IconData icon;
  final List<String> keywords;
}

class _DiscoverStatData {
  const _DiscoverStatData({required this.value, required this.label});

  final String value;
  final String label;
}

class _FestivalPalette {
  const _FestivalPalette._();

  static const Color paper = AppTheme.surface;
  static const Color paperSoft = AppTheme.surfaceRaised;
  static const Color paperWarm = AppTheme.surfaceInteractive;
  static const Color ink = AppTheme.textPrimary;
  static const Color inkSoft = AppTheme.textSecondary;
  static const Color orange = AppTheme.brandPrimary;
  static const Color coral = AppTheme.brandLavender;
  static const Color blue = AppTheme.accentIndigo;
  static const Color yellow = AppTheme.brandGradientEnd;
  static const Color plum = AppTheme.accentDeepViolet;
  static const Color line = AppTheme.divider;
}

class _FestivalSunburst extends StatelessWidget {
  const _FestivalSunburst({
    required this.size,
    required this.color,
    this.rays = 14,
  });

  final double size;
  final Color color;
  final int rays;

  @override
  Widget build(BuildContext context) {
    final dimension = size + (rays * 0);
    return SizedBox(
      width: dimension,
      height: dimension,
      child: DecoratedBox(
        decoration: BoxDecoration(color: color.withValues(alpha: 0)),
      ),
    );
  }
}

class _FestivalScallopBand extends StatelessWidget {
  const _FestivalScallopBand({
    required this.color,
    required this.height,
    required this.bumpRadius,
  });

  final Color color;
  final double height;
  final double bumpRadius;

  @override
  Widget build(BuildContext context) {
    final resolvedHeight = height + (bumpRadius * 0);
    return SizedBox(
      width: double.infinity,
      height: resolvedHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(color: color.withValues(alpha: 0)),
      ),
    );
  }
}

class _FestivalStripeCircle extends StatelessWidget {
  const _FestivalStripeCircle({
    required this.size,
    required this.baseColor,
    required this.stripeColor,
  });

  final double size;
  final Color baseColor;
  final Color stripeColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(color: baseColor.withValues(alpha: 0)),
      ),
    );
  }
}

class _DiscoverBackground extends StatelessWidget {
  const _DiscoverBackground();

  @override
  Widget build(BuildContext context) {
    return const _BackgroundAura();
  }
}

class _FloatingBottomNavBar extends StatelessWidget {
  const _FloatingBottomNavBar({
    required this.currentIndex,
    required this.onSelected,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.home_outlined, 'Inicio'),
      (Icons.confirmation_num_outlined, 'Tickets'),
      (Icons.favorite_border_rounded, 'Favoritos'),
      (Icons.person_outline_rounded, 'Perfil'),
    ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: _FestivalPalette.paperSoft.withValues(alpha: 0.98),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: _FestivalPalette.line),
            boxShadow: const [
              BoxShadow(
                color: Color(0x22141414),
                blurRadius: 24,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _FloatingBottomNavItem(
                    icon: items[i].$1,
                    label: items[i].$2,
                    active: currentIndex == i,
                    onTap: () => onSelected(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FloatingBottomNavItem extends StatelessWidget {
  const _FloatingBottomNavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final showLabel = active && constraints.maxWidth > 92;
        return AnimatedContainer(
          duration: 280.ms,
          curve: Curves.easeInOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: active
                ? const LinearGradient(
                    colors: [_FestivalPalette.orange, _FestivalPalette.yellow],
                  )
                : null,
            color: active ? null : Colors.transparent,
            border: active
                ? Border.all(color: AppTheme.accentPink.withValues(alpha: 0.4))
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: onTap,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: showLabel ? 8 : 4,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedScale(
                      scale: active ? 1.05 : 1,
                      duration: 240.ms,
                      child: Icon(
                        icon,
                        color: active
                            ? _FestivalPalette.ink
                            : _FestivalPalette.inkSoft,
                        size: 22,
                      ),
                    ),
                    AnimatedSwitcher(
                      duration: 220.ms,
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeOutCubic,
                      child: showLabel
                          ? Padding(
                              key: ValueKey(label),
                              padding: const EdgeInsets.only(left: 8),
                              child: Text(
                                label,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: _FestivalPalette.ink,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DiscoverIconButton extends StatelessWidget {
  const _DiscoverIconButton({
    required this.icon,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _DiscoverGlassButton(
          onTap: onTap,
          child: Icon(icon, color: _FestivalPalette.ink, size: 20),
        ),
        if (badge != null)
          Positioned(
            top: -4,
            right: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFF43F5E),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                badge!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _DiscoverProfilePill extends StatelessWidget {
  const _DiscoverProfilePill({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: AppTheme.brandPrimary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppTheme.brandPrimary.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 26,
                width: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppTheme.brandPrimary,
                      AppTheme.accentIndigo,
                    ],
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  label.characters.first.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: _FestivalPalette.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiscoverGlassButton extends StatelessWidget {
  const _DiscoverGlassButton({
    required this.onTap,
    required this.child,
    this.padding = const EdgeInsets.all(12),
  });

  final VoidCallback onTap;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Ink(
          padding: padding,
          decoration: BoxDecoration(
            color: _FestivalPalette.paperSoft,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _FestivalPalette.line),
            boxShadow: const [
              BoxShadow(
                color: Color(0x16141414),
                blurRadius: 14,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _DiscoverGhostButton extends StatelessWidget {
  const _DiscoverGhostButton({required this.label, required this.onTap});

  final String label;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: _FestivalPalette.ink,
        backgroundColor: _FestivalPalette.paperSoft,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        side: BorderSide(color: _FestivalPalette.line),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        textStyle: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}

class _DiscoverAccentButton extends StatelessWidget {
  const _DiscoverAccentButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: _FestivalPalette.coral,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        side: BorderSide(color: AppTheme.accentPink.withValues(alpha: 0.4)),
        shadowColor: AppTheme.accentPink.withValues(alpha: 0.2),
        textStyle: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _HeroPrimaryButton extends StatelessWidget {
  const _HeroPrimaryButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [_FestivalPalette.orange, _FestivalPalette.yellow],
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.brandPrimary.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: _FestivalPalette.ink, size: 18),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: _FestivalPalette.ink,
                    fontWeight: FontWeight.w800,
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

class _HeroSecondaryButton extends StatelessWidget {
  const _HeroSecondaryButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: _FestivalPalette.ink,
        side: BorderSide(color: _FestivalPalette.line),
        backgroundColor: _FestivalPalette.paperSoft,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      child: Text(label),
    );
  }
}

class _DiscoverStatPill extends StatelessWidget {
  const _DiscoverStatPill({required this.data});

  final _DiscoverStatData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _FestivalPalette.paperSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _FestivalPalette.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x16141414),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            data.value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: _FestivalPalette.ink,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            data.label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _FestivalPalette.inkSoft,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscoverSearchBar extends StatelessWidget {
  const _DiscoverSearchBar({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        decoration: BoxDecoration(
          color: _FestivalPalette.paperSoft,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _FestivalPalette.line),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14141414),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: TextField(
          controller: controller,
          onChanged: onChanged,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: _FestivalPalette.ink,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            hintText: 'Busca conciertos, festivales, teatro o experiencias',
            hintStyle: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: _FestivalPalette.inkSoft),
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: _FestivalPalette.coral,
            ),
            suffixIcon: controller.text.isEmpty
                ? null
                : IconButton(
                    onPressed: onClear,
                    icon: const Icon(
                      Icons.close_rounded,
                      color: _FestivalPalette.inkSoft,
                    ),
                  ),
            filled: true,
            fillColor: Colors.transparent,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: const BorderSide(
                color: _FestivalPalette.orange,
                width: 1.3,
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 18,
            ),
          ),
        ),
      ),
    );
  }
}

class _DiscoverFilterButton extends StatelessWidget {
  const _DiscoverFilterButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _DiscoverGlassButton(
      onTap: onTap,
      padding: EdgeInsets.symmetric(
        horizontal: MediaQuery.sizeOf(context).width < 390 ? 14 : 18,
        vertical: MediaQuery.sizeOf(context).width < 390 ? 14 : 18,
      ),
      child: const Icon(
        Icons.tune_rounded,
        color: _FestivalPalette.coral,
        size: 20,
      ),
    );
  }
}

class _DiscoverCategoryChip extends StatelessWidget {
  const _DiscoverCategoryChip({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: 240.ms,
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: active
              ? const LinearGradient(
                  colors: [_FestivalPalette.orange, _FestivalPalette.yellow],
                )
              : null,
          color: active ? null : _FestivalPalette.paperSoft,
          border: Border.all(
            color: active
                ? AppTheme.accentPink.withValues(alpha: 0.4)
                : _FestivalPalette.line,
          ),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: AppTheme.brandPrimary.withValues(alpha: 0.22),
                    blurRadius: 18,
                    offset: Offset(0, 10),
                  ),
                ]
              : const [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: active ? _FestivalPalette.ink : _FestivalPalette.coral,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: active ? _FestivalPalette.ink : _FestivalPalette.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DiscoverFeedChip extends StatelessWidget {
  const _DiscoverFeedChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: 220.ms,
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: active ? _FestivalPalette.blue : _FestivalPalette.paperSoft,
          border: Border.all(
            color: active
                ? AppTheme.accentSky.withValues(alpha: 0.4)
                : _FestivalPalette.line,
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: active ? Colors.white : _FestivalPalette.inkSoft,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _DiscoverFilterChip extends StatelessWidget {
  const _DiscoverFilterChip({
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: AnimatedContainer(
        duration: 220.ms,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: active ? _FestivalPalette.coral : _FestivalPalette.paperSoft,
          border: Border.all(
            color: active
                ? AppTheme.accentPink.withValues(alpha: 0.4)
                : _FestivalPalette.line,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 15,
                color: active ? Colors.white : _FestivalPalette.inkSoft,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: active ? Colors.white : _FestivalPalette.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DiscoverPageIndicator extends StatelessWidget {
  const _DiscoverPageIndicator({required this.itemCount, required this.page});

  final int itemCount;
  final double page;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(itemCount, (index) {
        final active = (page - index).abs() < 0.5;
        return AnimatedContainer(
          duration: 220.ms,
          curve: Curves.easeOutCubic,
          width: active ? 28 : 10,
          height: 10,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: active
                ? const LinearGradient(
                    colors: [_FestivalPalette.orange, _FestivalPalette.yellow],
                  )
                : null,
            color: active ? null : const Color(0x33000000),
          ),
        );
      }),
    );
  }
}

class _DiscoverInlineActionButton extends StatelessWidget {
  const _DiscoverInlineActionButton({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 390;
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: _FestivalPalette.ink,
        backgroundColor: _FestivalPalette.yellow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        side: BorderSide(color: AppTheme.accentPink.withValues(alpha: 0.4)),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 9 : 10,
        ),
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: const Icon(Icons.arrow_outward_rounded, size: 16),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

class _DiscoverEditorialActionButton extends StatelessWidget {
  const _DiscoverEditorialActionButton({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 390;
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: _FestivalPalette.ink,
        backgroundColor: _FestivalPalette.paperSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: _FestivalPalette.line),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 9 : 10,
        ),
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: const Icon(Icons.arrow_outward_rounded, size: 16),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

class _DiscoverEmptyCard extends StatelessWidget {
  const _DiscoverEmptyCard({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _FestivalPalette.paperSoft,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _FestivalPalette.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14141414),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: _FestivalPalette.ink,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _FestivalPalette.inkSoft,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscoverFeedSkeleton extends StatelessWidget {
  const _DiscoverFeedSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(2, (index) {
        return const Padding(
          padding: EdgeInsets.only(bottom: 24),
          child: PremiumEventCardShimmer(),
        );
      }),
    );
  }
}

class ShimmerBox extends StatefulWidget {
  final double width;
  final double height;
  final BorderRadius borderRadius;

  const ShimmerBox({
    super.key,
    required this.width,
    required this.height,
    required this.borderRadius,
  });

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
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
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius,
            gradient: LinearGradient(
              begin: Alignment(-1.0 + (_controller.value * 2), -0.3),
              end: Alignment(1.0 + (_controller.value * 2), 0.3),
              colors: [
                Colors.white.withOpacity(0.04),
                Colors.white.withOpacity(0.10),
                Colors.white.withOpacity(0.04),
              ],
              stops: const [0.1, 0.45, 0.9],
            ),
          ),
        );
      },
    );
  }
}

class PremiumEventCardShimmer extends StatelessWidget {
  const PremiumEventCardShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 420,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        color: Colors.white.withOpacity(0.03),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Stack(
        children: [
          ShimmerBox(
            width: double.infinity,
            height: double.infinity,
            borderRadius: BorderRadius.circular(32),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ShimmerBox(
                      width: 100,
                      height: 34,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    const SizedBox(width: 10),
                    ShimmerBox(
                      width: 90,
                      height: 34,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                ShimmerBox(
                  width: 180,
                  height: 22,
                  borderRadius: BorderRadius.circular(10),
                ),
                const SizedBox(height: 10),
                ShimmerBox(
                  width: 140,
                  height: 16,
                  borderRadius: BorderRadius.circular(10),
                ),
                const SizedBox(height: 22),
                ShimmerBox(
                  width: double.infinity,
                  height: 56,
                  borderRadius: BorderRadius.circular(18),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroParallaxEventCard extends StatefulWidget {
  final String title;
  final String venue;
  final String city;
  final String dateText;
  final String priceText;
  final String category;
  final String? imageUrl;
  final String heroTag;
  final double height;
  final VoidCallback onTap;

  const _HeroParallaxEventCard({
    required this.title,
    required this.venue,
    required this.city,
    required this.dateText,
    required this.priceText,
    required this.category,
    required this.imageUrl,
    required this.heroTag,
    required this.onTap,
    this.height = 420,
  });

  @override
  State<_HeroParallaxEventCard> createState() => _HeroParallaxEventCardState();
}

class _HeroParallaxEventCardState extends State<_HeroParallaxEventCard> {
  double _dx = 0;
  double _dy = 0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return MouseRegion(
          onHover: (e) {
            final x = (e.localPosition.dx / constraints.maxWidth) - 0.5;
            final y = (e.localPosition.dy / constraints.maxHeight) - 0.5;
            setState(() {
              _dx = x.clamp(-0.5, 0.5) * 10;
              _dy = y.clamp(-0.5, 0.5) * 8;
            });
          },
          onExit: (_) => setState(() {
            _dx = 0;
            _dy = 0;
          }),
          child: GestureDetector(
            onPanUpdate: (details) {
              // Add touch support for tilt
              final x = (details.localPosition.dx / constraints.maxWidth) - 0.5;
              final y = (details.localPosition.dy / constraints.maxHeight) - 0.5;
              setState(() {
                _dx = x.clamp(-0.5, 0.5) * 12;
                _dy = y.clamp(-0.5, 0.5) * 10;
              });
            },
            onPanEnd: (_) => setState(() {
              _dx = 0;
              _dy = 0;
            }),
            // onTap handled by PremiumEventCard below — avoid double push
            child: Hero(
              tag: widget.heroTag,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                transform: Matrix4.identity()
                  ..translate(_dx, _dy)
                  ..scale(1.01),
                child: Stack(
                  children: [
                    PremiumEventCard(
                      title: widget.title,
                      venue: widget.venue,
                      city: widget.city,
                      dateText: widget.dateText,
                      priceText: widget.priceText,
                      category: widget.category,
                      imageUrl: widget.imageUrl,
                      height: widget.height,
                      onTap: widget.onTap,
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(32),
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Colors.white.withOpacity(0.06),
                                Colors.transparent,
                                const Color(0xFF8B5CF6).withOpacity(0.08),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BackgroundAura extends StatelessWidget {
  const _BackgroundAura();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF090909), AppTheme.background, Color(0xFF111111)],
        ),
      ),
      child: Stack(
        children: const [
          Positioned(
            top: -90,
            left: -70,
            child: _GlowCircle(size: 260, color: Color(0x18C8FF2E)),
          ),
          Positioned(
            top: 140,
            right: -60,
            child: _GlowCircle(size: 210, color: Color(0x14E7FF7A)),
          ),
          Positioned(
            bottom: -80,
            right: -80,
            child: _GlowCircle(size: 280, color: Color(0x14C8FF2E)),
          ),
        ],
      ),
    );
  }
}

class _GlowCircle extends StatelessWidget {
  const _GlowCircle({required this.size, required this.color});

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

class _GradientActionButton extends StatelessWidget {
  const _GradientActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            colors: [AppTheme.brandPrimary, AppTheme.brandGradientEnd],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33C8FF2E),
              blurRadius: 16,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: AppTheme.brandPrimaryDark),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: AppTheme.brandPrimaryDark,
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
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.error.withValues(alpha: 0.22)),
      ),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: AppTheme.error,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String message;
  final String actionLabel;
  final Future<void> Function() onAction;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < 520;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: _FestivalPalette.paperWarm,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0x44A6471A)),
          ),
          child: stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline,
                          color: _FestivalPalette.coral,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            message,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: _FestivalPalette.ink,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: () {
                        onAction();
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: _FestivalPalette.coral,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(actionLabel),
                    ),
                  ],
                )
              : Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      color: _FestivalPalette.coral,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        message,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: _FestivalPalette.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () {
                        onAction();
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: _FestivalPalette.coral,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        visualDensity: VisualDensity.compact,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(actionLabel),
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _FeaturedEventCard extends StatelessWidget {
  const _FeaturedEventCard({
    required this.event,
    required this.heroTag,
    this.imageUrl,
    required this.palette,
    required this.dateLabel,
    required this.locationLabel,
    required this.priceLabel,
    required this.focusFactor,
    required this.onPrimaryAction,
    required this.primaryLabel,
  });

  final Map<String, dynamic> event;
  final String heroTag;
  final String? imageUrl;
  final List<Color> palette;
  final String dateLabel;
  final String locationLabel;
  final String priceLabel;
  final double focusFactor;
  final VoidCallback onPrimaryAction;
  final String primaryLabel;

  @override
  Widget build(BuildContext context) {
    final title = (event['name'] ?? '--').toString();
    final category = (event['type'] ?? 'EVENTO').toString().toUpperCase();
    final venue = (event['place']?['name'] ?? 'Lugar por confirmar').toString();
    final city = (event['place']?['city'] ?? '--').toString();

    return PremiumEventCard(
      title: title,
      venue: venue,
      city: city,
      dateText: dateLabel,
      priceText: priceLabel,
      category: category,
      imageUrl: imageUrl,
      height: 440,
      onTap: onPrimaryAction,
    );
  }
}


class _DiscoverSurfaceBadge extends StatelessWidget {
  const _DiscoverSurfaceBadge({
    required this.label,
    required this.icon,
    this.inverted = false,
  });

  final String label;
  final IconData icon;
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: inverted
            ? _FestivalPalette.paperSoft.withValues(alpha: 0.92)
            : _FestivalPalette.paperWarm,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: inverted ? const Color(0x55A6471A) : _FestivalPalette.line,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: inverted ? _FestivalPalette.ink : _FestivalPalette.coral,
            size: 14,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _FestivalPalette.ink,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscoverMetaLine extends StatelessWidget {
  const _DiscoverMetaLine({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: _FestivalPalette.coral, size: 16),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _FestivalPalette.inkSoft,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 36,
            width: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFF5F7FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: const Color(0xFF5A32CC)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF64748B),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: const Color(0xFF0F172A),
                    fontWeight: FontWeight.w600,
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

class _DiscoverEventGridCard extends StatelessWidget {
  const _DiscoverEventGridCard({
    required this.event,
    required this.heroTag,
    required this.imageUrl,
    required this.palette,
    required this.dateLabel,
    required this.locationLabel,
    required this.priceLabel,
    required this.action,
    required this.reverseLayout,
    required this.favorite,
    required this.onFavoriteTap,
    required this.onTap,
  });

  final Map<String, dynamic> event;
  final String heroTag;
  final String? imageUrl;
  final List<Color> palette;
  final String dateLabel;
  final String locationLabel;
  final String priceLabel;
  final Widget action;
  final bool reverseLayout;
  final bool favorite;
  final VoidCallback onFavoriteTap;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = (event['name'] ?? '--').toString();
    final category = (event['type'] ?? 'EVENTO').toString().toUpperCase();
    final status = (event['status'] ?? '--').toString().toUpperCase();
    final accent = palette.length > 1 ? palette[1] : const Color(0xFFD6A45A);

    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < 430;
        final compact = constraints.maxWidth < 620;
        final imageWidth = stacked
            ? 148.0
            : compact
            ? 106.0
            : 132.0;
        final imageHeight = stacked
            ? 184.0
            : compact
            ? 132.0
            : 160.0;
        final panelRadius = BorderRadius.only(
          topLeft: Radius.circular(reverseLayout ? 22 : 34),
          topRight: Radius.circular(reverseLayout ? 34 : 22),
          bottomLeft: const Radius.circular(26),
          bottomRight: const Radius.circular(36),
        );

        final media = Hero(
          tag: heroTag,
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: imageWidth,
              height: imageHeight,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: palette,
                ),
                border: Border.all(color: const Color(0x77E5C58B), width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.22),
                    blurRadius: 24,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (imageUrl != null && imageUrl!.isNotEmpty)
                      Image.network(
                        imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.06),
                              Colors.black.withValues(alpha: 0.16),
                              Colors.black.withValues(alpha: 0.46),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        final infoPanel = Container(
          width: double.infinity,
          constraints: BoxConstraints(
            minHeight: stacked
                ? 0
                : compact
                ? 154
                : 172,
          ),
          padding: EdgeInsets.fromLTRB(
            compact ? 14 : 18,
            compact ? 14 : 16,
            compact ? 14 : 18,
            compact ? 14 : 16,
          ),
          decoration: BoxDecoration(
            color: _FestivalPalette.paperSoft,
            borderRadius: panelRadius,
            border: Border.all(color: const Color(0x44A6471A)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x12141414),
                blurRadius: 16,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _DiscoverSurfaceBadge(
                          label: category,
                          icon: Icons.auto_awesome_rounded,
                          inverted: true,
                        ),
                        _DiscoverSurfaceBadge(
                          label: status,
                          icon: Icons.bolt_rounded,
                          inverted: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  _FavoriteToggleButton(
                    active: favorite,
                    onTap: onFavoriteTap,
                    compact: true,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                dateLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: _FestivalPalette.coral,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                maxLines: stacked ? 3 : 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: _FestivalPalette.ink,
                  fontWeight: FontWeight.w800,
                  height: 1.02,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                locationLabel,
                maxLines: stacked ? 3 : 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: _FestivalPalette.inkSoft,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _FestivalPalette.yellow.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0x55A6471A)),
                    ),
                    child: Text(
                      priceLabel,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _FestivalPalette.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  action,
                ],
              ),
            ],
          ),
        );

        final content = stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(alignment: Alignment.centerLeft, child: media),
                  const SizedBox(height: 16),
                  infoPanel,
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: reverseLayout
                    ? [
                        Expanded(child: infoPanel),
                        const SizedBox(width: 14),
                        media,
                      ]
                    : [
                        media,
                        const SizedBox(width: 14),
                        Expanded(child: infoPanel),
                      ],
              );

        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(compact ? 30 : 34),
            onTap: onTap,
            child: Ink(
              padding: EdgeInsets.all(compact ? 14 : 18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(compact ? 30 : 34),
                color: _FestivalPalette.paper,
                border: Border.all(color: const Color(0x44A6471A)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x12141414),
                    blurRadius: 24,
                    offset: Offset(0, 16),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  if (!stacked)
                    Positioned(
                      top: compact ? 18 : 22,
                      left: reverseLayout ? 10 : null,
                      right: reverseLayout ? null : 10,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 2,
                            height: compact ? 24 : 34,
                            color: _FestivalPalette.coral.withValues(
                              alpha: 0.55,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            width: 32,
                            height: 2,
                            color: _FestivalPalette.coral.withValues(
                              alpha: 0.55,
                            ),
                          ),
                        ],
                      ),
                    ),
                  content,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HomePosterEventCard extends StatelessWidget {
  const _HomePosterEventCard({
    required this.event,
    required this.heroTag,
    required this.imageUrl,
    required this.palette,
    required this.dateLabel,
    required this.cityLabel,
    required this.favorite,
    required this.onFavoriteTap,
    required this.onTap,
  });

  final Map<String, dynamic> event;
  final String heroTag;
  final String? imageUrl;
  final List<Color> palette;
  final String dateLabel;
  final String cityLabel;
  final bool favorite;
  final VoidCallback onFavoriteTap;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = (event['name'] ?? '--').toString();
    final category = (event['type'] ?? 'EVENTO').toString().toUpperCase();
    final venue = (event['place']?['name'] ?? 'Lugar por confirmar').toString();

    return PremiumEventCard(
      title: title,
      venue: venue,
      city: cityLabel,
      dateText: dateLabel,
      priceText: (event['price'] ?? 'Gratis').toString(),
      category: category,
      imageUrl: imageUrl,
      height: 280,
      isFavorite: favorite,
      onFavoriteTap: onFavoriteTap,
      onTap: onTap,
    );
  }
}

class _HomeUpcomingEventCard extends StatelessWidget {
  const _HomeUpcomingEventCard({
    required this.event,
    required this.heroTag,
    required this.imageUrl,
    required this.palette,
    required this.dateLabel,
    required this.locationLabel,
    required this.primaryLabel,
    required this.favorite,
    required this.onFavoriteTap,
    required this.onPrimaryTap,
    required this.onTap,
  });

  final Map<String, dynamic> event;
  final String heroTag;
  final String? imageUrl;
  final List<Color> palette;
  final String dateLabel;
  final String locationLabel;
  final String primaryLabel;
  final bool favorite;
  final VoidCallback onFavoriteTap;
  final VoidCallback onPrimaryTap;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = (event['name'] ?? '--').toString();
    final priceLabel =
        (event['ticketPrice'] ?? event['price'] ?? event['amount'])
            ?.toString()
            .isNotEmpty ==
        true;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _FestivalPalette.paperSoft,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: _FestivalPalette.line),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x12141414),
                  blurRadius: 20,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Hero(
                  tag: heroTag,
                  child: Material(
                    color: Colors.transparent,
                    child: Container(
                      width: 108,
                      height: 132,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: palette,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (imageUrl != null && imageUrl!.isNotEmpty)
                              Image.network(
                                imageUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    const SizedBox.shrink(),
                              ),
                            Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.black.withValues(alpha: 0.05),
                                      Colors.black.withValues(alpha: 0.18),
                                      Colors.black.withValues(alpha: 0.58),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const Align(
                              alignment: Alignment.bottomCenter,
                              child: Padding(
                                padding: EdgeInsets.only(bottom: 14),
                                child: Icon(
                                  Icons.graphic_eq_rounded,
                                  color: _FestivalPalette.paperSoft,
                                  size: 28,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: _FestivalPalette.ink,
                                    fontWeight: FontWeight.w800,
                                    height: 1.08,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _FavoriteToggleButton(
                            active: favorite,
                            onTap: onFavoriteTap,
                            compact: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _DiscoverMetaLine(
                        icon: Icons.schedule_outlined,
                        label: dateLabel,
                      ),
                      const SizedBox(height: 6),
                      _DiscoverMetaLine(
                        icon: Icons.place_outlined,
                        label: locationLabel,
                      ),
                      if (priceLabel) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Agenda premium',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: _FestivalPalette.coral,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: _DiscoverInlineActionButton(
                          onPressed: onPrimaryTap,
                          label: primaryLabel,
                        ),
                      ),
                    ],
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

class _FavoriteToggleButton extends StatelessWidget {
  const _FavoriteToggleButton({
    required this.active,
    required this.onTap,
    this.compact = false,
  });

  final bool active;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 34.0 : 40.0;
    final iconSize = compact ? 18.0 : 20.0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Ink(
          height: size,
          width: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? _FestivalPalette.coral
                : _FestivalPalette.paperSoft.withValues(alpha: 0.94),
            border: Border.all(
              color: active
                  ? AppTheme.accentPink.withValues(alpha: 0.4)
                  : _FestivalPalette.line,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Icon(
            active ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: active ? Colors.white : _FestivalPalette.inkSoft,
            size: iconSize,
          ),
        ),
      ),
    );
  }
}

class _EventDetailPage extends StatefulWidget {
  const _EventDetailPage({
    required this.event,
    required this.heroTag,
    required this.imageUrl,
    required this.palette,
    required this.category,
    required this.dateLabel,
    required this.siteName,
    required this.locationLabel,
    required this.cityLabel,
    required this.siteLatitude,
    required this.siteLongitude,
    required this.siteMapsUrl,
    required this.priceLabel,
    required this.description,
    required this.organizerLabel,
    required this.helperMessage,
    required this.actionLabel,
    required this.isFavorite,
    required this.relatedEvents,
    required this.onToggleFavorite,
    required this.onPrimaryAction,
    required this.onOpenRelatedEvent,
    required this.onToggleRelatedFavorite,
    required this.isRelatedFavorite,
    required this.relatedDateLabel,
    required this.relatedCityLabel,
    required this.relatedPalette,
    required this.relatedImageUrl,
    required this.relatedHeroTag,
  });

  final Map<String, dynamic> event;
  final String heroTag;
  final String? imageUrl;
  final List<Color> palette;
  final String category;
  final String dateLabel;
  final String siteName;
  final String locationLabel;
  final String cityLabel;
  final double? siteLatitude;
  final double? siteLongitude;
  final String? siteMapsUrl;
  final String priceLabel;
  final String description;
  final String organizerLabel;
  final String helperMessage;
  final String? actionLabel;
  final bool isFavorite;
  final List<Map<String, dynamic>> relatedEvents;
  final VoidCallback onToggleFavorite;
  final Future<void> Function() onPrimaryAction;
  final Future<void> Function(Map<String, dynamic>) onOpenRelatedEvent;
  final Future<void> Function(Map<String, dynamic>) onToggleRelatedFavorite;
  final bool Function(Map<String, dynamic>) isRelatedFavorite;
  final String Function(Map<String, dynamic>) relatedDateLabel;
  final String Function(Map<String, dynamic>) relatedCityLabel;
  final List<Color> Function(Map<String, dynamic>) relatedPalette;
  final String? Function(Map<String, dynamic>) relatedImageUrl;
  final String Function(Map<String, dynamic>) relatedHeroTag;

  @override
  State<_EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends State<_EventDetailPage> {
  static String _formatAttendeeCount(int count) {
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return count.toString();
  }

  @override
  Widget build(BuildContext context) {
    final title = (widget.event['name'] ?? 'Evento').toString();
    final attendeeRaw = widget.event['attendeeCount'] ??
        widget.event['participants'] ??
        widget.event['joined'] ??
        widget.event['attendees'];
    final attendeeInt = attendeeRaw is int
        ? attendeeRaw
        : int.tryParse(attendeeRaw?.toString() ?? '') ?? 0;
    final attendeeLabel = _formatAttendeeCount(attendeeInt);

    // Force light theme so every widget in this page uses light defaults,
    // avoiding the dark-theme bleed-through from the parent app.
    return Theme(
      data: ThemeData.light(useMaterial3: true).copyWith(
        dividerColor: const Color(0xFFEAEAEA),
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F7FA),
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: Padding(
            padding: const EdgeInsets.all(8),
            child: Material(
              color: Colors.white.withValues(alpha: 0.88),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.pop(context),
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(Icons.arrow_back_rounded,
                      color: Colors.black87, size: 20),
                ),
              ),
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12, top: 8, bottom: 8),
              child: Material(
                color: widget.isFavorite
                    ? const Color(0xFFFF3B5C)
                    : Colors.white.withValues(alpha: 0.88),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: widget.onToggleFavorite,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      widget.isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: widget.isFavorite
                          ? Colors.white
                          : const Color(0xFFFF3B5C),
                      size: 20,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: EdgeInsets.zero,
          physics: const BouncingScrollPhysics(),
          children: [
            // ── Hero image ───────────────────────────────────────────
            SizedBox(
              height: 300,
              width: double.infinity,
              child: Hero(
                tag: widget.heroTag,
                child: widget.imageUrl != null && widget.imageUrl!.isNotEmpty
                    ? Image.network(widget.imageUrl!, fit: BoxFit.cover)
                    : Container(color: widget.palette.first),
              ),
            ),

            // ── Content ──────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title + price pill
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            color: Color(0xFF0D0D0D),
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppTheme.accentOrange,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          widget.priceLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),
                  const Divider(),
                  const SizedBox(height: 10),

                  // People joined / category
                  Row(
                    children: [
                      if (attendeeInt > 0) ...[
                        SizedBox(
                          width: 80,
                          height: 28,
                          child: Stack(
                            children: List.generate(4, (i) {
                              const c = [
                                Color(0xFF6B5CE7),
                                Color(0xFFFF6B6B),
                                Color(0xFF4ECDC4),
                                Color(0xFFFFD93D),
                              ];
                              return Positioned(
                                left: i * 16.0,
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: c[i],
                                    border: Border.all(
                                        color: const Color(0xFFF7F7FA),
                                        width: 2),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Text(
                          attendeeInt > 0
                              ? '$attendeeLabel personas unidas'
                              : widget.category.toUpperCase(),
                          style: const TextStyle(
                            color: Color(0xFF6B6B6B),
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 16),

                  // Description
                  const Text(
                    'Descripción',
                    style: TextStyle(
                      color: Color(0xFF0D0D0D),
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _ExpandableText(
                    text: widget.description.trim().isEmpty
                        ? 'Sin descripción disponible.'
                        : widget.description,
                    maxLines: 3,
                  ),

                  const SizedBox(height: 20),
                  const Divider(),

                  // Location
                  _InfoRow(
                    icon: Icons.location_on_rounded,
                    title: widget.siteName,
                    subtitle: widget.locationLabel.trim().isNotEmpty
                        ? widget.locationLabel
                        : widget.cityLabel,
                    showChevron: widget.siteMapsUrl != null,
                    onTap: widget.siteMapsUrl != null ? () {} : null,
                  ),

                  const Divider(indent: 56),

                  // Date
                  _InfoRow(
                    icon: Icons.calendar_today_rounded,
                    title: widget.dateLabel,
                    subtitle: null,
                    showChevron: false,
                    onTap: null,
                  ),

                  const Divider(),
                  const SizedBox(height: 16),

                  // Maps
                  if (widget.siteLatitude != null &&
                      widget.siteLongitude != null) ...[
                    const Text(
                      'Ubicación',
                      style: TextStyle(
                        color: Color(0xFF0D0D0D),
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _EventDetailMapCard(
                      siteName: widget.siteName,
                      cityLabel: widget.cityLabel,
                      locationLabel: widget.locationLabel,
                      latitude: widget.siteLatitude,
                      longitude: widget.siteLongitude,
                      mapsUrl: widget.siteMapsUrl,
                    ),
                    const SizedBox(height: 24),
                  ],

                  // Related events
                  if (widget.relatedEvents.isNotEmpty) ...[
                    const Text(
                      'Eventos relacionados',
                      style: TextStyle(
                        color: Color(0xFF0D0D0D),
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 246,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: widget.relatedEvents.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final item = widget.relatedEvents[index];
                          return SizedBox(
                            width: 192,
                            child: _EventSimilarCard(
                              event: item,
                              heroTag: widget.relatedHeroTag(item),
                              imageUrl: widget.relatedImageUrl(item),
                              palette: widget.relatedPalette(item),
                              dateLabel: widget.relatedDateLabel(item),
                              cityLabel: widget.relatedCityLabel(item),
                              isFavorite: widget.isRelatedFavorite(item),
                              onFavoriteTap: () =>
                                  widget.onToggleRelatedFavorite(item),
                              onTap: () =>
                                  widget.onOpenRelatedEvent(item),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ],
        ),

        // ── Buy button ──────────────────────────────────────────────
        bottomNavigationBar: widget.actionLabel == null
            ? null
            : Container(
                color: const Color(0xFFF7F7FA),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                child: GestureDetector(
                  onTap: widget.onPrimaryAction,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      color: const Color(0xFF0D0D0D),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x30000000),
                          blurRadius: 16,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        '${widget.actionLabel} ${widget.priceLabel}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

// ── Expandable description text ────────────────────────────────────────────
class _ExpandableText extends StatefulWidget {
  const _ExpandableText({required this.text, this.maxLines = 3});

  final String text;
  final int maxLines;

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 220),
          crossFadeState:
              _expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          firstChild: Text(
            widget.text,
            maxLines: widget.maxLines,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF4A4A4A),
              fontSize: 14,
              height: 1.6,
            ),
          ),
          secondChild: Text(
            widget.text,
            style: const TextStyle(
              color: Color(0xFF4A4A4A),
              fontSize: 14,
              height: 1.6,
            ),
          ),
        ),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: () => setState(() => _expanded = !_expanded),
          child: Text(
            _expanded ? 'Show less' : 'Read more',
            style: TextStyle(
              color: AppTheme.accentOrange,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

// ── Info row (location / date) ─────────────────────────────────────────────
class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.showChevron = false,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool showChevron;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppTheme.accentOrange.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppTheme.accentOrange, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Color(0xFF0D0D0D),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        color: Color(0xFF6B6B6B),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (showChevron)
              const Icon(Icons.chevron_right_rounded,
                  color: Color(0xFF9E9E9E), size: 22),
          ],
        ),
      ),
    );
  }
}

// ── Legacy chip (kept for other usages) ───────────────────────────────────
class _EventDetailMetaChip extends StatelessWidget {
  const _EventDetailMetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _FestivalPalette.paper,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _FestivalPalette.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: _FestivalPalette.coral),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: _FestivalPalette.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EventDetailFactCard extends StatelessWidget {
  const _EventDetailFactCard({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _FestivalPalette.paperSoft,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _FestivalPalette.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10141414),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: -12,
            right: -8,
            child: Opacity(
              opacity: 0.78,
              child: _FestivalStripeCircle(
                size: 58,
                baseColor: _FestivalPalette.yellow,
                stripeColor: _FestivalPalette.paperSoft,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 46,
                  width: 46,
                  decoration: BoxDecoration(
                    color: _FestivalPalette.paperWarm,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _FestivalPalette.line),
                  ),
                  child: Icon(icon, color: _FestivalPalette.coral, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: _FestivalPalette.inkSoft,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        value,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: _FestivalPalette.ink,
                          fontWeight: FontWeight.w800,
                          height: 1.4,
                        ),
                      ),
                    ],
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

class _EventDetailMapCard extends StatelessWidget {
  const _EventDetailMapCard({
    required this.siteName,
    required this.cityLabel,
    required this.locationLabel,
    required this.latitude,
    required this.longitude,
    required this.mapsUrl,
  });

  final String siteName;
  final String cityLabel;
  final String locationLabel;
  final double? latitude;
  final double? longitude;
  final String? mapsUrl;

  Future<void> _openMaps() async {
    final url = mapsUrl;
    if (url == null || url.isEmpty) {
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null) {
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final hasCoords = latitude != null && longitude != null;
    final hasMapsUrl = mapsUrl != null && mapsUrl!.isNotEmpty;

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        color: _FestivalPalette.paperSoft,
        border: Border.all(color: _FestivalPalette.line),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12141414),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(30),
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  _FestivalPalette.paperWarm,
                  _FestivalPalette.paperSoft,
                ],
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: _FestivalPalette.orange,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    Icons.place_rounded,
                    color: _FestivalPalette.ink,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        siteName,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: _FestivalPalette.ink,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        cityLabel,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: _FestivalPalette.inkSoft,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const _DiscoverSurfaceBadge(
                  label: 'Lugar',
                  icon: Icons.place_outlined,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  locationLabel,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: _FestivalPalette.ink,
                    fontWeight: FontWeight.w700,
                    height: 1.65,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _EventDetailMetaChip(
                      icon: Icons.location_city_outlined,
                      label: cityLabel,
                    ),
                    if (hasCoords)
                      _EventDetailMetaChip(
                        icon: Icons.explore_outlined,
                        label:
                            '${latitude!.toStringAsFixed(4)}, ${longitude!.toStringAsFixed(4)}',
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                if (hasCoords)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _FestivalPalette.paper,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _FestivalPalette.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Coordenadas reales',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: _FestivalPalette.ink,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${latitude!.toStringAsFixed(5)}, ${longitude!.toStringAsFixed(5)}',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: _FestivalPalette.inkSoft,
                                height: 1.5,
                              ),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _FestivalPalette.paper,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _FestivalPalette.line),
                    ),
                    child: Text(
                      hasMapsUrl
                          ? 'Este venue no tiene coordenadas visibles, pero si una ruta real para abrir en Google Maps.'
                          : 'Este venue aun no expone coordenadas ni enlace directo.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _FestivalPalette.inkSoft,
                        height: 1.55,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (hasMapsUrl) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: _HeroPrimaryButton(
                      label: hasCoords
                          ? 'Abrir en Google Maps'
                          : 'Abrir mapa del venue',
                      icon: Icons.map_outlined,
                      onTap: () {
                        _openMaps();
                      },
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

class _EventSimilarCard extends StatelessWidget {
  const _EventSimilarCard({
    required this.event,
    required this.heroTag,
    required this.imageUrl,
    required this.palette,
    required this.dateLabel,
    required this.cityLabel,
    required this.isFavorite,
    required this.onFavoriteTap,
    required this.onTap,
  });

  final Map<String, dynamic> event;
  final String heroTag;
  final String? imageUrl;
  final List<Color> palette;
  final String dateLabel;
  final String cityLabel;
  final bool isFavorite;
  final VoidCallback onFavoriteTap;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final title = (event['name'] ?? '--').toString();
    final category = (event['type'] ?? 'EVENTO').toString().toUpperCase();
    final venue = (event['place']?['name'] ?? 'Lugar por confirmar').toString();

    return PremiumEventCard(
      title: title,
      venue: venue,
      city: cityLabel,
      dateText: dateLabel,
      priceText: (event['price'] ?? 'Gratis').toString(),
      category: category,
      imageUrl: imageUrl,
      height: 246, // Match the parent height constraint
      isFavorite: isFavorite,
      onFavoriteTap: onFavoriteTap,
      onTap: onTap,
    );
  }
}

class _SiteMiniCard extends StatelessWidget {
  const _SiteMiniCard({
    required this.site,
    required this.palette,
    required this.onTap,
    this.imageUrl,
  });

  final Map<String, dynamic> site;
  final List<Color> palette;
  final VoidCallback onTap;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final name = (site['name'] ?? '--').toString();
    final ubication = (site['city'] ?? site['ubication'] ?? '--').toString();
    final direction = (site['address'] ?? site['direction'] ?? '--').toString();
    final capacity = (site['capacity'] ?? site['maxCapacity'] ?? site['aforo'])
        ?.toString();
    final status = (site['status'] ?? 'ACTIVE').toString().toUpperCase();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _FestivalPalette.paperSoft,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: _FestivalPalette.line),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x12141414),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SiteHeroVisual(
                    siteName: name,
                    city: ubication,
                    status: status,
                    imageUrl: imageUrl,
                    palette: palette,
                    height: 86,
                    compact: true,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: _FestivalPalette.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    ubication,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: _FestivalPalette.coral,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    direction,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: _FestivalPalette.inkSoft,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Icon(
                        Icons.groups_rounded,
                        size: 16,
                        color: _FestivalPalette.coral,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          capacity == null || capacity.isEmpty
                              ? 'Capacidad flexible'
                              : '$capacity personas',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: _FestivalPalette.inkSoft,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Ver lugar',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: _FestivalPalette.coral,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SiteHeroVisual extends StatelessWidget {
  const _SiteHeroVisual({
    required this.siteName,
    required this.city,
    required this.status,
    required this.palette,
    required this.height,
    this.imageUrl,
    this.compact = false,
  });

  final String siteName;
  final String city;
  final String status;
  final List<Color> palette;
  final double height;
  final String? imageUrl;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: palette,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imageUrl != null && imageUrl!.isNotEmpty)
              Image.network(
                imageUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: compact ? 0.12 : 0.08),
                      Colors.black.withValues(alpha: compact ? 0.38 : 0.54),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: -16,
              right: -18,
              child: Container(
                width: compact ? 86 : 124,
                height: compact ? 86 : 124,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            Positioned(
              bottom: compact ? -24 : -36,
              left: compact ? -18 : -26,
              child: Container(
                width: compact ? 90 : 130,
                height: compact ? 90 : 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(compact ? 14 : 18),
              child: compact
                  ? Row(
                      children: [
                        Container(
                          height: 50,
                          width: 50,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.10),
                            ),
                          ),
                          child: const Icon(
                            Icons.location_city_outlined,
                            color: Colors.white,
                          ),
                        ),
                        const Spacer(),
                        const _DiscoverSurfaceBadge(
                          label: 'Recinto',
                          icon: Icons.place_outlined,
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.place_outlined,
                                    color: Colors.white,
                                    size: 15,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Lugar destacado',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                status,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          siteName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          city,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(
                                color: Colors.white.withValues(alpha: 0.86),
                                fontWeight: FontWeight.w600,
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

class _LoginCtaCard extends StatelessWidget {
  const _LoginCtaCard({required this.onLogin, required this.onRegister});

  final Future<void> Function() onLogin;
  final Future<void> Function() onRegister;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            color: _FestivalPalette.paperSoft,
            border: Border.all(color: _FestivalPalette.line),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14141414),
                blurRadius: 22,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Stack(
            children: [
              const Positioned(
                top: -18,
                left: -14,
                child: Opacity(
                  opacity: 0.94,
                  child: _FestivalSunburst(
                    size: 92,
                    color: _FestivalPalette.orange,
                    rays: 13,
                  ),
                ),
              ),
              Positioned(
                right: -14,
                bottom: -10,
                child: Opacity(
                  opacity: 0.88,
                  child: _FestivalStripeCircle(
                    size: 86,
                    baseColor: _FestivalPalette.coral,
                    stripeColor: _FestivalPalette.yellow,
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.all(20),
                child: SizedBox.shrink(),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          height: 44,
                          width: 44,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: const LinearGradient(
                              colors: [
                                _FestivalPalette.blue,
                                _FestivalPalette.plum,
                              ],
                            ),
                          ),
                          child: const Icon(
                            Icons.auto_awesome_rounded,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Beneficios Carivent',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: _FestivalPalette.ink,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Guarda tus eventos y entra mas rapido',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: _FestivalPalette.ink,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Activa alertas, recupera favoritos y abre tus tickets sin perder el hilo del plan.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: _FestivalPalette.inkSoft,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _HeroPrimaryButton(
                          label: 'Iniciar sesion',
                          icon: Icons.login_rounded,
                          onTap: onLogin,
                        ),
                        _HeroSecondaryButton(
                          label: 'Crear cuenta',
                          onTap: onRegister,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TicketGuestPanel extends StatelessWidget {
  const _TicketGuestPanel({required this.onLogin, required this.onRegister});

  final Future<void> Function() onLogin;
  final Future<void> Function() onRegister;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 430;

        return ListView(
          padding: EdgeInsets.fromLTRB(
            compact ? 16 : 20,
            18,
            compact ? 16 : 20,
            132,
          ),
          physics: const BouncingScrollPhysics(),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(compact ? 28 : 32),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(compact ? 28 : 32),
                    color: _FestivalPalette.paperSoft,
                    border: Border.all(color: _FestivalPalette.line),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x16141414),
                        blurRadius: 28,
                        offset: Offset(0, 18),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      const Positioned(
                        top: -18,
                        left: -14,
                        child: Opacity(
                          opacity: 0.94,
                          child: _FestivalSunburst(
                            size: 92,
                            color: _FestivalPalette.orange,
                            rays: 13,
                          ),
                        ),
                      ),
                      Positioned(
                        right: -18,
                        top: 16,
                        child: Opacity(
                          opacity: 0.88,
                          child: _FestivalStripeCircle(
                            size: 92,
                            baseColor: _FestivalPalette.coral,
                            stripeColor: _FestivalPalette.yellow,
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.all(compact ? 20 : 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: _FestivalPalette.paperWarm,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: const Color(0x55A6471A),
                                ),
                              ),
                              child: Text(
                                'Wallet de eventos',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: _FestivalPalette.ink,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Tus tickets, QR y estados en una sola vista',
                              style:
                                  (compact
                                          ? Theme.of(
                                              context,
                                            ).textTheme.titleLarge
                                          : Theme.of(
                                              context,
                                            ).textTheme.headlineSmall)
                                      ?.copyWith(
                                        color: _FestivalPalette.ink,
                                        fontWeight: FontWeight.w800,
                                      ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Inicia sesion para guardar accesos activos, abrir tu QR en segundos y revisar el historial con una wallet mas ordenada.',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: _FestivalPalette.inkSoft,
                                    height: 1.5,
                                  ),
                            ),
                            const SizedBox(height: 18),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: const [
                                _GuestWalletFeaturePill(
                                  icon: Icons.qr_code_2_rounded,
                                  label: 'QR dinamico',
                                ),
                                _GuestWalletFeaturePill(
                                  icon: Icons.layers_outlined,
                                  label: 'Estados claros',
                                ),
                                _GuestWalletFeaturePill(
                                  icon: Icons.history_rounded,
                                  label: 'Historial ordenado',
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),
                            Container(
                              padding: EdgeInsets.all(compact ? 16 : 18),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(28),
                                color: _FestivalPalette.paper,
                                border: Border.all(
                                  color: _FestivalPalette.line,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x10141414),
                                    blurRadius: 18,
                                    offset: Offset(0, 10),
                                  ),
                                ],
                              ),
                              child: compact
                                  ? Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const _GuestWalletPreviewPill(
                                          icon: Icons.verified_rounded,
                                          label: 'Demo ticket',
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          'Carivent Night Sessions',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: _FestivalPalette.blue,
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          'Acceso listo para escanear',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                color: _FestivalPalette.ink,
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Sabado 8 Mar | 8:30 PM | Movistar Arena',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color: _FestivalPalette.inkSoft,
                                              ),
                                        ),
                                        const SizedBox(height: 16),
                                        Align(
                                          alignment: Alignment.centerLeft,
                                          child: Container(
                                            height: 90,
                                            width: 90,
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(24),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: AppTheme.accentSky
                                                      .withValues(alpha: 0.12),
                                                  blurRadius: 14,
                                                  offset: Offset(0, 8),
                                                ),
                                              ],
                                            ),
                                            alignment: Alignment.center,
                                            child: const Icon(
                                              Icons.qr_code_2_rounded,
                                              size: 48,
                                              color: AppTheme.accentSky,
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const _GuestWalletPreviewPill(
                                                icon: Icons.verified_rounded,
                                                label: 'Demo ticket',
                                              ),
                                              const SizedBox(height: 10),
                                              Text(
                                                'Carivent Night Sessions',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      color:
                                                          _FestivalPalette.blue,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                              ),
                                              const SizedBox(height: 8),
                                              Text(
                                                'Acceso listo para escanear',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleLarge
                                                    ?.copyWith(
                                                      color:
                                                          _FestivalPalette.ink,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                'Sabado 8 Mar | 8:30 PM | Movistar Arena',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodyMedium
                                                    ?.copyWith(
                                                      color: _FestivalPalette
                                                          .inkSoft,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        Container(
                                          height: 96,
                                          width: 96,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              26,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: AppTheme.accentSky
                                                    .withValues(alpha: 0.12),
                                                blurRadius: 14,
                                                offset: Offset(0, 8),
                                              ),
                                            ],
                                          ),
                                          alignment: Alignment.center,
                                          child: const Icon(
                                            Icons.qr_code_2_rounded,
                                            size: 54,
                                            color: AppTheme.accentSky,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                            const SizedBox(height: 16),
                            const _GuestWalletMiniInfoRow(),
                            const SizedBox(height: 20),
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              children: [
                                _GuestWalletActionButton(
                                  label: 'Iniciar sesion',
                                  icon: Icons.login_rounded,
                                  onTap: onLogin,
                                  primary: true,
                                ),
                                _GuestWalletActionButton(
                                  label: 'Crear cuenta',
                                  icon: Icons.person_add_alt_1_rounded,
                                  onTap: onRegister,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _GuestWalletFeaturePill extends StatelessWidget {
  const _GuestWalletFeaturePill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _FestivalPalette.paper,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _FestivalPalette.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: _FestivalPalette.blue),
          const SizedBox(width: 8),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _FestivalPalette.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _GuestWalletPreviewPill extends StatelessWidget {
  const _GuestWalletPreviewPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _FestivalPalette.paperWarm,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x44A6471A)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: _FestivalPalette.blue),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: _FestivalPalette.ink,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _GuestWalletMiniInfoRow extends StatelessWidget {
  const _GuestWalletMiniInfoRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: const [
        Expanded(
          child: _GuestWalletMiniInfoCard(
            icon: Icons.layers_outlined,
            label: 'Estados claros',
            accent: AppTheme.accentSky,
          ),
        ),
        SizedBox(width: 12),
        Expanded(
          child: _GuestWalletMiniInfoCard(
            icon: Icons.history_rounded,
            label: 'Historial vivo',
            accent: AppTheme.accentViolet,
          ),
        ),
      ],
    );
  }
}

class _GuestWalletMiniInfoCard extends StatelessWidget {
  const _GuestWalletMiniInfoCard({
    required this.icon,
    required this.label,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _FestivalPalette.paper,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _FestivalPalette.line),
      ),
      child: Row(
        children: [
          Container(
            height: 38,
            width: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 18, color: accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: _FestivalPalette.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GuestWalletActionButton extends StatelessWidget {
  const _GuestWalletActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
  });

  final String label;
  final IconData icon;
  final Future<void> Function() onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final style = primary
        ? FilledButton.styleFrom(
            backgroundColor: _FestivalPalette.yellow,
            foregroundColor: _FestivalPalette.ink,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          )
        : FilledButton.styleFrom(
            backgroundColor: _FestivalPalette.paper,
            foregroundColor: _FestivalPalette.ink,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: _FestivalPalette.line),
            ),
          );

    return FilledButton.icon(
      onPressed: () {
        onTap();
      },
      style: style,
      icon: Icon(icon, size: 18),
      label: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _WalletHeader extends StatelessWidget {
  const _WalletHeader({
    required this.displayName,
    required this.activeCount,
    required this.usedCount,
    required this.expiredCount,
    required this.nextEventLabel,
  });

  final String displayName;
  final int activeCount;
  final int usedCount;
  final int expiredCount;
  final String nextEventLabel;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            color: _FestivalPalette.paperSoft,
            border: Border.all(color: _FestivalPalette.line),
            boxShadow: const [
              BoxShadow(
                color: Color(0x16141414),
                blurRadius: 28,
                offset: Offset(0, 16),
              ),
            ],
          ),
          child: Stack(
            children: [
              const Positioned(
                top: -18,
                left: -16,
                child: Opacity(
                  opacity: 0.94,
                  child: _FestivalSunburst(
                    size: 108,
                    color: _FestivalPalette.orange,
                    rays: 14,
                  ),
                ),
              ),
              Positioned(
                right: -18,
                bottom: -12,
                child: Opacity(
                  opacity: 0.9,
                  child: _FestivalStripeCircle(
                    size: 108,
                    baseColor: _FestivalPalette.coral,
                    stripeColor: _FestivalPalette.yellow,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _FestivalPalette.paperWarm,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: const Color(0x55A6471A)),
                      ),
                      child: Text(
                        'Wallet de eventos',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: _FestivalPalette.ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Carivent',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: _FestivalPalette.inkSoft,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Hola ${displayName.split(' ').first}',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(
                            color: _FestivalPalette.ink,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _WalletHeaderPill(
                          icon: Icons.local_activity_outlined,
                          label: '$activeCount tickets activos',
                        ),
                        _WalletHeaderPill(
                          icon: Icons.schedule_outlined,
                          label: 'Proximo evento: $nextEventLabel',
                        ),
                        _WalletHeaderPill(
                          icon: Icons.history_rounded,
                          label: '$usedCount usados / $expiredCount vencidos',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WalletHeaderPill extends StatelessWidget {
  const _WalletHeaderPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 248),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: _FestivalPalette.paper,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _FestivalPalette.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: _FestivalPalette.coral),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: _FestivalPalette.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WalletStatCard extends StatelessWidget {
  const _WalletStatCard({
    required this.count,
    required this.label,
    required this.active,
    required this.color,
    required this.onTap,
  });

  final int count;
  final String label;
  final bool active;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: onTap,
      child: AnimatedContainer(
        duration: 240.ms,
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: active
              ? Color.lerp(_FestivalPalette.paperSoft, color, 0.18)
              : _FestivalPalette.paperSoft,
          border: Border.all(
            color: active
                ? color.withValues(alpha: 0.55)
                : _FestivalPalette.line,
          ),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.24),
                    blurRadius: 20,
                    offset: const Offset(0, 12),
                  ),
                ]
              : const [],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: count.toDouble()),
              duration: 550.ms,
              builder: (context, value, _) {
                return Text(
                  value.round().toString(),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: _FestivalPalette.ink,
                    fontWeight: FontWeight.w800,
                  ),
                );
              },
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: _FestivalPalette.inkSoft,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

DateTime? _walletTicketStartAt(Map<String, dynamic> ticket) {
  final event = ticket['event'];
  if (event is Map) {
    final raw = event['startTime'] ?? event['date'] ?? event['scheduledAt'];
    final parsed = DateTime.tryParse(raw?.toString() ?? '');
    if (parsed != null) {
      return parsed.toLocal();
    }
  }
  final fallback = ticket['startTime'] ?? ticket['createdAt'];
  return DateTime.tryParse(fallback?.toString() ?? '')?.toLocal();
}

String _walletTicketDateValue(Map<String, dynamic> ticket) {
  final date = _walletTicketStartAt(ticket);
  if (date == null) {
    return '--';
  }
  return DateFormat('dd MMM yyyy', 'es').format(date);
}

String _walletTicketTimeValue(Map<String, dynamic> ticket) {
  final date = _walletTicketStartAt(ticket);
  if (date == null) {
    return '--';
  }
  return DateFormat('hh:mm a', 'es').format(date).toUpperCase();
}

String _walletTicketGuestLabel(Map<String, dynamic> ticket) {
  final user = ticket['user'];
  if (user is Map) {
    for (final key in ['name', 'fullName', 'displayName']) {
      final value = user[key]?.toString().trim();
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }
    final firstName = user['firstName']?.toString().trim();
    final lastName = user['lastName']?.toString().trim();
    final fullName = [
      firstName,
      lastName,
    ].whereType<String>().where((part) => part.isNotEmpty).join(' ');
    if (fullName.isNotEmpty) {
      return fullName;
    }
    final email = user['email']?.toString().trim();
    if (email != null && email.isNotEmpty) {
      return email;
    }
  }
  return 'Invitado Carivent';
}

String _walletTicketSectionLabel(Map<String, dynamic> ticket) {
  for (final key in ['section', 'zone', 'sector', 'type']) {
    final value = ticket[key]?.toString().trim();
    if (value != null && value.isNotEmpty) {
      return value;
    }
  }
  final event = ticket['event'];
  if (event is Map) {
    final value = event['category']?.toString().trim();
    if (value != null && value.isNotEmpty) {
      return value;
    }
  }
  return 'General';
}

String _walletTicketSeatLabel(Map<String, dynamic> ticket) {
  for (final key in ['seat', 'seatNumber', 'place', 'rowSeat']) {
    final value = ticket[key]?.toString().trim();
    if (value != null && value.isNotEmpty) {
      return value;
    }
  }
  final id = ticket['id']?.toString().trim();
  if (id != null && id.isNotEmpty) {
    return id.padLeft(3, '0');
  }
  return 'Libre';
}

String _walletTicketReference(Map<String, dynamic> ticket) {
  final id = ticket['id']?.toString().trim();
  if (id == null || id.isEmpty) {
    return 'TKT-000';
  }
  return 'TKT-${id.padLeft(3, '0')}';
}

class _WalletTicketCard extends StatefulWidget {
  const _WalletTicketCard({
    required this.ticket,
    required this.qrCode,
    required this.paymentStatus,
    required this.dateLabel,
    required this.locationLabel,
    required this.addressLabel,
    required this.imageUrl,
    required this.palette,
    required this.focusFactor,
    required this.onTap,
  });

  final Map<String, dynamic> ticket;
  final String qrCode;
  final String paymentStatus;
  final String dateLabel;
  final String locationLabel;
  final String addressLabel;
  final String? imageUrl;
  final List<Color> palette;
  final double focusFactor;
  final VoidCallback onTap;

  @override
  State<_WalletTicketCard> createState() => _WalletTicketCardState();
}

class _WalletTicketCardState extends State<_WalletTicketCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flipController;
  bool _showBack = false;

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
  }

  @override
  void dispose() {
    _flipController.dispose();
    super.dispose();
  }

  void _toggleFlip() {
    if (_flipController.isAnimating) {
      return;
    }
    setState(() {
      _showBack = !_showBack;
    });
    if (_showBack) {
      _flipController.forward();
    } else {
      _flipController.reverse();
    }
  }

  Widget _buildFront(bool compact) {
    final holderName = _walletTicketGuestLabel(widget.ticket);
    final ticketDate = _walletTicketDateValue(widget.ticket);
    final ticketTime = _walletTicketTimeValue(widget.ticket);
    final sectionLabel = _walletTicketSectionLabel(widget.ticket);
    final seatLabel = _walletTicketSeatLabel(widget.ticket);
    final eventName =
        ((widget.ticket['event'] as Map?)?['name'] ?? 'Evento').toString();
    final radius = compact ? 26.0 : 30.0;
    final cutoutSize = compact ? 28.0 : 32.0;
    final accent = widget.palette.isNotEmpty
        ? widget.palette.first
        : AppTheme.brandPrimary;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.28),
            blurRadius: 36,
            spreadRadius: 0,
            offset: const Offset(0, 14),
          ),
          const BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── HEADER ────────────────────────────────────────────────
            SizedBox(
              height: compact ? 118.0 : 130.0,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (widget.imageUrl != null && widget.imageUrl!.isNotEmpty)
                    ColorFiltered(
                      colorFilter: ColorFilter.mode(
                        Colors.black.withValues(alpha: 0.38),
                        BlendMode.darken,
                      ),
                      child: Image.network(
                        widget.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: widget.palette,
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: widget.palette,
                        ),
                      ),
                    ),
                  // subtle overlay shimmer
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.40),
                        ],
                      ),
                    ),
                  ),
                  // event name + location at bottom-left
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          eventName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            height: 1.2,
                          ),
                        ),
                        if (widget.locationLabel.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_rounded,
                                size: 11,
                                color: Colors.white.withValues(alpha: 0.80),
                              ),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  widget.locationLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color:
                                        Colors.white.withValues(alpha: 0.80),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  // status badge
                  const Positioned(
                    top: 14,
                    left: 14,
                    child: _WalletStatusBadge(
                      label: 'ACTIVO',
                      color: AppTheme.accentTeal,
                    ),
                  ),
                ],
              ),
            ),

            // ── CONTENT ───────────────────────────────────────────────
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  compact ? 18 : 22,
                  compact ? 10 : 12,
                  compact ? 18 : 22,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Nombre + QR
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Nombre',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF9CA3AF),
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                holderName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: compact ? 15 : 16,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF111827),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (widget.qrCode.isNotEmpty)
                          Container(
                            height: compact ? 60 : 66,
                            width: compact ? 60 : 66,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFE5E7EB),
                                width: 1.5,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x12000000),
                                  blurRadius: 8,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: QrImageView(
                              data: widget.qrCode,
                              size: compact ? 52 : 58,
                              padding: EdgeInsets.zero,
                            ),
                          )
                        else
                          Icon(
                            Icons.qr_code_2_rounded,
                            size: compact ? 60 : 66,
                            color: const Color(0xFF9CA3AF),
                          ),
                      ],
                    ),
                    SizedBox(height: compact ? 10 : 12),
                    // Fecha + Hora
                    Row(
                      children: [
                        _buildTicketField('Fecha', ticketDate, compact),
                        const SizedBox(width: 12),
                        _buildTicketField('Hora', ticketTime, compact),
                      ],
                    ),
                    SizedBox(height: compact ? 8 : 10),
                    // Sección + Asiento
                    Row(
                      children: [
                        _buildTicketField('Sección', sectionLabel, compact),
                        const SizedBox(width: 12),
                        _buildTicketField('Asiento', seatLabel, compact),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // ── TEAR DIVIDER ──────────────────────────────────────────
            SizedBox(
              height: cutoutSize,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: _TicketDashDivider(
                      color: const Color(0xFFE5E7EB),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Transform.translate(
                        offset: Offset(-cutoutSize / 2, 0),
                        child: _TicketEdgeCutout(size: cutoutSize),
                      ),
                      Transform.translate(
                        offset: Offset(cutoutSize / 2, 0),
                        child: _TicketEdgeCutout(size: cutoutSize),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // ── BUTTON ────────────────────────────────────────────────
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 18 : 22,
                6,
                compact ? 18 : 22,
                compact ? 14 : 18,
              ),
              child: FilledButton(
                onPressed: widget.onTap,
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: EdgeInsets.symmetric(vertical: compact ? 11 : 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  'Guardar como imagen',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: compact ? 14 : 15,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTicketField(String label, String value, bool compact) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Color(0xFF9CA3AF),
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 12 : 13,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1F2937),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTicketBack(bool compact) {
    final event = widget.ticket['event'] as Map?;
    final eventName = (event?['name'] ?? 'Evento').toString();
    final quantity = widget.ticket['quantity'] ?? 1;
    final metaLabel = '${widget.dateLabel} - ${widget.locationLabel}';
    final ticketReference = _walletTicketReference(widget.ticket);
    final ticketDate = _walletTicketDateValue(widget.ticket);
    final ticketTime = _walletTicketTimeValue(widget.ticket);
    final sectionLabel = _walletTicketSectionLabel(widget.ticket);
    final radius = compact ? 26.0 : 30.0;
    final headerHeight = compact ? 104.0 : 120.0;
    final cutoutSize = compact ? 28.0 : 32.0;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius + 2),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppTheme.accentDeepViolet,
            widget.palette.first,
            AppTheme.accentIndigo,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.accentDeepViolet.withValues(
              alpha: 0.22 * widget.focusFactor,
            ),
            blurRadius: 32,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFFFFDFF),
                  Color(0xFFF3EDFF),
                  Color(0xFFEDE7FF),
                ],
              ),
              borderRadius: BorderRadius.circular(radius - 2),
              border: Border.all(color: Colors.white.withValues(alpha: 0.74)),
            ),
            child: Stack(
              children: [
                Positioned(
                  left: -cutoutSize / 2,
                  top: headerHeight - (cutoutSize / 2),
                  child: _TicketEdgeCutout(size: cutoutSize),
                ),
                Positioned(
                  right: -cutoutSize / 2,
                  top: headerHeight - (cutoutSize / 2),
                  child: _TicketEdgeCutout(size: cutoutSize),
                ),
                Column(
                  children: [
                    SizedBox(
                      height: headerHeight,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              widget.palette.first,
                              widget.palette.length > 1
                                  ? widget.palette[1]
                                  : AppTheme.brandGradientEnd,
                              AppTheme.accentDeepViolet,
                            ],
                          ),
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: compact ? 16 : 18,
                            vertical: compact ? 14 : 16,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const _WalletStatusBadge(
                                    label: 'QR LISTO',
                                    color: AppTheme.accentTeal,
                                  ),
                                  const Spacer(),
                                  Text(
                                    ticketReference,
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              Text(
                                'Escanea este pase en el ingreso',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                metaLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Colors.white.withValues(
                                        alpha: 0.86,
                                      ),
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          compact ? 16 : 18,
                          compact ? 18 : 20,
                          compact ? 16 : 18,
                          compact ? 16 : 18,
                        ),
                        child: Column(
                          children: [
                            _TicketDashDivider(
                              color: AppTheme.brandLavender.withValues(
                                alpha: 0.42,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Expanded(
                              child: Container(
                                width: double.infinity,
                                padding: EdgeInsets.all(compact ? 16 : 18),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(26),
                                  border: Border.all(
                                    color: AppTheme.brandLavender.withValues(
                                      alpha: 0.26,
                                    ),
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x10000000),
                                      blurRadius: 18,
                                      offset: Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  children: [
                                    Expanded(
                                      child: Center(
                                        child: Container(
                                          padding: const EdgeInsets.all(16),
                                          decoration: BoxDecoration(
                                            gradient: const LinearGradient(
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                              colors: [
                                                Color(0xFFFFFDFF),
                                                Color(0xFFF2ECFF),
                                              ],
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              26,
                                            ),
                                            border: Border.all(
                                              color: AppTheme.brandLavender
                                                  .withValues(alpha: 0.22),
                                            ),
                                          ),
                                          child: widget.qrCode.isEmpty
                                              ? Icon(
                                                  Icons.qr_code_2_rounded,
                                                  size: compact ? 118 : 144,
                                                  color: const Color(
                                                    0xFF261B44,
                                                  ),
                                                )
                                              : QrImageView(
                                                  data: widget.qrCode,
                                                  size: compact ? 118 : 144,
                                                  backgroundColor:
                                                      Colors.transparent,
                                                  eyeStyle: const QrEyeStyle(
                                                    eyeShape: QrEyeShape.square,
                                                    color: Color(0xFF261B44),
                                                  ),
                                                  dataModuleStyle:
                                                      const QrDataModuleStyle(
                                                        dataModuleShape:
                                                            QrDataModuleShape
                                                                .square,
                                                        color: Color(
                                                          0xFF261B44,
                                                        ),
                                                      ),
                                                ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      eventName,
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(
                                            color: const Color(0xFF241840),
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '$ticketDate - $ticketTime - $sectionLabel',
                                      textAlign: TextAlign.center,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: const Color(0xFF5D4C82),
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: _TicketMetaPill(
                                    icon: Icons.groups_2_outlined,
                                    label: 'x$quantity',
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton.tonal(
                                    onPressed: widget.onTap,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppTheme.brandPrimary
                                          .withValues(alpha: 0.12),
                                      foregroundColor: const Color(0xFF261B44),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 14,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                    ),
                                    child: const Text('Detalle'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 360;
        final borderRadius = BorderRadius.circular(compact ? 26 : 30);

        return ClipRRect(
          borderRadius: borderRadius,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _toggleFlip,
              borderRadius: borderRadius,
              child: AnimatedBuilder(
                animation: _flipController,
                builder: (context, _) {
                  final angle = _flipController.value * math.pi;
                  final showingBack = angle > math.pi / 2;

                  return Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0012)
                      ..rotateY(angle),
                    child: showingBack
                        ? Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.identity()..rotateY(math.pi),
                            child: _buildTicketBack(compact),
                          )
                        : _buildFront(compact),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WalletQrPoster extends StatelessWidget {
  const _WalletQrPoster({
    required this.qrCode,
    required this.title,
    required this.subtitle,
    this.imageUrl,
    this.compact = false,
    this.scale = 1,
    this.fullBleed = false,
  });

  static const _monoMatrix = <double>[
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];

  final String qrCode;
  final String title;
  final String subtitle;
  final String? imageUrl;
  final bool compact;
  final double scale;
  final bool fullBleed;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final posterWidth = fullBleed
            ? constraints.maxWidth
            : (compact ? 152.0 : 182.0) * scale;
        final posterHeight = fullBleed
            ? constraints.maxHeight
            : (compact ? 194.0 : 232.0) * scale;
        final qrSize = fullBleed
            ? math.min(constraints.maxWidth, constraints.maxHeight) * 0.34
            : (compact ? 86.0 : 112.0) * scale;
        final shellRadius = fullBleed
            ? (compact ? 26.0 : 30.0)
            : (compact ? 24.0 : 28.0) * scale;
        final innerRadius = fullBleed
            ? (compact ? 20.0 : 24.0)
            : (compact ? 18.0 : 22.0) * scale;
        final outerPadding = fullBleed ? 16.0 : 10.0 * scale;
        final headerHeight = fullBleed ? 112.0 : 72.0 * scale;

        return SizedBox(
          width: posterWidth,
          height: posterHeight,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFFFFDFF),
                  Color(0xFFF4EEFF),
                  Color(0xFFECE6FF),
                ],
              ),
              borderRadius: BorderRadius.circular(shellRadius),
              border: Border.all(
                color: AppTheme.brandLavender.withValues(alpha: 0.28),
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 22,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Padding(
              padding: EdgeInsets.all(outerPadding),
              child: Column(
                children: [
                  SizedBox(
                    height: headerHeight,
                    width: double.infinity,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(innerRadius),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  AppTheme.brandPrimary,
                                  AppTheme.brandGradientEnd,
                                  AppTheme.accentPink,
                                  AppTheme.accentSky,
                                ],
                              ),
                            ),
                          ),
                          if (imageUrl != null && imageUrl!.isNotEmpty)
                            ColorFiltered(
                              colorFilter: const ColorFilter.matrix(
                                _monoMatrix,
                              ),
                              child: Image.network(
                                imageUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    const SizedBox.shrink(),
                              ),
                            ),
                          Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.white.withValues(alpha: 0.14),
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.48),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.all(
                              fullBleed ? 16 : 12 * scale,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'CARIVENT PASS',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w900,
                                            ),
                                      ),
                                    ),
                                    Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 8 * scale,
                                        vertical: 5 * scale,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.18,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.18,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        'SCAN',
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                Text(
                                  title,
                                  maxLines: fullBleed ? 2 : 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 12 * scale),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(fullBleed ? 18 : 14 * scale),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(innerRadius),
                        border: Border.all(
                          color: AppTheme.brandLavender.withValues(alpha: 0.22),
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x10000000),
                            blurRadius: 16,
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Expanded(
                            child: Center(
                              child: Container(
                                padding: EdgeInsets.all(
                                  fullBleed ? 16 : 12 * scale,
                                ),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFFFFFDFF),
                                      Color(0xFFF2ECFF),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    fullBleed ? 28 : 22 * scale,
                                  ),
                                  border: Border.all(
                                    color: AppTheme.brandLavender.withValues(
                                      alpha: 0.2,
                                    ),
                                  ),
                                ),
                                child: qrCode.isEmpty
                                    ? Icon(
                                        Icons.qr_code_2_rounded,
                                        size: qrSize,
                                        color: const Color(0xFF261B44),
                                      )
                                    : QrImageView(
                                        data: qrCode,
                                        size: qrSize,
                                        backgroundColor: Colors.transparent,
                                        eyeStyle: const QrEyeStyle(
                                          eyeShape: QrEyeShape.square,
                                          color: Color(0xFF261B44),
                                        ),
                                        dataModuleStyle:
                                            const QrDataModuleStyle(
                                              dataModuleShape:
                                                  QrDataModuleShape.square,
                                              color: Color(0xFF261B44),
                                            ),
                                      ),
                              ),
                            ),
                          ),
                          SizedBox(height: 10 * scale),
                          Text(
                            subtitle,
                            textAlign: TextAlign.center,
                            maxLines: fullBleed ? 3 : 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: const Color(0xFF5D4C82),
                                  fontWeight: FontWeight.w700,
                                  height: 1.2,
                                ),
                          ),
                        ],
                      ),
                    ),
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

class _WalletFilterTabs extends StatelessWidget {
  const _WalletFilterTabs({
    required this.currentIndex,
    required this.onChanged,
  });

  final int currentIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const labels = ['Activos', 'Usados', 'Vencidos'];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final segmentWidth = (width - 8) / 3;

        return Container(
          height: 58,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: _FestivalPalette.paper,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: _FestivalPalette.line),
          ),
          child: Stack(
            children: [
              AnimatedPositioned(
                duration: 260.ms,
                curve: Curves.easeInOutCubic,
                left: segmentWidth * currentIndex,
                child: Container(
                  width: segmentWidth,
                  height: 50,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: const LinearGradient(
                      colors: [
                        _FestivalPalette.orange,
                        _FestivalPalette.coral,
                        _FestivalPalette.plum,
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                children: List.generate(labels.length, (index) {
                  final active = currentIndex == index;
                  return Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => onChanged(index),
                      child: Center(
                        child: Text(
                          labels[index],
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: active
                                    ? Colors.white
                                    : _FestivalPalette.inkSoft,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _WalletHistoryCard extends StatelessWidget {
  const _WalletHistoryCard({
    required this.ticket,
    required this.qrCode,
    required this.paymentStatus,
    required this.dateLabel,
    required this.locationLabel,
    required this.imageUrl,
    required this.palette,
    required this.status,
    required this.onTap,
  });

  final Map<String, dynamic> ticket;
  final String qrCode;
  final String paymentStatus;
  final String dateLabel;
  final String locationLabel;
  final String? imageUrl;
  final List<Color> palette;
  final _TicketStatus status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final event = ticket['event'] as Map?;
    final eventName = (event?['name'] ?? 'Evento').toString();
    final ticketDate = _walletTicketDateValue(ticket);
    final ticketTime = _walletTicketTimeValue(ticket);
    final ticketReference = _walletTicketReference(ticket);
    final (label, color) = switch (status) {
      _TicketStatus.active => ('ACTIVO', AppTheme.accentTeal),
      _TicketStatus.used => ('USADO', AppTheme.success),
      _TicketStatus.expired => ('VENCIDO', AppTheme.error),
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 400;
        final borderRadius = BorderRadius.circular(28);
        final miniQr = Container(
          height: compact ? 72 : 86,
          width: compact ? 72 : 86,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: AppTheme.brandLavender.withValues(alpha: 0.26),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x10000000),
                blurRadius: 16,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: qrCode.isEmpty
              ? const Icon(Icons.qr_code_2_rounded, color: Color(0xFF261B44))
              : QrImageView(
                  data: qrCode,
                  backgroundColor: Colors.white,
                  eyeStyle: const QrEyeStyle(
                    eyeShape: QrEyeShape.square,
                    color: Color(0xFF261B44),
                  ),
                  dataModuleStyle: const QrDataModuleStyle(
                    dataModuleShape: QrDataModuleShape.square,
                    color: Color(0xFF261B44),
                  ),
                ),
        );

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: borderRadius,
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                borderRadius: borderRadius,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppTheme.accentIndigo,
                    palette.first.withValues(alpha: 0.65),
                    AppTheme.accentDeepViolet,
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: palette.first.withValues(alpha: 0.18),
                    blurRadius: 24,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Container(
                  padding: EdgeInsets.all(compact ? 14 : 16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(25),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xFFFFFDFF),
                        Color(0xFFF4EEFF),
                        Color(0xFFEDE7FF),
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.76),
                    ),
                  ),
                  child: compact
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                _WalletStatusBadge(label: label, color: color),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.brandPrimary.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Icon(
                                    Icons.arrow_outward_rounded,
                                    color: Color(0xFF261B44),
                                    size: 18,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        height: 86,
                                        width: 86,
                                        clipBehavior: Clip.antiAlias,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            22,
                                          ),
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              palette.first,
                                              palette.length > 1
                                                  ? palette[1]
                                                  : AppTheme.brandGradientEnd,
                                              AppTheme.accentSky,
                                            ],
                                          ),
                                        ),
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            if (imageUrl != null &&
                                                imageUrl!.isNotEmpty)
                                              Image.network(
                                                imageUrl!,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, _, _) =>
                                                    const SizedBox.shrink(),
                                              ),
                                            Positioned.fill(
                                              child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    begin: Alignment.topCenter,
                                                    end: Alignment.bottomCenter,
                                                    colors: [
                                                      Colors.white.withValues(
                                                        alpha: 0.16,
                                                      ),
                                                      Colors.transparent,
                                                      Colors.black.withValues(
                                                        alpha: 0.46,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              eventName,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(
                                                    color: const Color(
                                                      0xFF241840,
                                                    ),
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              '$dateLabel - $locationLabel',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color: const Color(
                                                      0xFF5D4C82,
                                                    ),
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                            const SizedBox(height: 8),
                                            Wrap(
                                              spacing: 8,
                                              runSpacing: 8,
                                              children: [
                                                _TicketMetaPill(
                                                  icon: Icons.schedule_rounded,
                                                  label: ticketTime,
                                                ),
                                                _TicketMetaPill(
                                                  icon: Icons.payments_outlined,
                                                  label: paymentStatus,
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                miniQr,
                              ],
                            ),
                            const SizedBox(height: 12),
                            _TicketDashDivider(
                              color: AppTheme.brandLavender.withValues(
                                alpha: 0.38,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _TicketMetaPill(
                                  icon: Icons.confirmation_num_outlined,
                                  label: ticketReference,
                                ),
                                _TicketMetaPill(
                                  icon: Icons.calendar_month_outlined,
                                  label: ticketDate,
                                ),
                              ],
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Container(
                                    height: 88,
                                    width: 100,
                                    clipBehavior: Clip.antiAlias,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(22),
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          palette.first,
                                          palette.length > 1
                                              ? palette[1]
                                              : AppTheme.brandGradientEnd,
                                          AppTheme.accentSky,
                                        ],
                                      ),
                                    ),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        if (imageUrl != null &&
                                            imageUrl!.isNotEmpty)
                                          Image.network(
                                            imageUrl!,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) =>
                                                const SizedBox.shrink(),
                                          ),
                                        Positioned.fill(
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                colors: [
                                                  Colors.white.withValues(
                                                    alpha: 0.16,
                                                  ),
                                                  Colors.transparent,
                                                  Colors.black.withValues(
                                                    alpha: 0.46,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            _WalletStatusBadge(
                                              label: label,
                                              color: color,
                                            ),
                                            const Spacer(),
                                            Text(
                                              ticketReference,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(
                                                    color: const Color(
                                                      0xFF5D4C82,
                                                    ),
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          eventName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                color: const Color(0xFF241840),
                                                fontWeight: FontWeight.w800,
                                              ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          '$dateLabel - $locationLabel',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: const Color(0xFF5D4C82),
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            _TicketMetaPill(
                                              icon: Icons.schedule_rounded,
                                              label: ticketTime,
                                            ),
                                            _TicketMetaPill(
                                              icon: Icons.payments_outlined,
                                              label: paymentStatus,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            SizedBox(
                              height: 110,
                              child: _TicketDashDivider(
                                axis: Axis.vertical,
                                color: AppTheme.brandLavender.withValues(
                                  alpha: 0.38,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                miniQr,
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.brandPrimary.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'Abrir',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: const Color(0xFF261B44),
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WalletTicketField extends StatelessWidget {
  const _WalletTicketField({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: const Color(0xFF776699),
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: const Color(0xFF23173F),
            fontWeight: FontWeight.w800,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

class _TicketMetaPill extends StatelessWidget {
  const _TicketMetaPill({
    required this.icon,
    required this.label,
    this.fill = const Color(0xFFF1EBFF),
    this.tint = const Color(0xFF7C3AED),
    this.textColor = const Color(0xFF35285D),
  });

  final IconData icon;
  final String label;
  final Color fill;
  final Color tint;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: tint.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: tint),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 150),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: textColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketEdgeCutout extends StatelessWidget {
  const _TicketEdgeCutout({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppTheme.surfaceMuted,
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Center(
        child: Container(
          height: size * 0.46,
          width: size * 0.46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppTheme.brandPrimary.withValues(alpha: 0.14),
          ),
        ),
      ),
    );
  }
}

class _TicketDashDivider extends StatelessWidget {
  const _TicketDashDivider({required this.color, this.axis = Axis.horizontal});

  final Color color;
  final Axis axis;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: axis == Axis.horizontal ? double.infinity : 1.5,
      height: axis == Axis.horizontal ? 1.5 : double.infinity,
      child: CustomPaint(
        painter: _TicketDashPainter(color: color, axis: axis),
      ),
    );
  }
}

class _TicketDashPainter extends CustomPainter {
  const _TicketDashPainter({required this.color, required this.axis});

  final Color color;
  final Axis axis;

  @override
  void paint(Canvas canvas, Size size) {
    const dash = 7.0;
    const gap = 5.0;
    const thickness = 1.5;
    final paint = Paint()
      ..color = color
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.round;

    final extent = axis == Axis.horizontal ? size.width : size.height;
    var start = 0.0;
    while (start < extent) {
      final end = math.min(start + dash, extent);
      if (axis == Axis.horizontal) {
        canvas.drawLine(
          Offset(start, size.height / 2),
          Offset(end, size.height / 2),
          paint,
        );
      } else {
        canvas.drawLine(
          Offset(size.width / 2, start),
          Offset(size.width / 2, end),
          paint,
        );
      }
      start += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _TicketDashPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.axis != axis;
  }
}

class _WalletSwipeAction extends StatelessWidget {
  const _WalletSwipeAction({
    required this.alignment,
    required this.icon,
    required this.label,
    required this.color,
  });

  final Alignment alignment;
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      alignment: alignment,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white),
          const SizedBox(width: 8),
          Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _WalletStatusBadge extends StatelessWidget {
  const _WalletStatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Color.lerp(_FestivalPalette.paperSoft, color, 0.24),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.55)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: _FestivalPalette.ink,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _WalletDetailLine extends StatelessWidget {
  const _WalletDetailLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            height: 38,
            width: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: const Color(0xFF93C5FD), size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF94A3B8),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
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

class _FavoritesGuestPanel extends StatelessWidget {
  const _FavoritesGuestPanel({required this.onLogin, required this.onRegister});

  final Future<void> Function() onLogin;
  final Future<void> Function() onRegister;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            color: _FestivalPalette.paperSoft,
            border: Border.all(color: _FestivalPalette.line),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14141414),
                blurRadius: 24,
                offset: Offset(0, 14),
              ),
            ],
          ),
          child: Stack(
            children: [
              const Positioned(
                top: -18,
                left: -16,
                child: Opacity(
                  opacity: 0.94,
                  child: _FestivalSunburst(
                    size: 88,
                    color: _FestivalPalette.orange,
                    rays: 13,
                  ),
                ),
              ),
              Positioned(
                right: -16,
                top: 18,
                child: Opacity(
                  opacity: 0.88,
                  child: _FestivalStripeCircle(
                    size: 90,
                    baseColor: _FestivalPalette.coral,
                    stripeColor: _FestivalPalette.yellow,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 48,
                      width: 48,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: const LinearGradient(
                          colors: [
                            _FestivalPalette.yellow,
                            _FestivalPalette.orange,
                          ],
                        ),
                      ),
                      child: const Icon(
                        Icons.favorite_rounded,
                        color: _FestivalPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Tus favoritos requieren cuenta',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: _FestivalPalette.ink,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Registra tu acceso o inicia sesion para guardar eventos, retomarlos despues y mantener tu coleccion sincronizada.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: _FestivalPalette.inkSoft,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: const [
                        _WalletHeaderPill(
                          icon: Icons.favorite_border_rounded,
                          label: 'Guardado real',
                        ),
                        _WalletHeaderPill(
                          icon: Icons.sync_rounded,
                          label: 'Sincronizado',
                        ),
                        _WalletHeaderPill(
                          icon: Icons.history_toggle_off_rounded,
                          label: 'Retoma luego',
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _HeroPrimaryButton(
                          label: 'Iniciar sesion',
                          icon: Icons.login_rounded,
                          onTap: onLogin,
                        ),
                        _HeroSecondaryButton(
                          label: 'Crear cuenta',
                          onTap: onRegister,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationGuestPanel extends StatelessWidget {
  const _NotificationGuestPanel({
    required this.onLogin,
    required this.onRegister,
  });

  final Future<void> Function() onLogin;
  final Future<void> Function() onRegister;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            color: _FestivalPalette.paperSoft,
            border: Border.all(color: _FestivalPalette.line),
          ),
          child: Stack(
            children: [
              Positioned(
                top: -16,
                right: -14,
                child: Opacity(
                  opacity: 0.88,
                  child: _FestivalStripeCircle(
                    size: 88,
                    baseColor: _FestivalPalette.blue,
                    stripeColor: _FestivalPalette.paperSoft,
                  ),
                ),
              ),
              const Positioned(
                left: -14,
                bottom: -12,
                child: Opacity(
                  opacity: 0.92,
                  child: _FestivalSunburst(
                    size: 84,
                    color: _FestivalPalette.orange,
                    rays: 12,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 48,
                      width: 48,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: const LinearGradient(
                          colors: [
                            _FestivalPalette.blue,
                            _FestivalPalette.plum,
                          ],
                        ),
                      ),
                      child: const Icon(
                        Icons.notifications_active_outlined,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Inicia sesion para activar tus alertas',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: _FestivalPalette.ink,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Recibe compras pendientes, tickets listos, recordatorios y cambios de eventos desde una sola bandeja.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: _FestivalPalette.inkSoft,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _HeroPrimaryButton(
                          label: 'Iniciar sesion',
                          icon: Icons.login_rounded,
                          onTap: onLogin,
                        ),
                        _HeroSecondaryButton(
                          label: 'Crear cuenta',
                          onTap: onRegister,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationFilterBar extends StatelessWidget {
  const _NotificationFilterBar({
    required this.current,
    required this.onChanged,
  });

  final _NotificationFilter current;
  final ValueChanged<_NotificationFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final filter in _NotificationFilter.values)
          _NotificationFilterChip(
            filter: filter,
            active: current == filter,
            onTap: () => onChanged(filter),
          ),
      ],
    );
  }
}

class _NotificationFilterChip extends StatelessWidget {
  const _NotificationFilterChip({
    required this.filter,
    required this.active,
    required this.onTap,
  });

  final _NotificationFilter filter;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeInOutCubic,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: active
            ? const LinearGradient(
                colors: [
                  _FestivalPalette.orange,
                  _FestivalPalette.coral,
                  _FestivalPalette.plum,
                ],
              )
            : null,
        color: active ? null : _FestivalPalette.paperSoft,
        border: Border.all(
          color: active
              ? AppTheme.accentPink.withValues(alpha: 0.4)
              : _FestivalPalette.line,
        ),
        boxShadow: active
            ? [
                BoxShadow(
                  color: AppTheme.accentPink.withValues(alpha: 0.13),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            child: Text(
              filter.label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: active ? Colors.white : _FestivalPalette.inkSoft,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationSectionHeader extends StatelessWidget {
  const _NotificationSectionHeader({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: _FestivalPalette.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: _FestivalPalette.inkSoft,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PriorityNotificationCard extends StatelessWidget {
  const _PriorityNotificationCard({
    required this.item,
    required this.visuals,
    required this.unread,
    required this.timeLabel,
    required this.onTap,
    required this.onAction,
  });

  final Map<String, dynamic> item;
  final _NotificationVisuals visuals;
  final bool unread;
  final String timeLabel;
  final VoidCallback onTap;
  final Future<void> Function() onAction;

  @override
  Widget build(BuildContext context) {
    final title = (item['title'] ?? 'Notificacion').toString();
    final message = (item['message'] ?? 'No hay detalle adicional.').toString();
    final surfaceColor = Color.lerp(
      _FestivalPalette.paperSoft,
      visuals.accent,
      0.10,
    )!;
    final chipColor = Color.lerp(_FestivalPalette.paper, visuals.accent, 0.16)!;

    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(30),
            onTap: onTap,
            child: Ink(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                color: surfaceColor,
                border: Border.all(
                  color: visuals.accent.withValues(alpha: 0.26),
                ),
                boxShadow: [
                  BoxShadow(
                    color: visuals.accent.withValues(alpha: 0.14),
                    blurRadius: 24,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: -14,
                    right: -18,
                    child: Opacity(
                      opacity: 0.18,
                      child: _FestivalStripeCircle(
                        size: 92,
                        baseColor: visuals.accent,
                        stripeColor: _FestivalPalette.paperSoft,
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: chipColor,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: visuals.accent.withValues(alpha: 0.22),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  visuals.icon,
                                  color: visuals.accent,
                                  size: 15,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  visuals.label,
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(
                                        color: _FestivalPalette.ink,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          if (unread)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: _FestivalPalette.paperWarm,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: visuals.accent.withValues(alpha: 0.22),
                                ),
                              ),
                              child: Text(
                                'Nueva',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: _FestivalPalette.ink,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ),
                        ],
                      ),
                      const Spacer(),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: _FestivalPalette.ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        message,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: _FestivalPalette.inkSoft,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              timeLabel,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: _FestivalPalette.inkSoft,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                          FilledButton(
                            onPressed: () {
                              onAction();
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: visuals.accent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                            child: Text(visuals.actionLabel),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PulseNotificationCard extends StatelessWidget {
  const _PulseNotificationCard({
    required this.item,
    required this.visuals,
    required this.unread,
    required this.expanded,
    required this.timeLabel,
    required this.onTap,
    required this.onPrimaryAction,
    this.onMarkRead,
  });

  final Map<String, dynamic> item;
  final _NotificationVisuals visuals;
  final bool unread;
  final bool expanded;
  final String timeLabel;
  final VoidCallback onTap;
  final Future<void> Function() onPrimaryAction;
  final Future<void> Function()? onMarkRead;

  @override
  Widget build(BuildContext context) {
    final title = (item['title'] ?? 'Notificacion').toString();
    final message = (item['message'] ?? 'No hay detalle adicional.').toString();
    final baseColor = Color.lerp(
      _FestivalPalette.paperSoft,
      visuals.accent,
      unread ? 0.09 : 0.05,
    )!;
    final chipColor = Color.lerp(_FestivalPalette.paper, visuals.accent, 0.12)!;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeInOutCubic,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: baseColor,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: unread
              ? visuals.accent.withValues(alpha: 0.32)
              : _FestivalPalette.line,
        ),
        boxShadow: [
          BoxShadow(
            color: unread
                ? visuals.accent.withValues(alpha: 0.10)
                : const Color(0x12141414),
            blurRadius: unread ? 20 : 16,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(26),
          child: Stack(
            children: [
              Positioned(
                top: -16,
                right: -14,
                child: Opacity(
                  opacity: 0.18,
                  child: _FestivalStripeCircle(
                    size: 96,
                    baseColor: visuals.accent,
                    stripeColor: _FestivalPalette.paperSoft,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 44,
                          width: 44,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: visuals.accent.withValues(alpha: 0.14),
                            border: Border.all(
                              color: visuals.accent.withValues(alpha: 0.18),
                            ),
                          ),
                          child: Icon(
                            visuals.icon,
                            color: visuals.accent,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      title,
                                      maxLines: expanded ? 3 : 1,
                                      overflow: expanded
                                          ? TextOverflow.visible
                                          : TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            color: _FestivalPalette.ink,
                                            fontWeight: FontWeight.w800,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  if (unread)
                                    Container(
                                      height: 10,
                                      width: 10,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: visuals.accent,
                                        boxShadow: [
                                          BoxShadow(
                                            color: visuals.accent.withValues(
                                              alpha: 0.32,
                                            ),
                                            blurRadius: 10,
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: chipColor,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: visuals.accent.withValues(
                                          alpha: 0.18,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      visuals.label,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: _FestivalPalette.ink,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  Text(
                                    timeLabel,
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: _FestivalPalette.inkSoft,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      message,
                      maxLines: expanded ? null : 2,
                      overflow: expanded
                          ? TextOverflow.visible
                          : TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: _FestivalPalette.inkSoft,
                        height: 1.55,
                      ),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeInOutCubic,
                      child: expanded
                          ? Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: Column(
                                children: [
                                  Divider(
                                    height: 1,
                                    color: _FestivalPalette.line,
                                  ),
                                  const SizedBox(height: 14),
                                  Row(
                                    children: [
                                      FilledButton.tonalIcon(
                                        onPressed: () {
                                          onPrimaryAction();
                                        },
                                        icon: Icon(visuals.icon, size: 18),
                                        label: Text(visuals.actionLabel),
                                        style: FilledButton.styleFrom(
                                          backgroundColor: visuals.accent
                                              .withValues(alpha: 0.18),
                                          foregroundColor: _FestivalPalette.ink,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      if (onMarkRead != null)
                                        TextButton(
                                          onPressed: () {
                                            onMarkRead!.call();
                                          },
                                          style: TextButton.styleFrom(
                                            foregroundColor:
                                                _FestivalPalette.inkSoft,
                                          ),
                                          child: const Text('Marcar leida'),
                                        ),
                                      const Spacer(),
                                      Icon(
                                        Icons.swipe_rounded,
                                        size: 18,
                                        color: _FestivalPalette.inkSoft
                                            .withValues(alpha: 0.45),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationSwipeAction extends StatelessWidget {
  const _NotificationSwipeAction({
    required this.alignment,
    required this.icon,
    required this.label,
    required this.colors,
  });

  final Alignment alignment;
  final IconData icon;
  final String label;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final isLeft = alignment == Alignment.centerLeft;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.symmetric(horizontal: isLeft ? 18 : 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: isLeft ? Alignment.centerLeft : Alignment.centerRight,
          end: isLeft ? Alignment.centerRight : Alignment.centerLeft,
          colors: colors,
        ),
      ),
      alignment: alignment,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isLeft) ...[
            Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 10),
          ],
          Icon(icon, color: Colors.white, size: 20),
          if (isLeft) ...[
            const SizedBox(width: 10),
            Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProfileHeroCard extends StatelessWidget {
  const _ProfileHeroCard({
    required this.displayName,
    required this.email,
    required this.initials,
    required this.activeTicketCount,
    required this.unreadCount,
    required this.nextTicketLabel,
    required this.onTicketsTap,
    required this.onNotificationsTap,
  });

  final String displayName;
  final String email;
  final String initials;
  final int activeTicketCount;
  final int unreadCount;
  final String nextTicketLabel;
  final VoidCallback onTicketsTap;
  final VoidCallback onNotificationsTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 430;

        return Container(
          padding: EdgeInsets.all(compact ? 18 : 22),
          decoration: BoxDecoration(
            color: _FestivalPalette.paperSoft,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _FestivalPalette.line),
            boxShadow: const [
              BoxShadow(
                color: Color(0x18000000),
                blurRadius: 24,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── IDENTITY ─────────────────────────────────────────
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    height: compact ? 64 : 72,
                    width: compact ? 64 : 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          _FestivalPalette.orange,
                          _FestivalPalette.coral,
                          _FestivalPalette.plum,
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.brandPrimary.withValues(alpha: 0.20),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initials,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          style: Theme.of(
                            context,
                          ).textTheme.titleLarge?.copyWith(
                            color: _FestivalPalette.ink,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: _FestivalPalette.inkSoft),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── STATS ─────────────────────────────────────────────
              Row(
                children: [
                  _buildProfileStat(
                    context,
                    Icons.confirmation_num_outlined,
                    activeTicketCount.toString(),
                    activeTicketCount == 1 ? 'Boleta activa' : 'Boletas activas',
                    AppTheme.brandPrimary,
                  ),
                  const SizedBox(width: 10),
                  _buildProfileStat(
                    context,
                    Icons.notifications_none_rounded,
                    unreadCount.toString(),
                    unreadCount == 1 ? 'Sin leer' : 'Sin leer',
                    unreadCount > 0
                        ? const Color(0xFFF59E0B)
                        : _FestivalPalette.inkSoft,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ── WALLET BANNER ─────────────────────────────────────
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.brandPrimary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppTheme.brandPrimary.withValues(alpha: 0.18),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 18,
                      color: AppTheme.brandPrimary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        nextTicketLabel,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: _FestivalPalette.ink,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ── ACTIONS ───────────────────────────────────────────
              Row(
                children: [
                  Expanded(
                    child: _HeroPrimaryButton(
                      label: 'Mis boletas',
                      icon: Icons.confirmation_num_outlined,
                      onTap: onTicketsTap,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _HeroSecondaryButton(
                      label: unreadCount > 0
                          ? 'Notificaciones ($unreadCount)'
                          : 'Notificaciones',
                      onTap: onNotificationsTap,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildProfileStat(
    BuildContext context,
    IconData icon,
    String value,
    String label,
    Color accent,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: _FestivalPalette.paper,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _FestivalPalette.line),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: accent),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: _FestivalPalette.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _FestivalPalette.inkSoft,
                    fontSize: 10,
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

class _ProfileStatusPanel extends StatelessWidget {
  const _ProfileStatusPanel({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.highlights,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final List<String> highlights;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 390;
        final iconBlock = Container(
          height: 48,
          width: 48,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(16),
          ),
          alignment: Alignment.center,
          child: Icon(icon, color: accent, size: 22),
        );

        final content = Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: _FestivalPalette.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: _FestivalPalette.inkSoft,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 14),
              for (final highlight in highlights)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.check_circle_rounded,
                          size: 16,
                          color: accent,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          highlight,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: _FestivalPalette.inkSoft,
                                fontWeight: FontWeight.w600,
                                height: 1.45,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );

        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: _FestivalPalette.paperSoft,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _FestivalPalette.line),
          ),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    iconBlock,
                    const SizedBox(height: 14),
                    Row(children: [content]),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [iconBlock, const SizedBox(width: 14), content],
                ),
        );
      },
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  const _ProfileMenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _FestivalPalette.paperSoft,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: _FestivalPalette.line),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  height: 50,
                  width: 50,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        accent,
                        Color.lerp(accent, Colors.white, 0.18) ?? accent,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.22),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: _FestivalPalette.ink,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: _FestivalPalette.inkSoft,
                          height: 1.45,
                        ),
                      ),
                      if (badge != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            badge!,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: accent,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: _FestivalPalette.inkSoft,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TagBadge extends StatelessWidget {
  const _TagBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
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

class _DetailChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _DetailChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withOpacity(0.10)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

