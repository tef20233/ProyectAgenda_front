import 'package:flutter/material.dart';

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
  final formKey = GlobalKey<FormState>();
  final quantityController = TextEditingController(text: '1');
  final promotionController = TextEditingController();

  final result = await showModalBottomSheet<TicketPurchaseDraft>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          final quantity = int.tryParse(quantityController.text.trim()) ?? 1;
          final subtotal = unitPrice == null ? null : unitPrice * quantity;
          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(context).viewInsets.bottom + 16,
            ),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Comprar boleta',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      eventName,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 10),
                    if (capacity != null) _CapacityInfo(capacity: capacity),
                    if (subtotal != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Estimado: ${subtotal.toStringAsFixed(2)}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF3B82F6).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(
                            0xFF3B82F6,
                          ).withValues(alpha: 0.22),
                        ),
                      ),
                      child: Text(
                        'Tu compra se crea en estado PENDING. Un administrador debe confirmar el pago.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF1D4ED8),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: quantityController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Cantidad',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final q = int.tryParse((value ?? '').trim());
                        if (q == null || q <= 0) {
                          return 'Cantidad invalida';
                        }
                        if (q > 20) {
                          return 'Maximo 20 por compra';
                        }
                        return null;
                      },
                      onChanged: (_) => setModalState(() {}),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: promotionController,
                      decoration: const InputDecoration(
                        labelText: 'Codigo promocional (opcional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Cancelar'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () {
                              if (!formKey.currentState!.validate()) {
                                return;
                              }
                              final quantity = int.parse(
                                quantityController.text.trim(),
                              );
                              final promo = promotionController.text.trim();
                              Navigator.of(context).pop(
                                TicketPurchaseDraft(
                                  quantity: quantity,
                                  promotionCode: promo.isEmpty ? null : promo,
                                ),
                              );
                            },
                            child: const Text('Confirmar compra'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );

  return result;
}

class _CapacityInfo extends StatelessWidget {
  const _CapacityInfo({required this.capacity});

  final Map<String, dynamic> capacity;

  int _asInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value) ?? 0;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final available = _asInt(
      capacity['available'] ?? capacity['availableTickets'] ?? capacity['free'],
    );
    final sold = _asInt(capacity['sold'] ?? capacity['soldTickets']);
    final used = _asInt(capacity['used'] ?? capacity['usedTickets']);
    final reserved = _asInt(capacity['reserved'] ?? capacity['pending']);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF3FF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFDBE4FF)),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        children: [
          Text('Disponibles: $available'),
          Text('Vendidas: $sold'),
          Text('Usadas: $used'),
          Text('Reservadas: $reserved'),
        ],
      ),
    );
  }
}
