import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:electiva_movil/core/theme/app_colors.dart';
import 'package:electiva_movil/core/theme/app_shadows.dart';
import 'package:electiva_movil/core/theme/app_text_styles.dart';
import 'package:electiva_movil/core/widgets/animated_badge.dart';
import 'package:electiva_movil/core/widgets/shimmer_loader.dart';
import 'package:electiva_movil/features/events/data/event_item.dart';

class EventCardWow extends StatefulWidget {
  const EventCardWow({
    super.key,
    required this.event,
    required this.isFavorite,
    required this.onFavoriteTap,
    this.onTap,
    this.height = 380,
    this.heroTagPrefix = 'event',
    this.animationDelay = Duration.zero,
  });

  final EventItem event;
  final bool isFavorite;
  final VoidCallback onFavoriteTap;
  final VoidCallback? onTap;
  final double height;

  /// Prefix for the Hero tag — useful when the same event appears in multiple
  /// places (e.g. 'featured' vs 'list').
  final String heroTagPrefix;

  /// Stagger delay from the parent list.
  final Duration animationDelay;

  String get _heroTag => '${heroTagPrefix}_image_${event.id}';

  @override
  State<EventCardWow> createState() => _EventCardWowState();
}

class _EventCardWowState extends State<EventCardWow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressController;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _shadowAnim;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _pressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 130),
      reverseDuration: const Duration(milliseconds: 250),
      value: 1.0,
    );
    _scaleAnim = Tween<double>(begin: 0.98, end: 1.0).animate(
      CurvedAnimation(parent: _pressController, curve: Curves.easeOut),
    );
    _shadowAnim = Tween<double>(begin: 0.15, end: 0.35).animate(
      CurvedAnimation(parent: _pressController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _pressController.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails _) {
    if (_pressed) return;
    _pressed = true;
    _pressController.reverse();
  }

  void _onRelease() {
    if (!_pressed) return;
    _pressed = false;
    _pressController.forward();
  }

  void _onTap() {
    _onRelease();
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: (_) => _onTap(),
      onTapCancel: _onRelease,
      child: AnimatedBuilder(
        animation: _pressController,
        builder: (context, child) => Transform.scale(
          scale: _scaleAnim.value,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary
                      .withValues(alpha: _shadowAnim.value),
                  blurRadius: 32,
                  spreadRadius: -6,
                  offset: const Offset(0, 16),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: child,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            height: widget.height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // ── Layer 0: Image ───────────────────────────────────────
                _buildImage(),

                // ── Layer 1: Gradient overlay ────────────────────────────
                _buildGradient(),

                // ── Layer 2: Top row (category badge + price) ────────────
                Positioned(
                  top: 14,
                  left: 14,
                  right: 14,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.event.category != null)
                        AnimatedBadge(
                          label: _categoryLabel(widget.event.category),
                          type: _categoryBadgeType(widget.event.category),
                          animate: true,
                        ),
                      const Spacer(),
                      _buildPricePill(),
                    ],
                  ),
                ),

                // ── Layer 3: Favorite button ─────────────────────────────
                Positioned(
                  top: 56,
                  right: 14,
                  child: _FavoriteButton(
                    isFavorite: widget.isFavorite,
                    onTap: widget.onFavoriteTap,
                  ),
                ),

                // ── Layer 4: Bottom content ──────────────────────────────
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: _buildContent(),
                ),
              ],
            ),
          ),
        ),
      ),
    )
        .animate(delay: widget.animationDelay)
        .fadeIn(duration: 350.ms, curve: Curves.easeOut)
        .slideY(
          begin: 0.08,
          end: 0,
          duration: 400.ms,
          curve: Curves.easeOutCubic,
        );
  }

  // ── Image ──────────────────────────────────────────────────────────────────

  Widget _buildImage() {
    final url = widget.event.imageUrl;

    final placeholder = Container(
      color: AppColors.surface,
      child: ShimmerLoader.card(
        height: widget.height,
        borderRadius: 0,
      ),
    );

    if (url == null || url.trim().isEmpty) {
      return _buildImageFallback();
    }

    return Hero(
      tag: widget._heroTag,
      child: CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        placeholder: (_, _) => placeholder,
        errorWidget: (_, _, _) => _buildImageFallback(),
      ),
    );
  }

  Widget _buildImageFallback() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A0B2E), Color(0xFF0D0D1A)],
        ),
      ),
      child: const Center(
        child: Icon(
          Icons.event_rounded,
          size: 56,
          color: Colors.white24,
        ),
      ),
    );
  }

  // ── Gradient overlay ───────────────────────────────────────────────────────

  Widget _buildGradient() {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: 0.15),
            Colors.black.withValues(alpha: 0.55),
            Colors.black.withValues(alpha: 0.80),
          ],
          stops: const [0.0, 0.35, 0.65, 1.0],
        ),
      ),
    );
  }

  // ── Price pill ─────────────────────────────────────────────────────────────

  Widget _buildPricePill() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: widget.event.isFree
                ? AppColors.success.withValues(alpha: 0.22)
                : AppColors.secondary.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: widget.event.isFree
                  ? AppColors.success.withValues(alpha: 0.5)
                  : AppColors.secondary.withValues(alpha: 0.4),
            ),
          ),
          child: Text(
            widget.event.formattedPrice,
            style: AppTextStyles.caption.copyWith(
              color: widget.event.isFree
                  ? AppColors.success
                  : AppColors.secondary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  // ── Bottom content ─────────────────────────────────────────────────────────

  Widget _buildContent() {
    final event = widget.event;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Date line
        if (event.startTime != null)
          Row(
            children: [
              Icon(
                Icons.calendar_today_rounded,
                size: 12,
                color: AppColors.primary.withValues(alpha: 0.9),
              ),
              const SizedBox(width: 5),
              Text(
                event.formattedDateFull.toUpperCase(),
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.primary.withValues(alpha: 0.9),
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          )
              .animate(delay: widget.animationDelay + 80.ms)
              .fadeIn(duration: 250.ms)
              .slideY(begin: 0.2, end: 0, duration: 250.ms),

        const SizedBox(height: 6),

        // Title
        Text(
          event.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.titleLarge.copyWith(
            color: Colors.white,
            height: 1.15,
            shadows: [
              Shadow(
                color: Colors.black.withValues(alpha: 0.6),
                blurRadius: 8,
              ),
            ],
          ),
        )
            .animate(delay: widget.animationDelay + 160.ms)
            .fadeIn(duration: 300.ms)
            .slideY(begin: 0.2, end: 0, duration: 300.ms, curve: Curves.easeOut),

        const SizedBox(height: 10),

        // Info row (location + capacity)
        _buildInfoRow(event)
            .animate(delay: widget.animationDelay + 240.ms)
            .fadeIn(duration: 300.ms)
            .slideY(begin: 0.15, end: 0, duration: 300.ms, curve: Curves.easeOut),
      ],
    );
  }

  Widget _buildInfoRow(EventItem event) {
    return Row(
      children: [
        if (event.site != null && event.site!.displayName.isNotEmpty) ...[
          const Icon(
            Icons.location_on_rounded,
            size: 13,
            color: Color(0xFFB0B0C0),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              event.site!.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodySmall.copyWith(
                color: const Color(0xFFB0B0C0),
              ),
            ),
          ),
        ] else
          const Spacer(),
        if (event.capacity != null && event.capacity! > 0) ...[
          const SizedBox(width: 8),
          _CapacityIndicator(
            sold: event.soldTickets ?? 0,
            capacity: event.capacity!,
          ),
        ],
      ],
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  String _categoryLabel(String? raw) {
    if (raw == null) return 'Evento';
    return switch (raw.toUpperCase()) {
      'MUSIC' || 'MUSICA' || 'MUSICAL' => 'Música',
      'TECH' || 'TECHNOLOGY' || 'TECNOLOGIA' => 'Tecnología',
      'SPORTS' || 'SPORT' || 'DEPORTE' => 'Deporte',
      'CULTURE' || 'CULTURAL' || 'CULTURA' => 'Cultura',
      'FOOD' || 'GASTRONOMIA' || 'GASTRONOMY' => 'Gastronomía',
      'ART' || 'ARTE' => 'Arte',
      'BUSINESS' || 'NEGOCIOS' => 'Negocios',
      'ACADEMIC' || 'ACADEMICO' => 'Académico',
      _ => raw,
    };
  }

  BadgeType _categoryBadgeType(String? raw) {
    if (raw == null) return BadgeType.category;
    return switch (raw.toUpperCase()) {
      'MUSIC' || 'MUSICA' => BadgeType.trending,
      'TECH' || 'TECHNOLOGY' => BadgeType.info,
      'SPORTS' || 'SPORT' => BadgeType.success,
      _ => BadgeType.category,
    };
  }
}

// ── Favorite button ────────────────────────────────────────────────────────

class _FavoriteButton extends StatefulWidget {
  const _FavoriteButton({
    required this.isFavorite,
    required this.onTap,
  });

  final bool isFavorite;
  final VoidCallback onTap;

  @override
  State<_FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<_FavoriteButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      reverseDuration: const Duration(milliseconds: 300),
      value: 1.0,
    );
    _scale = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    HapticFeedback.mediumImpact();
    _controller.value = 0.0;
    _controller.forward();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _handleTap,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.black.withValues(alpha: 0.35),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.15),
              ),
            ),
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                switchInCurve: Curves.elasticOut,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (child, animation) => ScaleTransition(
                  scale: animation,
                  child: child,
                ),
                child: ScaleTransition(
                  key: ValueKey(widget.isFavorite),
                  scale: _scale,
                  child: Icon(
                    widget.isFavorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 20,
                    color: widget.isFavorite
                        ? AppColors.accent
                        : Colors.white.withValues(alpha: 0.85),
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

// ── Capacity indicator ─────────────────────────────────────────────────────

class _CapacityIndicator extends StatelessWidget {
  const _CapacityIndicator({
    required this.sold,
    required this.capacity,
  });

  final int sold;
  final int capacity;

  @override
  Widget build(BuildContext context) {
    final rate = (sold / capacity).clamp(0.0, 1.0);
    final isAlmostFull = rate >= 0.8;
    final color = isAlmostFull ? AppColors.accent : AppColors.secondary;
    final remaining = capacity - sold;

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isAlmostFull
                    ? Icons.local_fire_department_rounded
                    : Icons.people_alt_rounded,
                size: 11,
                color: color,
              ),
              const SizedBox(width: 3),
              Text(
                isAlmostFull ? '¡Últimos $remaining!' : '$remaining disponibles',
                style: AppTextStyles.caption.copyWith(
                  color: color,
                  fontSize: 11,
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

// ── Shadow extension re-export ─────────────────────────────────────────────

extension EventCardWowShadow on AppShadows {
  static List<BoxShadow> forCard(bool pressed) => pressed
      ? AppShadows.card(opacity: 0.2)
      : AppShadows.elevated(opacity: 0.4);
}
