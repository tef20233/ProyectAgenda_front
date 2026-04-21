import 'dart:async';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'package:electiva_movil/core/theme/app_colors.dart';
import 'package:electiva_movil/core/theme/app_shadows.dart';
import 'package:electiva_movil/core/theme/app_text_styles.dart';
import 'package:electiva_movil/core/widgets/animated_badge.dart';
import 'package:electiva_movil/core/widgets/animated_chip.dart';
import 'package:electiva_movil/core/widgets/shimmer_loader.dart';
import 'package:electiva_movil/features/events/data/event_item.dart';
import 'package:electiva_movil/features/events/presentation/events_detail_page.dart'
    show EventsDetailPage;
import 'package:electiva_movil/features/events/widgets/event_card_wow.dart';
import 'package:electiva_movil/features/events/widgets/horizontal_event_card.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Public API
// ─────────────────────────────────────────────────────────────────────────────

class ExplorePage extends StatefulWidget {
  const ExplorePage({
    super.key,
    required this.events,
    required this.sites,
    required this.isLoading,
    required this.onRefresh,
    required this.isFavorite,
    required this.onToggleFavorite,
    this.onBuyTicket,
    this.onOpenWallet,
    required this.onOpenNotifications,
    required this.onOpenSite,
    this.unreadNotificationCount = 0,
    this.isAuthenticated = false,
    this.error,
  });

  final List<Map<String, dynamic>> events;
  final List<Map<String, dynamic>> sites;
  final bool isLoading;
  final Future<void> Function() onRefresh;
  final bool Function(Map<String, dynamic>) isFavorite;
  final void Function(Map<String, dynamic>) onToggleFavorite;
  final Future<bool> Function(Map<String, dynamic>)? onBuyTicket;
  final VoidCallback? onOpenWallet;
  final VoidCallback onOpenNotifications;
  final int unreadNotificationCount;
  final void Function(Map<String, dynamic>) onOpenSite;
  final bool isAuthenticated;
  final String? error;

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

// ─────────────────────────────────────────────────────────────────────────────
// State
// ─────────────────────────────────────────────────────────────────────────────

class _ExplorePageState extends State<ExplorePage> {
  static const _categories = <_Category>[
    _Category('Música',       Icons.music_note_rounded,      ['musica', 'music', 'concierto', 'festival']),
    _Category('Tecnología',   Icons.memory_rounded,          ['tecnologia', 'tech', 'software', 'ia']),
    _Category('Negocios',     Icons.business_center_rounded, ['negocio', 'business', 'networking']),
    _Category('Deporte',      Icons.sports_soccer_rounded,   ['deporte', 'sport', 'futbol']),
    _Category('Cultura',      Icons.theater_comedy_rounded,  ['cultura', 'cultural', 'teatro']),
    _Category('Gastronomía',  Icons.restaurant_rounded,      ['gastronomia', 'food', 'cocina']),
    _Category('Arte',         Icons.palette_rounded,         ['arte', 'art', 'exhibicion']),
    _Category('Académico',    Icons.school_rounded,          ['academico', 'curso', 'taller']),
  ];

  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  late final PageController _carouselController;
  final _pageNotifier = ValueNotifier<double>(0);

  String? _selectedCategory;
  String _searchQuery = '';
  bool _headerBlurred = false;
  Timer? _carouselTimer;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _carouselController = PageController(viewportFraction: 1.0);
    _carouselController.addListener(_onCarouselScroll);
    _scrollController.addListener(_onScroll);
    _scheduleAutoPlay();
  }

  @override
  void dispose() {
    _carouselTimer?.cancel();
    _carouselController.removeListener(_onCarouselScroll);
    _carouselController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    _pageNotifier.dispose();
    super.dispose();
  }

  // ── Scroll / auto-play ─────────────────────────────────────────────────────

  void _onScroll() {
    final blurred = _scrollController.offset > 48;
    if (blurred != _headerBlurred) {
      setState(() => _headerBlurred = blurred);
    }
  }

  void _onCarouselScroll() {
    _pageNotifier.value = _carouselController.page ?? 0;
  }

