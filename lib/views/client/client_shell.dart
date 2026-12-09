import 'package:flutter/material.dart';

import '../../core/config/country_config.dart';
import '../../models/profile.dart';
import '../../services/supabase_service.dart';
import '../widgets/demo_badge.dart';
import 'bookings_screen.dart';
import 'home_screen.dart';
import 'messages_screen.dart';
import 'profile_screen.dart';
import 'showcase_feed_screen.dart';

/// Logged-in client shell: four booking-focused tabs.
class ClientShell extends StatefulWidget {
  const ClientShell({
    super.key,
    this.onSwitchToProvider,
    this.onRoleChanged,
  });

  final VoidCallback? onSwitchToProvider;
  final VoidCallback? onRoleChanged;

  @override
  State<ClientShell> createState() => _ClientShellState();
}

class _ClientShellState extends State<ClientShell> {
  int _index = 0;
  bool _isProvider = false;
  int _unreadCount = 0;

  void _openBookingsTab() => setState(() => _index = 3);

  @override
  void initState() {
    super.initState();
    _checkProviderRole();
    _loadUnreadCount();
    _loadCountry();
  }

  Future<void> _loadCountry() async {
    final profile = await SupabaseService.instance.fetchCurrentProfile();
    if (!mounted || profile == null) return;
    CountryConfig.use(profile.countryCode);
    setState(() {});
  }

  Future<void> _loadUnreadCount() async {
    final count = await SupabaseService.instance.getUnreadMessageCount();
    if (mounted) setState(() => _unreadCount = count);
  }

  Future<void> _checkProviderRole() async {
    final role = await SupabaseService.instance.currentRole();
    if (mounted) setState(() => _isProvider = role == UserRole.provider);
  }

  void _onProviderUpgraded() {
    _checkProviderRole();
    widget.onRoleChanged?.call();
  }

  Future<void> _openMessages() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const MessagesScreen()),
    );
    SupabaseService.instance.markMessagesAsRead();
    if (mounted) setState(() => _unreadCount = 0);
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfileScreen(onProviderUpgraded: _onProviderUpgraded),
      ),
    );
    _onProviderUpgraded();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = Theme.of(context).colorScheme.surface;

    final pages = <Widget>[
      ShowcaseFeedScreen(onBookingCreated: _openBookingsTab),
      HomeScreen(onBookingCreated: _openBookingsTab),
      const ShowcaseFeedScreen(savedOnly: true),
      const BookingsScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text.rich(
          TextSpan(
            text: 'Style',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 20,
              letterSpacing: -0.5,
              color: isDark ? Colors.white : const Color(0xFF2A2730),
            ),
            children: const [
              TextSpan(
                text: 'Link',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                  letterSpacing: -0.5,
                  color: Color(0xFFFA5252),
                ),
              ),
            ],
          ),
        ),
        centerTitle: false,
        backgroundColor: surface,
        elevation: 0,
        actions: [
          const DemoBadge(),
          if (_isProvider)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: FilledButton.icon(
                onPressed: widget.onSwitchToProvider,
                icon: const Icon(Icons.storefront_rounded, size: 16),
                label: const Text('Shop'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFF4665C),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          IconButton(
            tooltip: 'Messages',
            onPressed: _openMessages,
            icon: _unreadCount > 0
                ? Badge(
                    label: Text(
                      _unreadCount > 99 ? '99+' : '$_unreadCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    backgroundColor: const Color(0xFFF4665C),
                    child: const Icon(Icons.chat_bubble_outline),
                  )
                : const Icon(Icons.chat_bubble_outline),
          ),
          IconButton(
            tooltip: 'Profile',
            onPressed: _openProfile,
            icon: const Icon(Icons.person_outline_rounded),
          ),
        ],
      ),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        backgroundColor: surface,
        indicatorColor: const Color(0x22F4665C),
        height: 68,
        labelTextStyle: const WidgetStatePropertyAll(TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        )),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_mosaic_outlined),
            selectedIcon:
                Icon(Icons.auto_awesome_mosaic, color: Color(0xFFF4665C)),
            label: 'Styles',
          ),
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront, color: Color(0xFFF4665C)),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_border_rounded),
            selectedIcon:
                Icon(Icons.bookmark_rounded, color: Color(0xFFF4665C)),
            label: 'Saved',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            selectedIcon: Icon(Icons.event_note, color: Color(0xFFF4665C)),
            label: 'Orders',
          ),
        ],
      ),
    );
  }
}
