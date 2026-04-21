import 'dart:math' as math;
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:electiva_movil/core/widgets/animated_gradient_button.dart';
import 'package:electiva_movil/core/widgets/glass_card.dart';
import 'package:electiva_movil/core/widgets/shimmer_loader.dart';
import 'package:electiva_movil/features/events/data/event_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart' as url_launcher;

class EventDetailPage extends StatefulWidget {
  const EventDetailPage({
    super.key,
    required this.item,
    this.heroTag,
    this.initiallyFavorite = false,
    this.onToggleFavorite,
    this.primaryActionLabel = 'Comprar Ticket',
    this.onPrimaryAction,
    this.showPurchaseSuccessFlow = true,
    this.onOpenWallet,
  });

  final EventItem item;
  final String? heroTag;
  final bool initiallyFavorite;
  final Future<void> Function(bool isFavorite)? onToggleFavorite;
  final String? primaryActionLabel;
  final Future<bool> Function()? onPrimaryAction;
  final bool showPurchaseSuccessFlow;
  final VoidCallback? onOpenWallet;

  @override
  State<EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends State<EventDetailPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bottomBarController;
  late bool _isFavorite;
  bool _descriptionExpanded = false;
  bool _processingPrimaryAction = false;

  EventItem get _item => widget.item;

  String? get _imageUrl {
    final value = _item.imageUrl?.trim();
    if (value == null || value.isEmpty) {
      return null;
    }
    return value;
  }

  String get _categoryLabel {
    final raw = (_item.category ?? _item.type ?? 'Evento').trim();
    if (raw.isEmpty) {
      return 'Evento';
    }
    return raw;
  }

  bool get _isTrending =>
      _item.occupancyRate >= 0.75 || (_item.soldTickets ?? 0) >= 80;

  int get _remainingCapacity {
    final capacity = _item.capacity;
    if (capacity == null) {
      return 0;
    }
    return math.max(0, capacity - (_item.soldTickets ?? 0));
  }

  int get _friendsInterested {
    final sold = _item.soldTickets ?? 0;
    return sold <= 0 ? 12 : sold.clamp(6, 18).toInt();
  }

  @override
  void initState() {
    super.initState();
    _isFavorite = widget.initiallyFavorite;
    _bottomBarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..forward();
  }

  @override
  void dispose() {
    _bottomBarController.dispose();
    super.dispose();
  }

  Future<void> _handleFavoriteToggle() async {
    HapticFeedback.selectionClick();
    setState(() => _isFavorite = !_isFavorite);
    await widget.onToggleFavorite?.call(_isFavorite);
  }

  Future<void> _handleDescriptionToggle() async {
    HapticFeedback.lightImpact();
    setState(() => _descriptionExpanded = !_descriptionExpanded);
  }

  Future<void> _openMaps() async {
    final rawUrl = _item.site?.mapsUrl?.trim();
    if (rawUrl == null || rawUrl.isEmpty) {
      return;
    }

    final url = Uri.tryParse(rawUrl);
    if (url == null) {
      return;
    }

    if (await url_launcher.canLaunchUrl(url)) {
      await url_launcher.launchUrl(url);
    }
  }

  Future<void> _handlePrimaryAction() async {
    if (_processingPrimaryAction || widget.primaryActionLabel == null) {
      return;
    }

    HapticFeedback.heavyImpact();
    setState(() => _processingPrimaryAction = true);

    bool success = true;
    try {
      success = await widget.onPrimaryAction?.call() ?? true;
    } catch (error) {
      success = false;
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) {
        setState(() => _processingPrimaryAction = false);
      }
    }

    if (!mounted || !success) {
      return;
    }