  void _scheduleAutoPlay() {
    _carouselTimer?.cancel();
    _carouselTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_carouselController.hasClients) return;
      final featured = _featuredItems;
      if (featured.length <= 1) return;
      final current = _carouselController.page?.round() ?? 0;
      final next = (current + 1) % featured.length;
      _carouselController.animateToPage(
        next,
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  void _pauseAutoPlay() {
    _carouselTimer?.cancel();
    _carouselTimer = null;
  }

  void _resumeAutoPlay() {
    if (_carouselTimer == null) _scheduleAutoPlay();
  }

  // ── Computed data ──────────────────────────────────────────────────────────

  List<EventItem> get _allItems =>
      widget.events.map(EventItem.fromJson).toList();

  List<EventItem> get _featuredItems {
    final all = _allItems;
    if (all.isEmpty) return [];
    // Prefer confirmed events with images; otherwise take first 5
    final withImage = all.where((e) =>
      e.isConfirmed && e.imageUrl != null && e.imageUrl!.isNotEmpty,
    ).take(5).toList();
    return withImage.isNotEmpty ? withImage : all.take(5).toList();
  }

  List<EventItem> get _filteredItems {
    final q = _searchQuery.toLowerCase().trim();
    final cat = _selectedCategory;
    return _allItems.where((e) {
      final matchSearch = q.isEmpty ||
          e.name.toLowerCase().contains(q) ||
          (e.description ?? '').toLowerCase().contains(q) ||
          (e.site?.city ?? '').toLowerCase().contains(q);

      if (!matchSearch) return false;
      if (cat == null) return true;

      final catDef = _categories.where((c) => c.label == cat).firstOrNull;
      if (catDef == null) return true;
      final hay = '${e.name} ${e.category ?? ''} ${e.type ?? ''} ${e.description ?? ''}'
          .toLowerCase();
      return catDef.keywords.any(hay.contains);
    }).toList();
  }

  List<EventItem> get _upcomingItems {
    final now = DateTime.now();
    final cutoff = now.add(const Duration(hours: 4));
    final soon = _filteredItems
        .where((e) => e.startTime != null &&
            e.startTime!.isAfter(now) &&
            e.startTime!.isBefore(cutoff))
        .toList();
    if (soon.isNotEmpty) return soon;
    // Fallback: next 6 upcoming
    final next = _filteredItems
        .where((e) => e.startTime?.isAfter(now) == true)
        .take(6)
        .toList();
    return next.isNotEmpty ? next : _filteredItems.take(6).toList();
  }

  String _timeUntilLabel(DateTime? startTime) {
    if (startTime == null) return '';
    final diff = startTime.difference(DateTime.now());
    if (diff.isNegative) return 'En curso';
    if (diff.inMinutes < 60) return 'En ${diff.inMinutes}min';
    if (diff.inHours < 4) return 'En ${diff.inHours}h';
    return '';
  }

  IconData get _timeIcon {
    final hour = DateTime.now().hour;
    if (hour >= 6 && hour < 12) return Icons.wb_sunny_rounded;
    if (hour >= 12 && hour < 18) return Icons.light_mode_rounded;
    if (hour >= 18 && hour < 21) return Icons.wb_twilight_rounded;
    return Icons.nightlight_round;
  }

  Map<String, dynamic>? _findRawEvent(EventItem event) {
    for (final raw in widget.events) {
      if (raw['id'] == event.id) {
        return raw;
      }
    }
    return null;
  }

  Future<void> _openEventDetail(
    EventItem event, {
    required String heroTag,
  }) async {
    final raw = _findRawEvent(event);
    HapticFeedback.selectionClick();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EventsDetailPage(
          item: event,
          heroTag: heroTag,
          initiallyFavorite: raw == null ? false : widget.isFavorite(raw),
          onToggleFavorite: raw == null
              ? null
              : (_) async {
                  widget.onToggleFavorite(raw);
                },
          onPrimaryAction: raw == null || widget.onBuyTicket == null
              ? null
              : () => widget.onBuyTicket!(raw),
          onOpenWallet: widget.onOpenWallet,
        ),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        onRefresh: widget.onRefresh,
        color: AppColors.primary,
        backgroundColor: AppColors.surface,
        child: CustomScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Floating header
            SliverPersistentHeader(
              pinned: true,
              delegate: _HeaderDelegate(
                blurred: _headerBlurred,
                notificationCount: widget.unreadNotificationCount,
                onNotificationTap: widget.onOpenNotifications,
              ),
            ),

            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Search bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: _SearchBar(
                      controller: _searchController,
                      onChanged: (v) => setState(() => _searchQuery = v),
                    ),
                  ).animate(delay: 60.ms).fadeIn(duration: 300.ms).slideY(begin: 0.1, end: 0),

                  const SizedBox(height: 24),

                  // Hero carousel
                  _HeroCarousel(
                    items: _featuredItems,
                    isLoading: widget.isLoading,
                    controller: _carouselController,
                    pageNotifier: _pageNotifier,
                    onEventTap: _openEventDetail,
                    isFavorite: (e) => widget.isFavorite(
                      widget.events.firstWhere(
                        (m) => m['id'] == e.id,
                        orElse: () => <String, dynamic>{},
                      ),
                    ),
                    onFavoriteTap: (e) {
                      final raw = widget.events.firstWhere(
                        (m) => m['id'] == e.id,
                        orElse: () => <String, dynamic>{},
                      );
                      widget.onToggleFavorite(raw);
                    },
                    onDragStart: _pauseAutoPlay,
                    onDragEnd: _resumeAutoPlay,
                  ).animate(delay: 100.ms).fadeIn(duration: 400.ms),

                  const SizedBox(height: 24),

                  // Category chips
                  _CategoryRow(
                    categories: _categories,
                    selected: _selectedCategory,
                    onSelect: (label) => setState(() =>
                        _selectedCategory = _selectedCategory == label ? null : label),
                  ).animate(delay: 140.ms).fadeIn(duration: 350.ms),

                  const SizedBox(height: 28),

                  // "Hoy" section
                  _SectionHeader(
                    icon: _timeIcon,
                    title: 'Próximos',
                    subtitle: 'Eventos en las próximas 4 horas',
                    iconColor: AppColors.warning,
                  ).animate(delay: 180.ms).fadeIn(duration: 300.ms),

                  const SizedBox(height: 14),

                  _UpcomingList(
                    items: _upcomingItems,
                    isLoading: widget.isLoading,
                    onEventTap: _openEventDetail,
                    isFavorite: (e) => widget.isFavorite(
                      widget.events.firstWhere(
                        (m) => m['id'] == e.id,
                        orElse: () => <String, dynamic>{},
                      ),
                    ),
                    onFavoriteTap: (e) {
                      final raw = widget.events.firstWhere(
                        (m) => m['id'] == e.id,
                        orElse: () => <String, dynamic>{},
                      );
                      widget.onToggleFavorite(raw);
                    },
                    timeUntilLabel: _timeUntilLabel,
                  ),

                  const SizedBox(height: 32),

                  // Sites section
                  _SectionHeader(
                    icon: Icons.location_city_rounded,
                    title: 'Sedes Recomendadas',
                    subtitle: 'Recintos y venues destacados',
                    iconColor: AppColors.secondary,
                  ).animate(delay: 200.ms).fadeIn(duration: 300.ms),

                  const SizedBox(height: 14),

                  _SitesRow(
                    sites: widget.sites,
                    isLoading: widget.isLoading,
                    onOpenSite: widget.onOpenSite,
                  ),

                  const SizedBox(height: 100),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Floating header
// ─────────────────────────────────────────────────────────────────────────────

class _HeaderDelegate extends SliverPersistentHeaderDelegate {
  const _HeaderDelegate({
    required this.blurred,
    required this.notificationCount,
    required this.onNotificationTap,
  });

  final bool blurred;
  final int notificationCount;
  final VoidCallback onNotificationTap;

  @override
  double get minExtent => 72;
  @override
  double get maxExtent => 72;

  @override
  bool shouldRebuild(_HeaderDelegate old) =>
      old.blurred != blurred ||
      old.notificationCount != notificationCount;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      color: blurred
          ? AppColors.background.withValues(alpha: 0.0)
          : Colors.transparent,
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: blurred ? 18 : 0,
            sigmaY: blurred ? 18 : 0,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: blurred
                  ? AppColors.surface.withValues(alpha: 0.72)
                  : Colors.transparent,
              border: blurred
                  ? Border(
                      bottom: BorderSide(
                        color: AppColors.border.withValues(alpha: 0.5),
                      ),
                    )
                  : null,
            ),
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top,
              left: 20,
              right: 16,
            ),
            height: 72 + MediaQuery.of(context).padding.top,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Gradient title
                ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (bounds) => const LinearGradient(
                    colors: AppColors.gradientPrimary,
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ).createShader(bounds),
                  child: Text(
                    'Explorar',
                    style: AppTextStyles.displaySmall.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ),

