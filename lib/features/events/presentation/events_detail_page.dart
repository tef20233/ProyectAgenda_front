import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:electiva_movil/core/ui/responsive_layout.dart';
import 'package:electiva_movil/features/events/data/event_item.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class EventsDetailPage extends StatelessWidget {
  const EventsDetailPage({
    super.key,
    required this.item,
  });

  final EventItem item;

  String _statusColor(String? status) {
    final s = (status ?? '').trim().toUpperCase();
    return switch (s) {
      'ACTIVE' || 'CONFIRMED' || 'COMPLETED' => '#22C55E', // green
      'PENDING' || 'IN_PROGRESS' => '#F59E0B', // amber
      'INACTIVE' || 'CANCELLED' || 'ARCHIVED' => '#EF4444', // red
      _ => '#3B82F6', // blue
    };
  }

  String _formatDate(DateTime? value) {
    if (value == null) return 'Fecha no disponible';
    final months = [
      'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
      'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic',
    ];
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '${value.day} ${months[value.month - 1]}, $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          item.name,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: AppTheme.textPrimary),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppTheme.screenBackdropGradient,
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Hero Image
                Container(
                  height: 240,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppTheme.brandPrimary,
                        AppTheme.brandGradientEnd,
                      ],
                    ),
                  ),
                  child: const Icon(
                    Icons.event_rounded,
                    size: 80,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 20),
                // Name & Meta Chips
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        style: GoogleFonts.poppins(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    if (item.status != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Color(int.parse(_statusColor(item.status!))),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          item.status!,
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                // Date Chips
                if (item.startTime != null)
                  _DetailChip(
                    icon: Icons.schedule_rounded,
                    label: _formatDate(item.startTime),
                    color: AppTheme.accentViolet,
                  ),
                if (item.endTime != null) ...[
                  const SizedBox(height: 8),
                  _DetailChip(
                    icon: Icons.flag_rounded,
                    label: _formatDate(item.endTime),
                    color: AppTheme.warning,
                  ),
                ],
                if (item.type != null) ...[
                  const SizedBox(height: 8),
                  _DetailChip(
                    icon: Icons.category_rounded,
                    label: item.type!,
                    color: AppTheme.accentSky,
                  ),
                ],
                const SizedBox(height: 24),
                // Description
                if ((item.description ?? '').isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppTheme.divider),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Descripción',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          item.description!,
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            height: 1.6,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
                // Stub Metrics (expand later with service)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppTheme.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Detalles operativos',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _DetailRow(
                        icon: Icons.event_busy_rounded,
                        label: 'Estado',
                        value: item.status ?? 'No disponible',
                      ),
                      _DetailRow(
                        icon: Icons.numbers_rounded,
                        label: 'ID Evento',
                        value: '#${item.id}',
                      ),
                      _DetailRow(
                        icon: Icons.info_outline,
                        label: 'Capacidad/Aforo',
                        value: 'Disponible via API (pendiente)',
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

class _DetailChip extends StatelessWidget {
  const _DetailChip({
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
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
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.brandPrimary.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: AppTheme.brandPrimary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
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

