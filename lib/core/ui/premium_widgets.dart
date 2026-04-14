import 'dart:ui';
import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:flutter/material.dart';

/// Glassmorphism tag/chip for categories.
class GlassChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;

  const GlassChip({
    super.key,
    required this.icon,
    required this.label,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: (color ?? Colors.white).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: (color ?? Colors.white).withValues(alpha: 0.12),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color ?? Colors.white, size: 16),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color ?? Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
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

class MetaPill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? color;

  const MetaPill({
    super.key,
    required this.icon,
    required this.text,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: (color ?? Colors.white).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: (color ?? Colors.white).withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color ?? Colors.white),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              color: color ?? Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// High-impact button with exterior glow.
class PrimaryGlowButton extends StatefulWidget {
  final String text;
  final IconData icon;
  final VoidCallback? onTap;
  final Color? color;

  const PrimaryGlowButton({
    super.key,
    required this.text,
    required this.icon,
    this.onTap,
    this.color,
  });

  @override
  State<PrimaryGlowButton> createState() => _PrimaryGlowButtonState();
}

class _PrimaryGlowButtonState extends State<PrimaryGlowButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final baseColor = widget.color ?? AppTheme.brandPrimary;
    
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            colors: [
              baseColor,
              baseColor.withValues(alpha: 0.7),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: baseColor.withValues(alpha: _hovered ? 0.45 : 0.26),
              blurRadius: _hovered ? 28 : 18,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(widget.icon, color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        widget.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15, // Reduced from 17 for better fit
                          fontWeight: FontWeight.w800,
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

/// Transparent button for secondary actions.
class GhostIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const GhostIconButton({super.key, required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: Colors.white.withValues(alpha: 0.08),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          ),
          child: Icon(
            icon,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

/// The premium animated card for events.
class PremiumEventCard extends StatefulWidget {
  final String title;
  final String venue;
  final String city;
  final String dateText;
  final String priceText;
  final String category;
  final String? imageUrl;
  final bool isFavorite;
  final double height;
  final VoidCallback? onTap;
  final VoidCallback? onFavoriteTap;

  const PremiumEventCard({
    super.key,
    required this.title,
    required this.venue,
    required this.city,
    required this.dateText,
    required this.priceText,
    required this.category,
    this.imageUrl,
    this.isFavorite = false,
    this.height = 420,
    this.onTap,
    this.onFavoriteTap,
  });

  @override
  State<PremiumEventCard> createState() => _PremiumEventCardState();
}

class _PremiumEventCardState extends State<PremiumEventCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final scale = _pressed ? 0.985 : 1.0;
    final glowOpacity = _pressed ? 0.32 : 0.18;

    return GestureDetector(
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: scale,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            boxShadow: [
              BoxShadow(
                color: AppTheme.brandPrimary.withValues(alpha: glowOpacity),
                blurRadius: 40,
                spreadRadius: 1,
                offset: const Offset(0, 16),
              ),
              const BoxShadow(
                color: Colors.black54,
                blurRadius: 28,
                offset: Offset(0, 18),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: widget.imageUrl != null && widget.imageUrl!.isNotEmpty
                  ? Image.network(
                    widget.imageUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _buildPlaceholder(),
                  )
                  : _buildPlaceholder(),
                ),
              ),
              // Gradient Overlay
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.10),
                          Colors.black.withValues(alpha: 0.25),
                          Colors.black.withValues(alpha: 0.72),
                          const Color(0xFF09070F).withValues(alpha: 0.96),
                        ],
                        stops: const [0.0, 0.35, 0.72, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
              // Glass Border
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(32),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 2, sigmaY: 2),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.20),
                          width: 1.1,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // Upper Actions
              Positioned(
                top: 16,
                left: 16,
                right: 16,
                child: Row(
                  children: [
                    Flexible(
                      child: GlassChip(
                        icon: Icons.graphic_eq_rounded,
                        label: widget.category,
                      ),
                    ),
                    const SizedBox(width: 8),
                    MetaPill(
                      icon: Icons.local_offer_rounded,
                      text: widget.priceText,
                      color: AppTheme.accentTeal,
                    ),
                  ],
                ),
              ),
              // Favorite Button overlay
              Positioned(
                top: 76,
                right: 16,
                child: _buildFavoriteButton(),
              ),
              Positioned(
                left: 22,
                right: 22,
                bottom: 22,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Date text
                    Text(
                      widget.dateText.toUpperCase(),
                      style: TextStyle(
                        color: AppTheme.brandPrimary.withValues(alpha: 0.9),
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: widget.height < 300 ? 24 : 30,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          size: 14,
                          color: Color(0xFFA5A5A5),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${widget.venue} · ${widget.city}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFA5A5A5),
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: PrimaryGlowButton(
                            text: widget.height < 300 ? 'Ver' : 'Ver detalle',
                            icon: Icons.arrow_outward_rounded,
                            onTap: widget.onTap,
                          ),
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

  Widget _buildPlaceholder() {
    return Container(
      color: const Color(0xFF1A1330),
      alignment: Alignment.center,
      child: const Icon(
        Icons.image_not_supported_rounded,
        color: Colors.white54,
        size: 42,
      ),
    );
  }

  Widget _buildFavoriteButton() {
    // GestureDetector + Container avoids "No Material widget found" when this
    // widget is rendered in the Hero overlay (Navigator overlay has no Material).
    return GestureDetector(
      onTap: widget.onFavoriteTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.08),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.14),
          ),
        ),
        child: Icon(
          widget.isFavorite
              ? Icons.favorite_rounded
              : Icons.favorite_border_rounded,
          color: widget.isFavorite
              ? const Color(0xFFFF78B9)
              : Colors.white,
        ),
      ),
    );
  }
}