                const Spacer(),

                // Notification bell with badge
                GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onNotificationTap();
                  },
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Icon(
                          Icons.notifications_none_rounded,
                          color: AppColors.textSecondary,
                          size: 22,
                        ),
                      ),
                      if (notificationCount > 0)
                        Positioned(
                          top: -4,
                          right: -4,
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 18,
                              minHeight: 18,
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(
                              color: AppColors.accent,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: AppColors.background,
                                width: 1.5,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                notificationCount > 99
                                    ? '99+'
                                    : '$notificationCount',
                                style: AppTextStyles.caption.copyWith(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          )
                              .animate(onPlay: (c) => c.repeat(reverse: true))
                              .scaleXY(
                                begin: 0.9,
                                end: 1.05,
                                duration: 900.ms,
                                curve: Curves.easeInOut,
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

// ─────────────────────────────────────────────────────────────────────────────
// Search bar
// ─────────────────────────────────────────────────────────────────────────────

class _SearchBar extends StatefulWidget {
  const _SearchBar({required this.controller, required this.onChanged});
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  State<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<_SearchBar> {
  final _focus = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() => _focused = _focus.hasFocus));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _focused ? AppColors.primary : AppColors.border,
          width: _focused ? 1.5 : 1,
        ),
        boxShadow: _focused ? AppShadows.glow(AppColors.primary, opacity: 0.12) : null,
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 14),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              child: Icon(
                Icons.search_rounded,
                color: _focused ? AppColors.primary : AppColors.textSecondary,
                size: 20,
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              onChanged: widget.onChanged,
              style: AppTextStyles.bodyMedium,
              decoration: InputDecoration(
                hintText: '¿Qué plan buscas hoy?',
                hintStyle: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textDisabled,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 14,
                ),
              ),
            ),
          ),
          // Filter icon button
          GestureDetector(
            onTap: () => HapticFeedback.selectionClick(),
            child: Container(
              margin: const EdgeInsets.only(right: 6),
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.tune_rounded,
                color: AppColors.primary,
                size: 18,
              ),
            )
                .animate(onPlay: (c) => c.addStatusListener((s) {}))
                .shimmer(duration: 0.ms),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Hero carousel
