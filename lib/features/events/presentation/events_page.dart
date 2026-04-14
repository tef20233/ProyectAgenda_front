import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:electiva_movil/core/ui/premium_widgets.dart';
import 'package:electiva_movil/features/events/data/event_item.dart';
import 'package:electiva_movil/features/events/data/events_service.dart';
import 'package:electiva_movil/features/modules/presentation/module_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'events_detail_page.dart';

class EventsPage extends StatefulWidget {
  const EventsPage({
    super.key,
    required this.eventsService,
    required this.onLogout,
    required this.onOpenApiExplorer,
  });

  final EventsService eventsService;
  final Future<void> Function() onLogout;
  final VoidCallback onOpenApiExplorer;

  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> {
  bool _loading = true;
  String? _error;
  List<EventItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.eventsService.getEvents();
      setState(() => _items = items);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _formatDate(DateTime? value) {
    if (value == null) return '--';
    final local = value.toLocal();
    const months = [
      'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
      'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic',
    ];
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '${local.day} ${months[local.month - 1]}, $h:$m';
  }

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
          onRefresh: _loadEvents,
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
      expandedHeight: 150,
      pinned: true,
      stretch: true,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      actions: [
        GhostIconButton(
          icon: Icons.code_rounded,
          onTap: widget.onOpenApiExplorer,
        ),
        const SizedBox(width: 6),
        GhostIconButton(
          icon: Icons.logout_rounded,
          onTap: () => widget.onLogout(),
        ),
        const SizedBox(width: 12),
      ],
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [StretchMode.fadeTitle, StretchMode.blurBackground],
        titlePadding: const EdgeInsets.fromLTRB(20, 0, 0, 16),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              width: 6,
              height: 32,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppTheme.brandPrimary, AppTheme.brandGradientEnd],
                ),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Mis Eventos',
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
                      : '${_items.length} ${_items.length == 1 ? 'evento' : 'eventos'}',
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
                    AppTheme.heroGradientStart,
                    AppTheme.heroGradientMiddle.withValues(alpha: 0.55),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.5, 1.0],
                ),
              ),
            ),
            // Decorative circles
            Positioned(
              top: -30,
              right: -20,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.brandPrimary.withValues(alpha: 0.10),
                ),
              ),
            ),
            Positioned(
              top: 20,
              right: 80,
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.brandGradientEnd.withValues(alpha: 0.08),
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
          (_, index) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _SkeletonEventCard(index: index),
          ),
          childCount: 6,
        ),
      );
    }

    if (_error != null) {
      return SliverToBoxAdapter(
        child: Column(
          children: [
            const SizedBox(height: 20),
            ErrorBanner(message: _error!)
                .animate()
                .fadeIn(duration: 400.ms)
                .slideY(begin: 0.15, curve: Curves.easeOutCubic),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _loadEvents,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Reintentar'),
              ),
            ).animate().fadeIn(delay: 200.ms, duration: 350.ms),
          ],
        ),
      );
    }

    if (_items.isEmpty) {
      return SliverToBoxAdapter(child: _EmptyEventsState(onRefresh: _loadEvents));
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final item = _items[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _EventCard(
              item: item,
              formatDate: _formatDate,
            )
                .animate()
                .fadeIn(
                  duration: 450.ms,
                  delay: Duration(milliseconds: 30 + index * 55),
                )
                .slideY(
                  begin: 0.18,
                  curve: Curves.easeOutCubic,
                  duration: 400.ms,
                  delay: Duration(milliseconds: 30 + index * 55),
                ),
          );
        },
        childCount: _items.length,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Event Card
// ─────────────────────────────────────────────────────────────────────────────

class _EventCard extends StatefulWidget {
  const _EventCard({
    required this.item,
    required this.formatDate,
  });

  final EventItem item;
  final String Function(DateTime?) formatDate;

  @override
  State<_EventCard> createState() => _EventCardState();
}

class _EventCardState extends State<_EventCard> {
  bool _pressed = false;

  static Color _statusColor(String? status) {
    final s = (status ?? '').trim().toUpperCase();
    return switch (s) {
      'ACTIVE' || 'CONFIRMED' || 'COMPLETED' => AppTheme.success,
      'PENDING' || 'IN_PROGRESS' => AppTheme.warning,
      'INACTIVE' || 'CANCELLED' || 'ARCHIVED' => AppTheme.error,
      _ => AppTheme.info,
    };
  }

