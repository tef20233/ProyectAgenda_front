import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';
import 'package:electiva_movil/core/theme/app_theme.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';
import 'package:electiva_movil/core/session/session_controller.dart';
import 'package:electiva_movil/features/tickets/widgets/concert_ticket_card.dart';

// Modelo interno para datos seguros
class SafeTicket {
  final String id;
  final String eventName;
  final String venue;
  final DateTime date;
  final String qrData;
  final String status;
  final String seat;
  final String row;
  final String gate;

  SafeTicket({
    required this.id,
    required this.eventName,
    required this.venue,
    required this.date,
    required this.qrData,
    required this.status,
    required this.seat,
    required this.row,
    required this.gate,
  });
}

class WalletPage extends StatefulWidget {
  const WalletPage({
    super.key,
    required this.service,
    required this.sessionController,
    this.celebrateNewTicket,
    required this.canCreate,
    required this.canRead,
    required this.canValidate,
    required this.emailVerified,
    required this.canDelete,
  });

  final ModulesService service;
  final SessionController sessionController;
  final int? celebrateNewTicket;
  final bool canCreate;
  final bool canRead;
  final bool canValidate;
  final bool emailVerified;
  final bool canDelete;

  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> with TickerProviderStateMixin {
  List<SafeTicket> _safeTickets = [];
  bool _isLoading = true;
  String? _errorMessage;
  late AnimationController _confettiController;

  @override
  void initState() {
    super.initState();
    _confettiController = AnimationController(
      duration: const Duration(seconds: 4),
      vsync: this,
    );
    debugPrint('🟣 [WALLET] initState ejecutándose...');
    debugPrint('🟣 [WALLET] canRead: ${widget.canRead}');
    
    _fetchTickets();
    
    if (widget.celebrateNewTicket != null) {
      _confettiController.forward().then((_) => _confettiController.reset());
    }
  }

  @override
  void dispose() {
    _confettiController.dispose();
    super.dispose();
  }

  // ==========================================
  // LÓGICA DE DATOS CON LOGS DE DEPURACIÓN
  // ==========================================

  Future<void> _fetchTickets() async {
    debugPrint('🟣 [WALLET] Iniciando _fetchTickets...');
    
    if (!widget.canRead) {
      debugPrint('🟣 [WALLET] ERROR: canRead es FALSO. No se mostrará nada.');
      setState(() {
        _isLoading = false;
        _safeTickets = [];
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      debugPrint('🟣 [WALLET] Llamando a widget.service.getTickets...');
      final result = await widget.service.getTickets(
        page: 1,
        limit: 20,
        all: true,
      );

      debugPrint('🟣 [WALLET] Resultado recibido: $result');
      debugPrint('🟣 [WALLET] Tipo de result: ${result.runtimeType}');

      if (!mounted) {
        debugPrint('🟣 [WALLET] Widget no montado, cancelando.');
        return;
      }

      // Intentamos acceder a 'items' de forma segura
      final dynamic itemsRaw = result.items;
      debugPrint('🟣 [WALLET] itemsRaw: $itemsRaw');
      
      final List<dynamic> rawItems = itemsRaw is List ? itemsRaw : [];
      debugPrint('🟣 [WALLET] Cantidad de items crudos: ${rawItems.length}');

      // Mapeo seguro
      _safeTickets = rawItems.map((item) => _parseTicketSafely(item)).toList();
      debugPrint('🟣 [WALLET] Tickets procesados con éxito: ${_safeTickets.length}');

      setState(() {
        _isLoading = false;
      });
    } catch (e, stackTrace) {
      debugPrint('🔴 [WALLET] ERROR CRÍTICO: $e');
      debugPrint('🔴 [WALLET] StackTrace: $stackTrace');
      if (!mounted) return;
      setState(() {
        _errorMessage = "Error: ${e.toString()}";
        _isLoading = false;
      });
    }
  }

  SafeTicket _parseTicketSafely(dynamic json) {
    try {
      final map = json as Map<String, dynamic>? ?? {};

      String name = 'Evento Carivent';
      if (map['eventName'] != null) name = map['eventName'].toString();
      else if (map['event'] is Map) {
        name = (map['event']['name'] ?? 'Evento sin nombre').toString();
      }

      String venue = 'Sede no definida';
      if (map['venue'] != null) venue = map['venue'].toString();
      else if (map['event'] is Map && map['event']['site'] is Map) {
        venue = (map['event']['site']['name'] ?? 'Arena').toString();
      }

      DateTime date = DateTime.now();
      if (map['createdAt'] != null) date = DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now();

      String qr = map['id']?.toString() ?? 'NO_QR';
      if (map['codeQr'] != null) qr = map['codeQr'].toString();
      else if (map['qrCode'] != null) qr = map['qrCode'].toString();

      String rawStatus = (map['status'] ?? 'VALID').toString().toUpperCase();
      String status = ['USED', 'CANCELLED', 'INVALID'].contains(rawStatus) ? rawStatus : 'VALID';

      String idStr = map['id']?.toString() ?? '0';
      int idNum = int.tryParse(idStr) ?? 0;
      String seat = 'A${(idNum % 100 + 1).toString().padLeft(2, '0')}';

      return SafeTicket(
        id: idStr,
        eventName: name,
        venue: venue,
        date: date,
        qrData: qr,
        status: status,
        seat: seat,
        row: 'A',
        gate: '1',
      );
    } catch (e) {
      debugPrint(' [WALLET] Error parseando un ticket: $e');
      return SafeTicket(
        id: 'ERROR',
        eventName: 'Error al cargar',
        venue: '',
        date: DateTime.now(),
        qrData: 'ERROR',
        status: 'ERROR',
        seat: '-',
        row: '-',
        gate: '-',
      );
    }
  }

  // ==========================================
  // UI BLINDADA
  // ==========================================

  @override
  Widget build(BuildContext context) {
    // Fallback visual si algo va muy mal
    if (_isLoading) {
      return Scaffold(
        backgroundColor: AppTheme.background,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppTheme.brandPrimary),
              SizedBox(height: 16),
              Text('Cargando tus boletas...', style: TextStyle(color: Colors.white70)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea( // SafeArea evita que quede debajo de la barra de estado
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Glow de fondo
            Positioned(
              top: -100,
              right: -50,
              child: Container(
                width: 300,
                height: 300,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.brandPrimary.withValues(alpha: 0.15),
                ),
              ).animate(onPlay: (c) => c.repeat(reverse: true))
               .scale(duration: 3.seconds, curve: Curves.easeInOut)
               .blur(begin: const Offset(60, 60), end: const Offset(100, 100)),
            ),

            RefreshIndicator(
              onRefresh: _fetchTickets,
              backgroundColor: AppTheme.surface,
              color: AppTheme.brandPrimary,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // Header
                  SliverAppBar(
                    expandedHeight: 140,
                    floating: true, // Cambiado a floating para mejor UX
                    backgroundColor: AppTheme.background,
                    elevation: 0,
                    surfaceTintColor: Colors.transparent,
                    flexibleSpace: FlexibleSpaceBar(
                      background: Container(
                        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            ShaderMask(
                              shaderCallback: (bounds) => LinearGradient(
                                colors: [Colors.white, Colors.white.withValues(alpha: 0.7), AppTheme.accentSky],
                              ).createShader(bounds),
                              child: Text(
                                'Mi Wallet',
                                style: GoogleFonts.poppins(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${_safeTickets.length} boleta${_safeTickets.length != 1 ? 's' : ''}',
                              style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Contenido Principal
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 100),
                      child: _buildContent(),
                    ),
                  ),
                ],
              ),
            ),

            // Confetti
            if (widget.celebrateNewTicket != null)
              IgnorePointer(
                child: Lottie.asset(
                  'assets/lottie/confetti.json',
                  controller: _confettiController,
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    // 1. ERROR
    if (_errorMessage != null) {
      debugPrint('🟡 [UI] Mostrando estado de Error: $_errorMessage');
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: Colors.redAccent, size: 56),
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.white70, fontSize: 16),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _fetchTickets,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.brandPrimary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
              // Botón de debug para ver datos crudos
              TextButton(
                onPressed: () {
                  debugPrint('🔍 [DEBUG] Datos crudos: ${_safeTickets.map((e) => e.toString()).toList()}');
                },
                child: Text('Ver datos en consola', style: TextStyle(color: Colors.white54, fontSize: 12)),
              ),
            ],
          ),
        ),
      );
    }

    // 2. VACÍO
    if (_safeTickets.isEmpty) {
      debugPrint('🟡 [UI] Mostrando estado Vacío');
      return _EmptyWalletState(onExplore: () {});
    }

    // 3. LISTA
    debugPrint('🟢 [UI] Renderizando lista de ${_safeTickets.length} tickets');
    return Column(
      children: List.generate(
        _safeTickets.length,
        (index) {
          final ticket = _safeTickets[index];
          return GestureDetector(
            onLongPress: widget.canDelete ? () => _cancelTicket(ticket) : null,
            child: ConcertTicketCard(
              eventName: ticket.eventName,
              venue: ticket.venue,
              date: ticket.date,
              price: r'$15.00',
              row: ticket.row,
              seat: ticket.seat,
              gate: ticket.gate,
              qrData: ticket.qrData,
              status: ticket.status,
            ).animate()
              .fadeIn(duration: 400.ms, delay: (index * 80).ms)
              .slideY(begin: 0.06, curve: Curves.easeOutCubic),
          );
        },
      ),
    );
  }

  Future<void> _cancelTicket(SafeTicket ticket) async {
    final id = int.tryParse(ticket.id);
    if (id == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Cancelar Boleta?', style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
        content: const Text('Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('NO')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('SÍ, CANCELAR'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await widget.service.cancelTicket(id);
      if (!mounted) return;
      HapticFeedback.lightImpact();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Boleta #$id cancelada.'),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ));
      _fetchTickets();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(e.toString()),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }
}

class _EmptyWalletState extends StatelessWidget {
  final VoidCallback onExplore;
  const _EmptyWalletState({required this.onExplore});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Lottie.asset('assets/lottie/empty_ticket.json', width: 220, height: 220, repeat: true),
          const SizedBox(height: 24),
          Text(
            'Aún no tienes tickets',
            style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 48),
            child: Text(
              'Explora los mejores eventos de Carivent y compra tu primera boleta.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: AppTheme.textSecondary, height: 1.5),
            ),
          ),
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: onExplore,
            icon: const Icon(Icons.explore_rounded),
            label: Text('Explorar eventos', style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.brandPrimary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              elevation: 8,
              shadowColor: AppTheme.brandPrimary.withValues(alpha: 0.4),
            ),
          ).animate(onPlay: (c) => c.repeat(reverse: true))
           .shimmer(duration: 2.seconds, color: Colors.white24),
        ],
      ),
    ).animate().fadeIn(duration: 600.ms).slideY(begin: 0.08);
  }
}