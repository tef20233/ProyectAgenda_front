import os
import re

file_path = r'c:\Users\stefh\Desktop\electiva_movil\lib\features\home\presentation\public_dashboard_page.dart'

with open(file_path, 'r', encoding='utf-8') as f:
    content = f.read()

# Pattern for the corrupted method end
# We'll match from 'Widget _buildExplorePageNew' up to '@override' to be sure
pattern = r'(Widget _buildExplorePageNew\(\) \{[\s\S]+?return ExplorePage\([\s\S]+?)(\s+\]\s+,\s+\]\s+\),\s+\);)(\s+\}\s+@override)'
# Actually let's be simpler: match the specific corrupted part
corrupt_pattern = r'(error: _error,\s+\]\s+,\s+\]\s+\),\s+\);\s+\})'

# Wait, the view tool showed:
# 3415:       error: _error,
# 3416:         ],
# 3417:       ),
# 3418:     );
# 3419:   }

corrupt_pattern = r'error: _error,\s+\]\s+\),\s+\);\s+\}'

fixed_part = """error: _error,
    );
  }

  Widget _buildTicketsTab() {
    if (!widget.isAuthenticated) return const SizedBox.shrink();
    return WalletPage(
      service: widget.modulesService,
      sessionController: widget.sessionController!,
      canCreate: _canCreateTicket,
      canRead: _canReadTickets,
      canValidate: _canValidateTicket,
      emailVerified: _isEmailVerified,
      canDelete: _canDeleteTicket,
    );
  }

  Widget _buildFavoritesTab() {
    final favorites = _events.where((e) => _isFavoriteEvent(e)).toList();
    return ExplorePage(
      events: favorites,
      sites: const [],
      isLoading: _loading,
      onRefresh: _loadDashboardData,
      isFavorite: _isFavoriteEvent,
      onToggleFavorite: _toggleFavoriteEvent,
      onBuyTicket: _buyTicket,
      onOpenWallet: () => _onDestinationSelected(_ticketsTabIndex),
      onOpenNotifications: () => _onDestinationSelected(_notificationsTabIndex),
      unreadNotificationCount: 0,
      isAuthenticated: widget.isAuthenticated,
      error: favorites.isEmpty && !_loading ? 'No tienes eventos favoritos aun.' : _error,
    );
  }

  Widget _buildNotificationsTab() {
    if (!widget.isAuthenticated) return const SizedBox.shrink();
    return NotificationsPage(
      service: widget.modulesService,
      canCreate: false,
      canRead: _canReadNotifications,
      canUpdate: _canUpdateNotifications,
    );
  }

  Widget _buildProfileTab() {
    if (!widget.isAuthenticated) return const SizedBox.shrink();
    return ProfilePage(
      sessionController: widget.sessionController!,
      onLogout: widget.onLogout ?? () async {},
    );
  }"""

new_content = re.sub(corrupt_pattern, fixed_part, content)

if new_content == content:
    print("Pattern not found with first try, trying with loose regex")
    # Try even looser if first match fails
    loose_pattern = r'error: _error,[\s\S]+?\}\s+@override'
    new_content = re.sub(loose_pattern, fixed_part + "\n\n  @override", content)

if new_content != content:
    with open(file_path, 'w', encoding='utf-8') as f:
        f.write(new_content)
    print("Successfully repaired file")
else:
    print("Failed to find pattern even with loose regex")