    if (widget.showPurchaseSuccessFlow) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black.withValues(alpha: 0.45),
        builder: (_) => const _PurchaseSuccessDialog(),
      );
      if (!mounted) {
        return;
      }
    }

    if (widget.onOpenWallet != null) {
      Navigator.of(context).pop();
      widget.onOpenWallet!.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: AppTheme.screenBackdropGradient,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            _buildHeroSliver(context),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 160),
              sliver: SliverList(
                delegate: SliverChildListDelegate(
                  [
                    _buildTitleBlock(),
                    const SizedBox(height: 28),
                    _buildInfoGrid(context),
                    const SizedBox(height: 28),
                    _buildSocialProof(),
                    const SizedBox(height: 28),
                    _buildDescriptionCard(),
                    const SizedBox(height: 28),
                    _buildVenueCard(),
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: widget.primaryActionLabel == null
            ? null
            : _StickyBottomBar(
                controller: _bottomBarController,
                priceLabel: _item.formattedPrice,
                actionLabel: widget.primaryActionLabel!,
                processing: _processingPrimaryAction,
                onPressed: _handlePrimaryAction,
              ),
      ),
    );
  }

  Widget _buildHeroSliver(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.45;

    return SliverAppBar(
      expandedHeight: height,
      pinned: false,
      stretch: true,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      leadingWidth: 72,
      leading: Padding(
        padding: const EdgeInsets.only(left: 16, top: 10, bottom: 10),
        child: _BlurCircleButton(
          icon: Icons.arrow_back_ios_new_rounded,
          onTap: () => Navigator.of(context).maybePop(),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16, top: 10, bottom: 10),
          child: _BlurCircleButton(
            icon: _isFavorite
                ? Icons.favorite_rounded
                : Icons.favorite_border_rounded,
            iconColor: _isFavorite ? AppColors.accent : Colors.white,
            onTap: _handleFavoriteToggle,
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        stretchModes: const [
          StretchMode.zoomBackground,
          StretchMode.blurBackground,
        ],
        background: Stack(
          fit: StackFit.expand,
          children: [
            _HeroEventImage(
              heroTag: widget.heroTag,
              imageUrl: _imageUrl,
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.08),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.32),
                    Colors.black.withValues(alpha: 0.88),
                  ],
                  stops: const [0.0, 0.25, 0.62, 1.0],
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 26,
              child: _buildHeroMeta(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroMeta() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_item.startTime != null)
          Row(
            children: [
              Icon(
                Icons.calendar_today_rounded,
                size: 14,
                color: AppTheme.brandPrimary,
              ),
              const SizedBox(width: 6),
              Text(
                _item.formattedDateFull.toUpperCase(),
                style: AppTextStyles.caption.copyWith(
                  color: AppTheme.brandPrimary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
            ],
          ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.15),
        const SizedBox(height: 10),
        Text(
          _item.name,
          style: GoogleFonts.poppins(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            height: 1.05,
          ),
        ).animate().fadeIn(delay: 80.ms, duration: 320.ms).slideY(begin: 0.18),
        if ((_item.site?.displayName ?? '').isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.location_on_rounded,
                size: 16,
                color: Colors.white.withValues(alpha: 0.8),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _item.site!.displayName,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: Colors.white.withValues(alpha: 0.78),
                  ),
                ),
              ),
            ],
          )
              .animate()
              .fadeIn(delay: 150.ms, duration: 300.ms)
              .slideY(begin: 0.16),
        ],
      ],
    );
  }

  Widget _buildTitleBlock() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _TopBadge(
              icon: Icons.category_rounded,
              label: _categoryLabel,
              accent: AppTheme.accentViolet,
            ),
            if (_isTrending)
              const _TopBadge(
                icon: Icons.trending_up_rounded,
                label: 'Trending',
                accent: AppColors.warning,
              ),
          ],
        )
            .animate()
            .fadeIn(delay: 100.ms, duration: 300.ms)
            .slideY(begin: 0.16),
        const SizedBox(height: 18),
        Text(
          _item.name,
          style: AppTextStyles.displaySmall.copyWith(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w800,
            height: 1.05,
          ),
        ).animate().fadeIn(delay: 160.ms, duration: 340.ms).slideY(begin: 0.14),
      ],
    );
  }

  Widget _buildInfoGrid(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 360 ? 1 : 2;
        final ratio = columns == 1 ? 2.8 : 1.18;
        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: columns,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          childAspectRatio: ratio,
          children: [
            _DetailInfoCard(
              icon: Icons.calendar_today_rounded,
              label: 'Fecha y hora',
              value: _item.formattedDateFull,
              accent: AppTheme.brandPrimary,
            ).animate().fadeIn(delay: 220.ms, duration: 280.ms).slideY(begin: 0.14),
            _DetailInfoCard(
              icon: Icons.location_on_rounded,
              label: 'Ubicacion',
              value: (_item.site?.displayName ?? 'Por confirmar'),
              hint: _item.site?.mapsUrl == null ? null : 'Abrir en Maps',
              accent: AppTheme.accentTeal,
              onTap: _item.site?.mapsUrl == null ? null : _openMaps,
            ).animate().fadeIn(delay: 270.ms, duration: 280.ms).slideY(begin: 0.14),
            _DetailInfoCard(
              icon: Icons.payments_rounded,
              label: 'Precio',
              value: _item.formattedPrice,
              accent: AppTheme.accentOrange,
            ).animate().fadeIn(delay: 320.ms, duration: 280.ms).slideY(begin: 0.14),
            _DetailInfoCard(
              icon: Icons.people_alt_rounded,
              label: 'Capacidad restante',
              value: _item.capacity == null
                  ? 'Flexible'
                  : '$_remainingCapacity cupos',
              hint: _item.capacity == null
                  ? null
                  : '${_item.soldTickets ?? 0} vendidos',
              accent: _remainingCapacity <= 10 && _item.capacity != null
                  ? AppColors.warning
                  : AppColors.success,
            ).animate().fadeIn(delay: 370.ms, duration: 280.ms).slideY(begin: 0.14),
          ],
        );
      },
    );
  }

  Widget _buildSocialProof() {
    final sold = _item.soldTickets ?? 0;
    final progress = _item.capacity == null || _item.capacity == 0
        ? 0.65
        : _item.occupancyRate.clamp(0.0, 1.0).toDouble();

    return GlassCard(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Social Proof',
                  style: AppTextStyles.titleLarge.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: 96,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress,
                      backgroundColor: AppColors.surfaceLight,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        _isTrending ? AppColors.warning : AppColors.success,
                      ),
                      minHeight: 8,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              '$_friendsInterested amigos interesados',
              style: AppTextStyles.bodyLarge.copyWith(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: List.generate(
                        6,
                        (index) => Positioned(
                          left: index * 24,
                          child: _AnimatedAvatar(index: index),
                        ),
                      ),
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${sold == 0 ? 124 : sold}',
                      style: GoogleFonts.poppins(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.brandPrimary,
                      ),
                    ),
                    Text(
                      'asistentes',
                      style: AppTextStyles.caption.copyWith(
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: 420.ms, duration: 320.ms).slideY(begin: 0.12);
  }

  Widget _buildDescriptionCard() {
    final text = (_item.description ?? '').trim();

    return GlassCard(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.description_rounded,
                  color: AppTheme.brandPrimary,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Text(
                  'Descripcion del evento',
                  style: AppTextStyles.titleLarge.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              text.isEmpty ? 'Sin descripcion disponible.' : text,
              maxLines: _descriptionExpanded ? null : 4,
              overflow:
                  _descriptionExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
              style: AppTextStyles.bodyLarge.copyWith(
                color: AppTheme.textSecondary,
                height: 1.65,
              ),
            ),
            if (text.isNotEmpty) ...[
              const SizedBox(height: 12),
              GestureDetector(
                onTap: _handleDescriptionToggle,
                child: Text(
                  _descriptionExpanded ? 'Leer menos' : 'Leer mas',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppTheme.brandPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ).animate().fadeIn(delay: 500.ms, duration: 320.ms).slideY(begin: 0.12);
  }

  Widget _buildVenueCard() {
    final site = _item.site;
    if (site == null) {
      return const SizedBox.shrink();
    }

    return GlassCard(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.location_city_rounded,
                  color: AppTheme.accentViolet,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Text(
                  'Info de la sede',
                  style: AppTextStyles.titleLarge.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _VenueMapCard(
              title: site.name ?? 'Sede del evento',
              subtitle:
                  '${site.address ?? 'Direccion por confirmar'}${site.city == null ? '' : ' · ${site.city}'}',
              onTap: site.mapsUrl == null ? null : _openMaps,
            ),
            const SizedBox(height: 16),
            _VenueLine(
              icon: Icons.storefront_rounded,
              label: 'Nombre',
              value: site.name ?? 'Por confirmar',
            ),
            _VenueLine(
              icon: Icons.map_rounded,
              label: 'Direccion',
              value: site.address ?? 'Por confirmar',
            ),
            _VenueLine(
              icon: Icons.pin_drop_rounded,
              label: 'Ciudad',
              value: site.city ?? 'Por confirmar',
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: 580.ms, duration: 320.ms).slideY(begin: 0.12);
  }
}

class _HeroEventImage extends StatelessWidget {
  const _HeroEventImage({
    required this.heroTag,
    required this.imageUrl,
  });

  final String? heroTag;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final child = imageUrl == null
        ? Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF16161E), Color(0xFF0F172A)],
              ),
            ),
            child: const Center(
              child: Icon(
                Icons.event_rounded,
                size: 74,
                color: Colors.white24,
              ),
            ),
          )
        : CachedNetworkImage(
            imageUrl: imageUrl!,
            fit: BoxFit.cover,
            placeholder: (_, _) => ShimmerLoader.card(borderRadius: 0),
            errorWidget: (_, _, _) => Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF16161E), Color(0xFF0F172A)],
                ),
              ),
              child: const Center(
                child: Icon(
                  Icons.event_rounded,
                  size: 74,
                  color: Colors.white24,
                ),
              ),
            ),
          );

    if (heroTag == null) {
      return child;
    }

    return Hero(tag: heroTag!, child: child);
  }
}

