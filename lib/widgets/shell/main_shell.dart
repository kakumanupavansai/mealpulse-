import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../routes/app_router.dart';

/// Main shell wrapping all tab screens with an animated Material 3 NavigationBar.
class MainShell extends StatelessWidget {
  final Widget child;
  const MainShell({super.key, required this.child});

  // Maps route path → tab index
  static const _routes = [
    AppRoutes.home,
    AppRoutes.calendar,
    AppRoutes.upload,
    AppRoutes.settings,
  ];

  static const _items = [
    _NavItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Home',
    ),
    _NavItem(
      icon: Icons.calendar_month_outlined,
      activeIcon: Icons.calendar_month_rounded,
      label: 'Calendar',
    ),
    _NavItem(
      icon: Icons.upload_file_outlined,
      activeIcon: Icons.upload_file_rounded,
      label: 'Upload',
    ),
    _NavItem(
      icon: Icons.settings_outlined,
      activeIcon: Icons.settings_rounded,
      label: 'Settings',
    ),
  ];

  int _indexFor(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    // Settings and its sub-routes (About) both highlight the Settings tab
    if (location.startsWith(AppRoutes.settings)) return 3;
    for (var i = 0; i < _routes.length; i++) {
      if (location == _routes[i]) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = _indexFor(context);

    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex,
        animationDuration: const Duration(milliseconds: 400),
        indicatorColor: AppColors.primaryContainer,
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (index) {
          if (index == currentIndex) return;
          context.go(_routes[index]);
        },
        destinations: _items
            .asMap()
            .entries
            .map(
              (e) => NavigationDestination(
                icon: Icon(e.value.icon),
                selectedIcon: Icon(
                  e.value.activeIcon,
                  color: AppColors.primary,
                ),
                label: e.value.label,
              ),
            )
            .toList(),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}
