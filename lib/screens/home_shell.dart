import 'package:material_ui/material_ui.dart';

import '../models/app_user.dart';
import '../theme.dart';
import 'add_driver_screen.dart';
import 'backhaul_screen.dart';
import 'map_screen.dart';
import 'profile_screen.dart';
import 'shipments_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.user,
    required this.onSignedOut,
  });

  final AppUser user;
  final Future<void> Function() onSignedOut;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  late final List<Widget> _tabs;
  late final List<String> _titles;

  @override
  void initState() {
    super.initState();
    if (widget.user.isShipper) {
      _tabs = [
        MapScreen(user: widget.user),
        ShipmentsScreen(user: widget.user),
        BackhaulScreen(user: widget.user),
        AddDriverScreen(admin: widget.user),
        ProfileScreen(user: widget.user, onSignedOut: widget.onSignedOut),
      ];
      _titles = ['Carte', 'Expéditions', 'Backhaul', 'Chauffeurs', 'Profil'];
    } else {
      _tabs = [
        MapScreen(user: widget.user),
        ShipmentsScreen(user: widget.user),
        ProfileScreen(user: widget.user, onSignedOut: widget.onSignedOut),
      ];
      _titles = ['Carte', 'Expéditions', 'Profil'];
    }
  }

  @override
  Widget build(BuildContext context) {
    final isShipper = widget.user.isShipper;
    final roleColor = isShipper ? NaviColors.navy : NaviColors.green;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipOval(
              child: Image.asset('assets/logo.png', height: 36, width: 36),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'NAVI',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 19,
                    color: NaviColors.navy,
                    letterSpacing: 0.5,
                    height: 1.1,
                  ),
                ),
                Text(
                  _titles[_index],
                  style: const TextStyle(
                    fontSize: 11,
                    color: NaviColors.textMuted,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: roleColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isShipper ? Icons.storefront : Icons.local_shipping,
                    size: 14,
                    color: roleColor,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    widget.user.role.labelFr,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: roleColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(index: _index, children: _tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Carte',
          ),
          const NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Expéditions',
          ),
          if (isShipper)
            const NavigationDestination(
              icon: Icon(Icons.handshake_outlined),
              selectedIcon: Icon(Icons.handshake),
              label: 'Backhaul',
            ),
          if (isShipper)
            const NavigationDestination(
              icon: Icon(Icons.person_add_outlined),
              selectedIcon: Icon(Icons.person_add_alt_1),
              label: 'Chauffeurs',
            ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