class _BlurCircleButton extends StatelessWidget {
  const _BlurCircleButton({
    required this.icon,
    required this.onTap,
    this.iconColor = Colors.white,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Material(
          color: Colors.black.withValues(alpha: 0.28),
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(icon, color: iconColor, size: 20),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBadge extends StatelessWidget {
  const _TopBadge({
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.26)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: accent),
          const SizedBox(width: 7),
          Text(
            label,
            style: AppTextStyles.labelMedium.copyWith(
              color: accent,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailInfoCard extends StatelessWidget {
  const _DetailInfoCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
    this.hint,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? hint;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadows.card(opacity: 0.28),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accent, size: 20),
          ),
          const SizedBox(height: 14),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Text(
              value,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.titleSmall.copyWith(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w800,
                height: 1.25,
              ),
            ),
          ),
          if (hint != null) ...[
            const SizedBox(height: 8),
            Text(
              hint!,
              style: AppTextStyles.caption.copyWith(
                color: accent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );

    if (onTap == null) {
      return content;
    }

    return GestureDetector(
      onTap: onTap,
      child: content,
    );
  }
}

class _AnimatedAvatar extends StatelessWidget {
  const _AnimatedAvatar({required this.index});

  final int index;

  static const _colors = [
    Color(0xFF5B8CFF),
    Color(0xFFFF7A59),
    Color(0xFF00C2A8),
    Color(0xFFF3B700),
    Color(0xFF9D4EDD),
    Color(0xFFFF4D8D),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _colors[index % _colors.length],
        border: Border.all(color: AppColors.surface, width: 3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Center(
        child: Text(
          String.fromCharCode(65 + index),
          style: AppTextStyles.labelLarge.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    )
        .animate(delay: Duration(milliseconds: 70 * index))
        .fadeIn(duration: 240.ms)
        .slideX(begin: -0.4, duration: 300.ms, curve: Curves.easeOutCubic)
        .scale(begin: const Offset(0.7, 0.7), duration: 260.ms);
  }
}

class _VenueMapCard extends StatelessWidget {
  const _VenueMapCard({
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      height: 176,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppTheme.accentSky,
            AppTheme.brandPrimary,
            AppTheme.accentViolet,
          ],
        ),
        boxShadow: AppShadows.glow(AppTheme.brandPrimary, opacity: 0.18),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _MapGridPainter(),
            ),
          ),
          Positioned(
            right: 18,
            top: 18,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.map_outlined, size: 14, color: Colors.white),
                  SizedBox(width: 6),
                  Text(
                    'Maps',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 18,
            right: 18,
            bottom: 18,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.location_pin,
                      color: Colors.white,
                      size: 28,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.titleMedium.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (onTap == null) {
      return card;
    }

    return GestureDetector(
      onTap: onTap,
      child: card,
    );
  }
}

class _VenueLine extends StatelessWidget {
  const _VenueLine({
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
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppTheme.surfaceRaised,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: AppTheme.textSecondary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyles.caption.copyWith(
                    color: AppTheme.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: AppTheme.textPrimary,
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

class _StickyBottomBar extends StatelessWidget {
  const _StickyBottomBar({
    required this.controller,
    required this.priceLabel,
    required this.actionLabel,
    required this.processing,
    required this.onPressed,
  });

  final AnimationController controller;
  final String priceLabel;
  final String actionLabel;
  final bool processing;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final value = Curves.easeOutCubic.transform(controller.value);
        return Transform.translate(
          offset: Offset(0, (1 - value) * 120),
          child: child,
        );
      },
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Container(
            padding: EdgeInsets.fromLTRB(
              18,
              14,
              18,
              MediaQuery.paddingOf(context).bottom + 16,
            ),
            decoration: BoxDecoration(
              color: AppColors.background.withValues(alpha: 0.82),
              border: Border(
                top: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Desde',
                        style: AppTextStyles.caption.copyWith(
                          color: AppTheme.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        priceLabel,
                        style: GoogleFonts.poppins(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                AnimatedGradientButton(
                  text: actionLabel,
                  icon: Icons.shopping_cart_rounded,
                  isLoading: processing,
                  onPressed: onPressed,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppTheme.brandPrimary, AppTheme.brandGradientEnd],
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

class _PurchaseSuccessDialog extends StatefulWidget {
  const _PurchaseSuccessDialog();

  @override
  State<_PurchaseSuccessDialog> createState() => _PurchaseSuccessDialogState();
}

class _PurchaseSuccessDialogState extends State<_PurchaseSuccessDialog> {
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 1350), () {
      if (mounted) {
        Navigator.of(context).pop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: SizedBox(
        height: 260,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            ...List.generate(
              18,
              (index) => _ConfettiPiece(index: index),
            ),
            Center(
              child: Container(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppTheme.brandPrimary,
                      AppTheme.brandGradientEnd,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: AppShadows.glow(
                    AppTheme.brandPrimary,
                    opacity: 0.28,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.celebration_rounded,
                      size: 52,
                      color: Colors.white,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Compra lista',
                      style: AppTextStyles.titleLarge.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Tu ticket ya va camino a la wallet.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: Colors.white.withValues(alpha: 0.88),
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              )
                  .animate()
                  .fadeIn(duration: 220.ms)
                  .scale(
                    begin: const Offset(0.8, 0.8),
                    curve: Curves.elasticOut,
                    duration: 420.ms,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfettiPiece extends StatelessWidget {
  const _ConfettiPiece({required this.index});

  final int index;

  static const _palette = [
    AppTheme.brandPrimary,
    AppTheme.brandGradientEnd,
    AppColors.warning,
    AppColors.success,
    AppTheme.accentViolet,
    AppTheme.accentTeal,
  ];

  @override
  Widget build(BuildContext context) {
    final dx = (index % 6) * 42.0;
    final dy = (index ~/ 6) * 34.0;
    final size = 10.0 + (index % 3) * 4;

    return Positioned(
      left: 16 + dx,
      top: 8 + dy,
      child: Container(
        width: size,
        height: size * 0.7,
        decoration: BoxDecoration(
          color: _palette[index % _palette.length],
          borderRadius: BorderRadius.circular(999),
        ),
      )
          .animate(delay: Duration(milliseconds: 24 * index))
          .fadeIn(duration: 120.ms)
          .slideY(
            begin: -1.4,
            end: 1.2,
            duration: 900.ms,
            curve: Curves.easeIn,
          )
          .rotate(duration: 700.ms),
    );
  }
}

class _MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    for (double x = 18; x < size.width; x += 34) {
      canvas.drawLine(Offset(x, 0), Offset(x - 14, size.height), paint);
    }

    for (double y = 20; y < size.height; y += 28) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y - 12), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
