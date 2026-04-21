import 'dart:ui';
import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:electiva_movil/core/ui/empty_notifications_state.dart';
import 'package:electiva_movil/core/ui/not_found_state.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';
import 'package:electiva_movil/features/modules/presentation/module_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';

enum NotificationType {
  event,
  promotion,
  reminder,
  survey,
  purchase,
  general,
}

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
  NotificationType? _selectedFilter;
  List<Map<String, dynamic>> _items = const [];
  int _page = 1;
  final int _limit = 50; // Increased limit for a smoother scroll experience
  
  // Client-side hidden items (archived or swiped-to-read)
  final Set<int> _archivedIds = {};
  final Set<int> _swipeReadIds = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!widget.canRead) return;
    
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await widget.service.getNotifications(
        page: _page,
        limit: _limit,
        all: true,
      );
      
      if (mounted) {
        setState(() {
          _items = result.items;
          _loading = false;
          _archivedIds.clear();
          _swipeReadIds.clear();
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _loading = false;
        });
      }
    }
  }

  NotificationType _mapType(String? type) {
    if (type == null) return NotificationType.general;
    final t = type.toUpperCase();
    if (t.contains('EVENT')) return NotificationType.event;
    if (t.contains('PROMO')) return NotificationType.promotion;
    if (t.contains('REMINDER') || t.contains('ALERT')) return NotificationType.reminder;
    if (t.contains('SURVEY') || t.contains('FORM')) return NotificationType.survey;
    if (t.contains('PURCHASE') || t.contains('PAYMENT')) return NotificationType.purchase;
    return NotificationType.general;
  }

  bool _isUnread(Map<String, dynamic> item) {
    return item['isRead'] != true;
  }

  int? _extractId(dynamic raw) {
    if (raw is int) return raw;
    if (raw is String) return int.tryParse(raw);
    return null;
  }

  // Called on TAP — updates item in place (stays visible, turns read)
  Future<void> _handleMarkAsRead(Map<String, dynamic> item) async {
    final id = _extractId(item['id']);
    if (id == null || !widget.canUpdate) return;

    setState(() {
      final index = _items.indexWhere((i) => _extractId(i['id']) == id);
      if (index != -1) {
        final updated = Map<String, dynamic>.from(_items[index]);
        updated['isRead'] = true;
        updated['readAt'] = DateTime.now().toIso8601String();
        _items = List.from(_items)..[index] = updated;
      }
    });

    try {
      await widget.service.markNotificationAsRead(id);
      HapticFeedback.lightImpact();
    } catch (_) {
      _load();
    }
  }

  // Called on SWIPE — removes item from list immediately (Dismissible requires this)
  Future<void> _handleSwipeMarkAsRead(Map<String, dynamic> item) async {
    final id = _extractId(item['id']);
    if (id == null) return;

    setState(() => _swipeReadIds.add(id));
    HapticFeedback.lightImpact();

    if (widget.canUpdate) {
      try {
        await widget.service.markNotificationAsRead(id);
      } catch (_) {
        setState(() => _swipeReadIds.remove(id));
        _load();
      }
    }
  }

  Future<void> _handleArchive(Map<String, dynamic> item) async {
    final id = item['id'] as int?;
    if (id == null) return;

    setState(() {
      _archivedIds.add(id);
    });
    
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Notificación archivada'),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () {
            setState(() {
              _archivedIds.remove(id);
            });
          },
        ),
      ),
    );
  }

  Future<void> _markAllAsRead() async {
    if (!widget.canUpdate) return;
    
    HapticFeedback.mediumImpact();
    final unreadItems = _items.where(_isUnread).toList();
    
    if (unreadItems.isEmpty) return;

    // Optimistic update
    setState(() {
      _items = _items.map((item) {
        final newItem = Map<String, dynamic>.from(item);
        newItem['isRead'] = true;
        newItem['readAt'] = DateTime.now().toIso8601String();
        return newItem;
      }).toList();
    });

    try {
      for (final item in unreadItems) {
        final id = _extractId(item['id']);
        if (id != null) await widget.service.markNotificationAsRead(id);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Todas marcadas como leídas')),
        );
      }
    } catch (e) {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredItems = _items.where((item) {
      final id = _extractId(item['id']);
      if (id != null && (_archivedIds.contains(id) || _swipeReadIds.contains(id))) return false;
      if (_selectedFilter == null) return true;
      return _mapType(item['type']?.toString()) == _selectedFilter;
    }).toList();

    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background Glows
          Positioned(
            top: -100,
            right: -100,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.brandPrimary.withValues(alpha: 0.15),
              ),
            ),
          ).animate().fadeIn(duration: 1.seconds),

          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              _buildHeader(filteredItems),
              _buildFilters(),
              if (_loading && _items.isEmpty)
                const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null && _items.isEmpty)
                SliverFillRemaining(
                  child: Center(child: ErrorBanner(message: _error!)),
                )
              else if (filteredItems.isEmpty)
                _buildEmptyState()
              else
                _buildList(filteredItems),
              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          ),
        ],
      ),
      floatingActionButton: widget.canCreate ? _buildFAB() : null,
    );
  }

  Widget _buildFAB() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [AppTheme.brandPrimary, AppTheme.brandGradientEnd],
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.brandPrimary.withValues(alpha: 0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: FloatingActionButton.extended(
        onPressed: () => _openCreateNotification(),
        backgroundColor: Colors.transparent,
        elevation: 0,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: const Text(
          'Nueva',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
    ).animate().scale(delay: 500.ms, curve: Curves.easeOutBack);
  }

  Widget _buildHeader(List<Map<String, dynamic>> items) {
    final unreadCount = items.where(_isUnread).length;
    final topPadding = MediaQuery.paddingOf(context).top;

    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, topPadding + 20, 24, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Actividad',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w900,
                            letterSpacing: -1,
                            color: AppTheme.textPrimary,
                          ),
                    ).animate().fadeIn().slideX(begin: -0.1),
                    if (unreadCount > 0)
                      Text(
                        'Tienes $unreadCount sin leer',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: AppTheme.brandPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                      ).animate().fadeIn(delay: 200.ms),
                  ],
                ),
                if (unreadCount > 0)
                  _GlassButton(
                    onTap: _markAllAsRead,
                    icon: Icons.done_all_rounded,
                    label: 'Leídas',
                  ).animate().fadeIn(delay: 300.ms).scale(),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    final filters = [
      (null, 'Todas', Icons.all_inclusive_rounded),
      (NotificationType.event, 'Eventos', Icons.music_note_rounded),
      (NotificationType.promotion, 'Promos', Icons.auto_awesome_rounded),
      (NotificationType.survey, 'Encuestas', Icons.edit_note_rounded),
    ];

    return SliverToBoxAdapter(
      child: Container(
        color: AppTheme.surface,
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: filters.map((f) {
              final isSelected = _selectedFilter == f.$1;
              return Padding(
                padding: const EdgeInsets.only(right: 12),
                child: InkWell(
                  onTap: () {
                    setState(() => _selectedFilter = f.$1);
                    HapticFeedback.selectionClick();
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: AnimatedContainer(
                    duration: 300.ms,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: isSelected ? AppTheme.brandPrimary : AppTheme.surfaceRaised,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                          ? AppTheme.brandPrimary
                          : AppTheme.divider.withValues(alpha: 0.1),
                      ),
                      boxShadow: isSelected ? [
                        BoxShadow(
                          color: AppTheme.brandPrimary.withValues(alpha: 0.2),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        )
                      ] : null,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          f.$3,
                          size: 18,
                          color: isSelected ? Colors.white : AppTheme.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          f.$2,
                          style: TextStyle(
                            color: isSelected ? Colors.white : AppTheme.textSecondary,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  Widget _buildList(List<Map<String, dynamic>> items) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final item = items[index];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: _NotificationCard(
              item: item,
              isUnread: _isUnread(item),
              type: _mapType(item['type']?.toString()),
              onTap: () => _handleMarkAsRead(item),
              onArchive: () => _handleArchive(item),
              onSwipeMarkAsRead: () => _handleSwipeMarkAsRead(item),
            ).animate().fadeIn(delay: (index * 50).ms).slideY(begin: 0.1),
          );
        },
        childCount: items.length,
      ),
    );
  }

  Widget _buildEmptyState() {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.surfaceRaised,
              ),
              child: Icon(
                Icons.notifications_off_rounded,
                size: 60,
                color: AppTheme.textSecondary.withValues(alpha: 0.3),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Todo al día 🎉',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'No tienes alertas pendientes.',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 32),
            _GlassButton(
              onTap: _load,
              icon: Icons.refresh_rounded,
              label: 'Actualizar',
              accent: true,
            ),
          ],
        ).animate().fadeIn().scale(),
      ),
    );
  }

  Future<void> _openCreateNotification() async {
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController();
    final messageController = TextEditingController();
    final userIdController = TextEditingController();

    bool? created;
    try {
      created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: AppTheme.surfaceRaised,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.of(context).viewInsets.bottom + 24),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Nueva Notificación',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
                ],
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: titleController,
                decoration: InputDecoration(
                  labelText: 'Título',
                  prefixIcon: const Icon(Icons.title_rounded),
                  filled: true,
                  fillColor: AppTheme.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
                validator: (v) => v?.isEmpty == true ? 'Campo requerido' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: messageController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Mensaje',
                  prefixIcon: const Icon(Icons.message_rounded),
                  filled: true,
                  fillColor: AppTheme.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
                validator: (v) => v?.isEmpty == true ? 'Campo requerido' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: userIdController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'User ID',
                  prefixIcon: const Icon(Icons.person_rounded),
                  filled: true,
                  fillColor: AppTheme.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
                validator: (v) => int.tryParse(v ?? '') == null ? 'ID Inválido' : null,
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  onPressed: () async {
                    if (!formKey.currentState!.validate()) return;
                    try {
                      await widget.service.createNotification(
                        title: titleController.text.trim(),
                        message: messageController.text.trim(),
                        userId: int.parse(userIdController.text.trim()),
                      );
                      if (context.mounted) Navigator.pop(context, true);
                    } catch (e) {
                      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                    }
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.brandPrimary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const Text('Enviar Notificación', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    } finally {
      titleController.dispose();
      messageController.dispose();
      userIdController.dispose();
    }

    if (created == true) _load();
  }
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({
    required this.item,
    required this.isUnread,
    required this.type,
    required this.onTap,
    required this.onArchive,
    required this.onSwipeMarkAsRead,
  });

  final Map<String, dynamic> item;
  final bool isUnread;
  final NotificationType type;
  final VoidCallback onTap;
  final VoidCallback onArchive;
  final VoidCallback onSwipeMarkAsRead;

  IconData _getIcon() {
    return switch (type) {
      NotificationType.event => Icons.music_note_rounded,
      NotificationType.promotion => Icons.auto_awesome_rounded,
      NotificationType.reminder => Icons.notifications_active_rounded,
      NotificationType.survey => Icons.edit_note_rounded,
      NotificationType.purchase => Icons.confirmation_num_rounded,
      _ => Icons.info_outline_rounded,
    };
  }

  Color _getAccent() {
    return switch (type) {
      NotificationType.event => AppTheme.accentViolet,
      NotificationType.promotion => AppTheme.brandGradientEnd,
      NotificationType.reminder => AppTheme.warning,
      NotificationType.survey => AppTheme.accentSky,
      NotificationType.purchase => AppTheme.success,
      _ => AppTheme.brandPrimary,
    };
  }

  String _formatTime() {
    final raw = item['createdAt'] ?? item['created_at'];
    if (raw == null) return '';
    try {
      final date = DateTime.parse(raw.toString()).toLocal();
      final diff = DateTime.now().difference(date);
      
      if (diff.inMinutes < 1) return 'ahora';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m';
      if (diff.inHours < 24) return '${diff.inHours}h';
      if (diff.inDays < 7) return '${diff.inDays}d';
      return DateFormat('dd/MM').format(date);
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey('notif-${item['id']}'),
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 20),
        decoration: BoxDecoration(
          color: AppTheme.success.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Icon(Icons.done_rounded, color: Colors.white),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppTheme.warning.withValues(alpha: 0.8),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Icon(Icons.archive_outlined, color: Colors.white),
      ),
      onDismissed: (direction) {
        if (direction == DismissDirection.startToEnd) {
          onSwipeMarkAsRead();
        } else {
          onArchive();
        }
      },
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isUnread ? AppTheme.surfaceRaised : AppTheme.surface.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isUnread 
                ? _getAccent().withValues(alpha: 0.2) 
                : AppTheme.divider.withValues(alpha: 0.05),
              width: isUnread ? 1.5 : 1,
            ),
            boxShadow: isUnread ? [
              BoxShadow(
                color: _getAccent().withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              )
            ] : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Icon Container
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _getAccent().withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(_getIcon(), color: _getAccent()),
              ),
              const SizedBox(width: 16),
              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            item['title']?.toString() ?? '--',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: isUnread ? AppTheme.textPrimary : AppTheme.textSecondary,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          _formatTime(),
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item['message']?.toString() ?? '--',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                        height: 1.4,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (isUnread)
                Padding(
                  padding: const EdgeInsets.only(left: 12, top: 4),
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _getAccent(),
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

class _GlassButton extends StatelessWidget {
  const _GlassButton({
    required this.onTap,
    required this.icon,
    required this.label,
    this.accent = false,
  });

  final VoidCallback onTap;
  final IconData icon;
  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: accent 
                ? AppTheme.brandPrimary.withValues(alpha: 0.2) 
                : AppTheme.surfaceRaised.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: accent 
                  ? AppTheme.brandPrimary.withValues(alpha: 0.3) 
                  : AppTheme.divider.withValues(alpha: 0.1),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: accent ? AppTheme.brandPrimary : AppTheme.textPrimary),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: accent ? AppTheme.brandPrimary : AppTheme.textPrimary,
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