// ─────────────────────────────────────────────────────────────────────────────

class _HeroCarousel extends StatelessWidget {
  const _HeroCarousel({
    required this.items,
    required this.isLoading,
    required this.controller,
    required this.pageNotifier,
    required this.onEventTap,
    required this.isFavorite,
    required this.onFavoriteTap,
    required this.onDragStart,
    required this.onDragEnd,
  });

  final List<EventItem> items;
  final bool isLoading;
  final PageController controller;
  final ValueNotifier<double> pageNotifier;
  final void Function(EventItem event, {required String heroTag}) onEventTap;
  final bool Function(EventItem) isFavorite;
  final void Function(EventItem) onFavoriteTap;
  final VoidCallback onDragStart;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    if (isLoading && items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: ShimmerLoader.card(height: 320),
      );
    }

    if (items.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 320,
      child: Column(
        children: [
          Expanded(
            child: GestureDetector(
              onHorizontalDragStart: (_) => onDragStart(),
              onHorizontalDragEnd: (_) => onDragEnd(),
              child: PageView.builder(
                controller: controller,
                itemCount: items.length,
                itemBuilder: (ctx, i) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _CarouselSlide(
                    event: items[i],
                    index: i,
                    pageNotifier: pageNotifier,
                    onTap: () => onEventTap(
                      items[i],
                      heroTag: 'carousel_image_${items[i].id}',
                    ),
                    isFavorite: isFavorite(items[i]),
                    onFavoriteTap: () => onFavoriteTap(items[i]),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Dot indicators
          ValueListenableBuilder<double>(
            valueListenable: pageNotifier,
            builder: (_, page, _) => Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(items.length, (i) {
                final active = (page - i).abs() < 0.5;
                return _DotIndicator(active: active);
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _CarouselSlide extends StatelessWidget {
  const _CarouselSlide({
    required this.event,
    required this.index,
    required this.pageNotifier,
    required this.onTap,
    required this.isFavorite,
    required this.onFavoriteTap,
  });

  final EventItem event;
  final int index;
  final ValueNotifier<double> pageNotifier;
  final VoidCallback onTap;
  final bool isFavorite;
  final VoidCallback onFavoriteTap;

  @override
  Widget build(BuildContext context) {
    return EventCardWow(
      event: event,
      onTap: onTap,
      isFavorite: isFavorite,
      onFavoriteTap: onFavoriteTap,
      height: 280,
      heroTagPrefix: 'carousel',
      animationDelay: Duration(milliseconds: index * 60),
    );
  }
}

class _DotIndicator extends StatelessWidget {
  const _DotIndicator({required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      width: active ? 20 : 6,
      height: 6,
      decoration: BoxDecoration(
        color: active ? AppColors.primary : AppColors.border,
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Category chips row
// ─────────────────────────────────────────────────────────────────────────────

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.categories,
    required this.selected,
    required this.onSelect,
  });

  final List<_Category> categories;
  final String? selected;
  final void Function(String) onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final cat = categories[i];
          return AnimatedChip(
            label: cat.label,
            icon: cat.icon,
            isSelected: selected == cat.label,
            onTap: () => onSelect(cat.label),
          ).animate(delay: Duration(milliseconds: i * 40))
           .fadeIn(duration: 250.ms)
           .slideX(begin: 0.15, end: 0, duration: 250.ms);
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Section header
// ─────────────────────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.iconColor = AppColors.primary,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTextStyles.titleSmall),
              Text(
                subtitle,
                style: AppTextStyles.caption,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Upcoming events list
// ─────────────────────────────────────────────────────────────────────────────

class _UpcomingList extends StatelessWidget {
  const _UpcomingList({
    required this.items,
    required this.isLoading,
    required this.onEventTap,
    required this.isFavorite,
    required this.onFavoriteTap,
    required this.timeUntilLabel,
  });

  final List<EventItem> items;
  final bool isLoading;
  final void Function(EventItem event, {required String heroTag}) onEventTap;
  final bool Function(EventItem) isFavorite;
  final void Function(EventItem) onFavoriteTap;
  final String Function(DateTime?) timeUntilLabel;

  @override
  Widget build(BuildContext context) {
    if (isLoading && items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: List.generate(
            2,
            (i) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: ShimmerEventCard(),
            ),
          ),
        ),
      );
    }

    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              const Icon(Icons.event_busy_rounded,
                  color: AppColors.textSecondary),
              const SizedBox(width: 12),
              Text(
                'No hay eventos próximos',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: items.length,
      itemBuilder: (_, i) {
        final item = items[i];
        final timeLabel = timeUntilLabel(item.startTime);
        final local = item.startTime?.toLocal();

        String cardDate(DateTime? d) {
          if (d == null) return '--';
          const days = ['LUN', 'MAR', 'MIÉ', 'JUE', 'VIE', 'SÁB', 'DOM'];
          return '${days[d.weekday - 1]} ${d.day}';
        }

        String cardTime(DateTime? d) {
          if (d == null) return '--:--';
          return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
        }

        return Stack(
          children: [
            HorizontalEventCard(
              imageUrl: item.imageUrl,
              title: item.name,
              subtitle: item.site?.displayName ?? item.category ?? '',
              date: cardDate(local),
              time: cardTime(local),
              isFavorite: isFavorite(item),
              onFavoriteTap: () => onFavoriteTap(item),
              priceLabel: item.formattedPrice,
              onTap: () => onEventTap(
                item,
                heroTag: 'upcoming_image_${item.id}',
              ),
            )
                .animate(delay: Duration(milliseconds: i * 80))
                .fadeIn(duration: 350.ms)
                .slideY(
                  begin: 0.10,
                  end: 0,
                  duration: 400.ms,
                  curve: Curves.easeOutCubic,
                ),
            if (timeLabel.isNotEmpty)
              Positioned(
                bottom: 16,
                left: 30,
                child: _PulsingTimeLabel(label: timeLabel),
              ),
          ],
        );
      },
    );
  }
}

class _PulsingTimeLabel extends StatelessWidget {
  const _PulsingTimeLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.6)),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: AppColors.accent,
          fontWeight: FontWeight.w800,
        ),
      ),
    )
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .custom(
          duration: 1100.ms,
          curve: Curves.easeInOut,
          builder: (_, value, child) => Opacity(
            opacity: 0.65 + value * 0.35,
            child: child,
          ),
        );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Sites row
// ─────────────────────────────────────────────────────────────────────────────

class _SitesRow extends StatelessWidget {
  const _SitesRow({
    required this.sites,
    required this.isLoading,
    required this.onOpenSite,
  });
  final List<Map<String, dynamic>> sites;
  final bool isLoading;
  final void Function(Map<String, dynamic>) onOpenSite;

  @override
  Widget build(BuildContext context) {
    if (isLoading && sites.isEmpty) {
      return SizedBox(
        height: 160,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: 3,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (_, _) => const ShimmerLoader.card(width: 180, height: 160),
        ),
      );
    }

    if (sites.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 160,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: sites.length.clamp(0, 8),
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, i) => _SiteCard(
          site: sites[i],
          index: i,
          onTap: () => onOpenSite(sites[i]),
        ),
      ),
    );
  }
}

class _SiteCard extends StatelessWidget {
  const _SiteCard({
    required this.site,
    required this.index,
    required this.onTap,
  });
  final Map<String, dynamic> site;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = site['name']?.toString() ?? 'Sede';
    final city = site['city']?.toString() ?? '';
    final imageUrl = site['imageUrl']?.toString();
    final isPopular = index < 3;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        width: 180,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadows.card(),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            // Image
            Positioned.fill(
              child: imageUrl != null && imageUrl.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => Container(
                        color: AppColors.surfaceLight,
                      ),
                      errorWidget: (_, _, _) => _buildPlaceholder(),
                    )
                  : _buildPlaceholder(),
            ),
            // Gradient
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.7),
                    ],
                  ),
                ),
              ),
            ),
            // Content
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (city.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.location_on_rounded,
                            size: 11, color: Colors.white60),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            city,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption.copyWith(
                              color: Colors.white60,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            // "Popular" badge
            if (isPopular)
              Positioned(
                top: 8,
                right: 8,
                child: AnimatedBadge(
                  label: 'Popular',
                  type: BadgeType.trending,
                  animate: true,
                ),
              ),
          ],
        ),
      ),
    )
        .animate(delay: Duration(milliseconds: index * 60))
        .fadeIn(duration: 300.ms)
        .slideX(begin: 0.1, end: 0, duration: 300.ms);
  }

  Widget _buildPlaceholder() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF16161E), Color(0xFF1A0B2E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(
        child: Icon(Icons.location_city_rounded,
            color: Colors.white24, size: 36),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Data classes
// ─────────────────────────────────────────────────────────────────────────────

class _Category {
  const _Category(this.label, this.icon, this.keywords);
  final String label;
  final IconData icon;
  final List<String> keywords;
}
