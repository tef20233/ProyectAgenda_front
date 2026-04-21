import 'dart:ui';
import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';

class TicketPurchaseDraft {
  const TicketPurchaseDraft({required this.quantity, this.promotionCode});

  final int quantity;
  final String? promotionCode;
}

Future<TicketPurchaseDraft?> showTicketPurchaseDialog(
  BuildContext context, {
  required String eventName,
  Map<String, dynamic>? capacity,
  double? unitPrice,
}) async {
  return await showModalBottomSheet<TicketPurchaseDraft>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.7),
    builder: (context) => _PremiumPurchaseSheet(
      eventName: eventName,
      capacity: capacity,
      unitPrice: unitPrice,
    ),
  );
}

class _PremiumPurchaseSheet extends StatefulWidget {
  const _PremiumPurchaseSheet({
    required this.eventName,
    this.capacity,
    this.unitPrice,
  });

  final String eventName;
  final Map<String, dynamic>? capacity;
  final double? unitPrice;

  @override
  State<_PremiumPurchaseSheet> createState() => _PremiumPurchaseSheetState();
}

class _PremiumPurchaseSheetState extends State<_PremiumPurchaseSheet> {
  int _quantity = 1;
  final _promoController = TextEditingController();
  final NumberFormat _currencyFormat = NumberFormat.currency(
    locale: 'es_CO',
    symbol: r'$',
    decimalDigits: 0,
  );

  @override
  void dispose() {
    _promoController.dispose();
    super.dispose();
  }

  void _updateQuantity(int delta) {
    HapticFeedback.selectionClick();
    setState(() {
      _quantity = (_quantity + delta).clamp(1, 20);
    });
  }

  @override
  Widget build(BuildContext context) {
    final subtotal = widget.unitPrice == null ? null : widget.unitPrice! * _quantity;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
      child: Container(
        padding: EdgeInsets.fromLTRB(28, 32, 28, 32 + bottomInset),
        decoration: BoxDecoration(
          color: AppTheme.surface.withValues(alpha: 0.85),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 30,
              offset: const Offset(0, -10),
            )
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Pull Handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.textSecondary.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Header
              Text(
                'Comprar boleta',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1,
                      color: AppTheme.textPrimary,
                    ),
              ).animate().fadeIn().slideY(begin: 0.2),
              
              const SizedBox(height: 4),
              Text(
                widget.eventName,
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ).animate().fadeIn(delay: 100.ms).slideY(begin: 0.2),

              const SizedBox(height: 28),

              // Capacity Indicators
              if (widget.capacity != null)
                _CapacityBadges(capacity: widget.capacity!)
                    .animate()
                    .fadeIn(delay: 200.ms)
                    .scale(begin: const Offset(0.95, 0.95)),

              const SizedBox(height: 28),

              // Price & Quantity Section
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: _HolographicPriceCard(
                      label: 'Total Estimado',
                      value: subtotal != null ? _currencyFormat.format(subtotal) : '--',
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 2,
                    child: _AnimatedQuantityStepper(
                      quantity: _quantity,
                      onChanged: _updateQuantity,
                    ),
                  ),
                ],
              ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.1),

              const SizedBox(height: 28),

              // Promo Code Field
              TextField(
                controller: _promoController,
                style: const TextStyle(fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  labelText: 'Código promocional (opcional)',
                  labelStyle: TextStyle(color: AppTheme.textSecondary.withValues(alpha: 0.6)),
                  prefixIcon: const Icon(Icons.confirmation_num_outlined),
                  filled: true,
                  fillColor: AppTheme.surfaceRaised.withValues(alpha: 0.5),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: const BorderSide(color: AppTheme.brandPrimary, width: 2),
                  ),
                ),
              ).animate().fadeIn(delay: 400.ms),

              const SizedBox(height: 28),

              // Footer Info
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.brandPrimary.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.brandPrimary.withValues(alpha: 0.1)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: AppTheme.brandPrimary, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Tu compra se crea en estado PENDING. Un administrador debe confirmar el pago.',
                        style: TextStyle(
                          color: AppTheme.textPrimary.withValues(alpha: 0.8),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 500.ms),

              const SizedBox(height: 32),

              // Actions
              Row(
                children: [
                  Expanded(
                    child: _PremiumButton(
                      label: 'Cancelar',
                      isOutlined: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _PremiumButton(
                      label: 'Confirmar',
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        Navigator.of(context).pop(
                          TicketPurchaseDraft(
                            quantity: _quantity,
                            promotionCode: _promoController.text.trim().isEmpty 
                                ? null 
                                : _promoController.text.trim(),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ).animate().fadeIn(delay: 600.ms).slideY(begin: 0.1),
            ],
          ),
        ),
      ),
    );
  }
}

class _HolographicPriceCard extends StatelessWidget {
  const _HolographicPriceCard({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceRaised,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
            ).copyWith(fontFeatures: [const FontFeature.tabularFigures()]),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: AppTheme.textPrimary,
                  fontWeight: FontWeight.w900,
                ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedQuantityStepper extends StatelessWidget {
  const _AnimatedQuantityStepper({required this.quantity, required this.onChanged});
  final int quantity;
  final void Function(int delta) onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72,
      decoration: BoxDecoration(
        color: AppTheme.surfaceInteractive,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _StepperButton(icon: Icons.remove, onTap: () => onChanged(-1)),
          Text(
            '$quantity',
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: AppTheme.textPrimary,
            ),
          ).animate(target: quantity.toDouble()).scale(
                duration: 200.ms,
                curve: Curves.easeOutBack,
              ),
          _StepperButton(icon: Icons.add, onTap: () => onChanged(1)),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: AppTheme.textPrimary, size: 20),
      ),
    );
  }
}

class _CapacityBadges extends StatelessWidget {
  const _CapacityBadges({required this.capacity});
  final Map<String, dynamic> capacity;

  int _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final available = _asInt(capacity['available'] ?? capacity['availableTickets'] ?? capacity['free']);
    
    return Row(
      children: [
        _Badge(
          label: 'Disponibles',
          value: '$available',
          color: AppTheme.success,
        ),
        const SizedBox(width: 8),
        _Badge(
          label: 'Máximo',
          value: '20',
          color: AppTheme.brandPrimary,
        ),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 11, fontWeight: FontWeight.bold),
          ),
          Text(
            value,
            style: TextStyle(color: AppTheme.textPrimary, fontSize: 12, fontWeight: FontWeight.w900),
          ),
        ],
      ),
    );
  }
}

class _PremiumButton extends StatelessWidget {
  const _PremiumButton({
    required this.label,
    required this.onPressed,
    this.isOutlined = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool isOutlined;

  @override
  Widget build(BuildContext context) {
    if (isOutlined) {
      return Container(
        height: 56,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.divider),
        ),
        child: TextButton(
          onPressed: onPressed,
          child: Text(
            label,
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
        ),
      );
    }

    return Container(
      height: 56,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.brandPrimary, Color(0xFF6D28D9)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppTheme.brandPrimary.withValues(alpha: 0.4),
            blurRadius: 15,
            offset: const Offset(0, 6),
          )
        ],
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
}

