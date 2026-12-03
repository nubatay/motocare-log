// lib/features/dashboard/presentation/main_layout.dart
//
// The main shell of the app. Holds the bottom navigation bar and switches
// between the Dashboard, Motorcycles, History, and More tabs.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../auth/providers/auth_provider.dart';
import '../../motorcycles/data/motorcycle_repository.dart';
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

/// Widest the content may get on big screens (web, tablets).
const double _maxContentWidth = 560;

double _sidePadding(double screenWidth) =>
    math.max(AppSpacing.screen, (screenWidth - _maxContentWidth) / 2);

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  static const int _motorcyclesTab = 1;

  int _currentIndex = 0;

  // IndexedStack keeps all the screens alive in memory. When you switch
  // tabs it only changes which one is visible, so scroll positions and
  // typed text are not lost. The list is built in initState because the
  // screens need a callback that points to this State object.
  late final List<Widget> _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = [
      DashboardScreen(onOpenMotorcycles: _openMotorcyclesTab),
      const MyMotorcyclesScreen(),
      const HistoryScreen(),
      MoreScreen(onOpenMotorcycles: _openMotorcyclesTab),
    ];
  }

  void _openMotorcyclesTab() => setState(() => _currentIndex = _motorcyclesTab);

  @override
  Widget build(BuildContext context) {
    // Back button: from any other tab go to Home first. From Home, leave.
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _currentIndex = 0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _currentIndex,
          children: _tabs,
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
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
      ),
    );
  }
}

// -----------------------------------------------------------------
// MORE TAB
// -----------------------------------------------------------------

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, this.onOpenMotorcycles});

  /// Switches to the Motorcycles tab. Provided by MainLayout.
  final VoidCallback? onOpenMotorcycles;

  /// Opens a screen that needs an active motorcycle. If there is none, it
  /// shows a message with a shortcut instead of crashing.
  void _openWithActiveBike(
    BuildContext context,
    Widget Function(Motorcycle bike) builder,
  ) {
    final bike = context.read<MotorcycleProvider>().activeBike;
    if (bike == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Choose an active motorcycle first.'),
            action: onOpenMotorcycles == null
                ? null
                : SnackBarAction(
                    label: 'Choose',
                    onPressed: onOpenMotorcycles!,
                  ),
          ),
        );
      return;
    }
    _push(context, builder(bike));
  }

  void _push(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text(
          'You will need to log in again to see your motorcycles.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );

    // The dialog is async, so make sure this screen still exists.
    if (confirmed == true && context.mounted) {
      await context.read<AuthProvider>().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final side = _sidePadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            side,
            AppSpacing.md,
            side,
            AppSpacing.xl,
          ),
          children: [
            Text(
              'More',
              style: theme.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.lg),

            const _SectionLabel('Your motorcycle'),
            _Group(
              children: [
                _MoreTile(
                  icon: Icons.speed_outlined,
                  title: 'Update odometer',
                  subtitle: 'Enter a new reading',
                  onTap: () => _openWithActiveBike(
                    context,
                    (bike) => UpdateOdometerScreen(bike: bike),
                  ),
                ),
                _MoreTile(
                  icon: Icons.tune_outlined,
                  title: 'Service intervals',
                  subtitle: 'How often each service is due',
                  onTap: () => _openWithActiveBike(
                    context,
                    (bike) => ServiceIntervalsScreen(bike: bike),
                  ),
                ),
                _MoreTile(
                  icon: Icons.payments_outlined,
                  title: 'Expense summary',
                  subtitle: 'See what maintenance costs',
                  onTap: () => _push(context, const ExpenseSummaryScreen()),
                ),
                _MoreTile(
                  icon: Icons.event_repeat_outlined,
                  title: 'Renewal dates',
                  subtitle: 'Registration, insurance, and license',
                  onTap: () => _push(context, const RenewalsScreen()),
                ),
                _MoreTile(
                  icon: Icons.notifications_outlined,
                  title: 'Reminders',
                  subtitle: 'Services and renewals that need attention',
                  onTap: () => _push(context, const RemindersScreen()),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),

            const _SectionLabel('App'),
            _Group(
              children: [
                _MoreTile(
                  icon: Icons.palette_outlined,
                  title: 'Appearance',
                  subtitle: 'Light, dark, or system',
                  onTap: () => _push(context, const AppearanceScreen()),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),

            OutlinedButton.icon(
              onPressed: () => _confirmLogout(context),
              icon: const Icon(Icons.logout),
              label: const Text('Log out'),
              style: OutlinedButton.styleFrom(
                foregroundColor: scheme.error,
                side: BorderSide(color: scheme.error.withValues(alpha: 0.6)),
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.button),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// A rounded card that holds several rows with thin dividers between them.
class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 72),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ListTile(
      onTap: onTap,
      minTileHeight: 64,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 22, color: scheme.primary),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle, style: theme.textTheme.bodySmall),
      trailing: const Icon(Icons.chevron_right),
    );
  }
}