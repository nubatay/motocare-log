// lib/features/dashboard/presentation/main_layout.dart
//
// The main shell of the app. Holds the Bottom Navigation Bar and switches
// between the Dashboard, Motorcycles, History, and More tabs.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/providers/auth_provider.dart';
import '../../motorcycles/providers/motorcycle_provider.dart';
import '../../motorcycles/presentation/my_motorcycles_screen.dart';
import '../../odometer/presentation/update_odometer_screen.dart';
import '../../renewals/presentation/renewals_screen.dart';
import '../../expenses/presentation/expense_summary_screen.dart';
import '../../reminders/presentation/reminders_screen.dart';
import '../../services/presentation/history_screen.dart';
import '../../services/presentation/service_intervals_screen.dart';
import '../../settings/presentation/appearance_screen.dart';
import 'dashboard_screen.dart';

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _currentIndex = 0;

  // IndexedStack keeps all the screens alive in memory.
  // When you switch tabs, it just changes which one is visible.
  // This is why your scroll position and typed text aren't lost.
  final List<Widget> _tabs = [
    const DashboardScreen(),
    const MyMotorcyclesScreen(),
    const HistoryScreen(),
    const MorePlaceholder(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack is the standard way to handle tabs in Flutter.
      body: IndexedStack(
        index: _currentIndex,
        children: _tabs,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.two_wheeler_outlined),
            selectedIcon: Icon(Icons.two_wheeler),
            label: 'Motorcycles',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.more_horiz_outlined),
            selectedIcon: Icon(Icons.more_horiz),
            label: 'More',
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------
// TEMPORARY PLACEHOLDERS
// We will replace these with real screens in the next few steps.
// -----------------------------------------------------------------

class DashboardPlaceholder extends StatelessWidget {
  const DashboardPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard')),
      body: const Center(child: Text('Dashboard coming next!')),
    );
  }
}

class HistoryPlaceholder extends StatelessWidget {
  const HistoryPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Service History')),
      body: const Center(child: Text('Global History coming soon!')),
    );
  }
}

class MorePlaceholder extends StatelessWidget {
  const MorePlaceholder({super.key});

  // A small helper so every "needs an active bike" tile fails gracefully
  // instead of crashing when there's no active motorcycle.
  void _openWithActiveBike(
    BuildContext context,
    Widget Function(BuildContext, dynamic bike) builder,
  ) {
    final bike = context.read<MotorcycleProvider>().activeBike;
    if (bike == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No active motorcycle.')),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (ctx) => builder(ctx, bike)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.speed_outlined),
            title: const Text('Update odometer'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openWithActiveBike(
              context,
              (_, bike) => UpdateOdometerScreen(bike: bike),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.tune_outlined),
            title: const Text('Service intervals'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openWithActiveBike(
              context,
              (_, bike) => ServiceIntervalsScreen(bike: bike),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.payments_outlined),
            title: const Text('Expense summary'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ExpenseSummaryScreen()),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.event_repeat_outlined),
            title: const Text('Renewal dates'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RenewalsScreen()),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('Reminders'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RemindersScreen()),
            ),
          ),

          const Divider(),

          // Appearance now opens the dedicated screen from the design spec.
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('Appearance'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AppearanceScreen()),
            ),
          ),

          const Divider(),

          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Log out'),
            onTap: () => context.read<AuthProvider>().logout(),
          ),
        ],
      ),
    );
  }
}