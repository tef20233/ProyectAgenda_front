import 'package:electiva_movil/features/events/data/event_item.dart';
import 'package:electiva_movil/features/events/pages/event_detail_page.dart';
import 'package:flutter/material.dart';

class EventsDetailPage extends StatelessWidget {
  const EventsDetailPage({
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
  Widget build(BuildContext context) {
    return EventDetailPage(
      item: item,
      heroTag: heroTag,
      initiallyFavorite: initiallyFavorite,
      onToggleFavorite: onToggleFavorite,
      primaryActionLabel: primaryActionLabel,
      onPrimaryAction: onPrimaryAction,
      showPurchaseSuccessFlow: showPurchaseSuccessFlow,
      onOpenWallet: onOpenWallet,
    );
  }
}