  void _openEventDetail() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => EventsDetailPage(item: widget.item),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final statusColor = _statusColor(widget.item.status);

    return GestureDetector(
      onTap: _openEventDetail,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.978 : 1.0,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: _pressed
                  ? AppTheme.brandPrimary.withValues(alpha: 0.45)
                  : AppTheme.divider,
            ),
            boxShadow: [
              BoxShadow(
                color: AppTheme.brandPrimary
                    .withValues(alpha: _pressed ? 0.14 : 0.06),
                blurRadius: _pressed ? 30 : 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Status accent bar
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: 5,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          statusColor,
                          statusColor.withValues(alpha: 0.25),
                        ],
                      ),
                    ),
                  ),
                  // Content
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header row: ID pill + status badge
                          Row(
                            children: [
                              _IdPill(id: widget.item.id),
                              const Spacer(),
                              if (widget.item.status != null)
                                StatusBadge(value: widget.item.status!),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // Title
                          Text(
                            widget.item.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                            ),
                          ),
                          // Description
                          if ((widget.item.description ?? '').isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              widget.item.description!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                color: AppTheme.textSecondary,
                                height: 1.55,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          // Meta chips
                          Wrap(
                            spacing: 7,
                            runSpacing: 6,
                            children: [
                              if (widget.item.type != null)
                                _MetaChip(
                                  icon: Icons.category_rounded,
                                  label: widget.item.type!,
                                  color: AppTheme.accentViolet,
                                ),
                              _MetaChip(
                                icon: Icons.calendar_today_rounded,
                                label: widget.formatDate(widget.item.startTime),
                                color: AppTheme.accentTeal,
                              ),
                              if (widget.item.endTime != null)
                                _MetaChip(
                                  icon: Icons.flag_rounded,
                                  label: widget.formatDate(widget.item.endTime),
                                  color: AppTheme.textSecondary,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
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

class _IdPill extends StatelessWidget {
  const _IdPill({required this.id});
  final int id;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.brandPrimary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: AppTheme.brandPrimary.withValues(alpha: 0.22),
        ),
      ),
      child: Text(
        '# $id',
        style: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppTheme.brandPrimary,
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Skeleton loading
// ─────────────────────────────────────────────────────────────────────────────

class _SkeletonEventCard extends StatelessWidget {
  const _SkeletonEventCard({required this.index});
  final int index;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 140,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.divider),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: AppTheme.divider),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _Bone(width: 48, height: 22, radius: 8),
                        const Spacer(),
                        _Bone(width: 72, height: 22, radius: 11),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _Bone(width: double.infinity, height: 16, radius: 6),
                    const SizedBox(height: 6),
                    _Bone(width: 220, height: 13, radius: 6),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        _Bone(width: 74, height: 24, radius: 12),
                        const SizedBox(width: 8),
                        _Bone(width: 106, height: 24, radius: 12),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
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

// ─────────────────────────────────────────────────────────────────────────────
// Empty state
// ─────────────────────────────────────────────────────────────────────────────

class _EmptyEventsState extends StatelessWidget {
  const _EmptyEventsState({required this.onRefresh});
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 64, horizontal: 16),
      child: Column(
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppTheme.heroGradientStart,
                  AppTheme.heroGradientMiddle,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.brandPrimary.withValues(alpha: 0.35),
                  blurRadius: 36,
                  spreadRadius: 2,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(
              Icons.event_busy_rounded,
              size: 40,
              color: Colors.white,
            ),
          )
              .animate()
              .scale(
                begin: const Offset(0.5, 0.5),
                duration: 600.ms,
                curve: Curves.elasticOut,
              ),
          const SizedBox(height: 24),
          Text(
            'Sin eventos por ahora',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          )
              .animate()
              .fadeIn(delay: 220.ms, duration: 350.ms)
              .slideY(begin: 0.2, curve: Curves.easeOutCubic),
          const SizedBox(height: 8),
          Text(
            'Tira hacia abajo para refrescar la lista',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  height: 1.6,
                ),
          ).animate().fadeIn(delay: 380.ms, duration: 350.ms),
          const SizedBox(height: 28),
          OutlinedButton.icon(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Actualizar'),
          ).animate().fadeIn(delay: 500.ms, duration: 350.ms),
        ],
      ),
    );
  }
}
