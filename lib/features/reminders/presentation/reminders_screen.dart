import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../motorcycles/data/motorcycle_repository.dart';
import '../../motorcycles/providers/motorcycle_provider.dart';
import '../../odometer/presentation/update_odometer_screen.dart';
import '../../odometer/providers/odometer_provider.dart';
import '../../renewals/data/renewal_repository.dart';
import '../../renewals/presentation/renewals_screen.dart';
import '../../renewals/providers/renewal_provider.dart';
import '../../services/domain/service_calculator.dart';
import '../../services/presentation/service_screen.dart';
import '../../services/providers/service_provider.dart';

/// Widest the content may get on big screens (web, tablets).
const double _maxContentWidth = 560;

double _sidePadding(double screenWidth) =>
    math.max(AppSpacing.screen, (screenWidth - _maxContentWidth) / 2);

/// 12480 -> "12,480"
String _formatKm(int km) => km.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );

String _shortDate(DateTime d) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return '${months[d.month - 1]} ${d.day}, ${d.year}';
}

DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

int _daysLeft(DateTime due) =>
    _dayOnly(due).difference(_dayOnly(DateTime.now())).inDays;

String _relative(int days) {
  if (days < 0) {
    final n = -days;
    return 'Overdue by $n ${n == 1 ? 'day' : 'days'}';
  }
  if (days == 0) return 'Due today';
  if (days == 1) return 'Due tomorrow';
  if (days < 60) return 'Due in $days days';
  return 'Due in about ${(days / 30).round()} months';
}

String _typeLabel(String type) => switch (type) {
      'registration' => 'Registration',
      'insurance' => 'Insurance',
      'license' => "Driver's license",
      _ => type.isEmpty ? type : type[0].toUpperCase() + type.substring(1),
    };

IconData _typeIcon(String type) => switch (type) {
      'registration' => Icons.assignment_outlined,
      'insurance' => Icons.shield_outlined,
      'license' => Icons.badge_outlined,
      _ => Icons.event_repeat_outlined,
    };

/// The lines under a service title, for a due soon or overdue service.
List<String> _serviceLines(ServiceOverview o, int estimatedKm, bool overdue) {
  final lines = <String>[];
  final dueKm = o.status.dueKm;
  final dueDate = o.status.dueDate;
  if (dueKm != null) {
    final remaining = dueKm - estimatedKm;
    if (overdue) {
      lines.add('Was due at ${_formatKm(dueKm)} km');
    } else if (remaining > 0) {
      lines.add('Due in about ${_formatKm(remaining)} km');
    } else {
      lines.add('Due at ${_formatKm(dueKm)} km');
    }
  }
  if (dueDate != null) {
    lines.add(overdue
        ? 'Was due on ${_shortDate(dueDate)}'
        : 'Due on ${_shortDate(dueDate)}');
  }
  if (lines.isEmpty) lines.add(overdue ? 'Overdue' : 'Due soon');
  return lines;
}

/// One row in the list: a service or a renewal that needs attention.
class _Reminder {
  const _Reminder({
    required this.title,
    required this.lines,
    required this.icon,
    required this.onTap,
    this.note,
  });

  final String title;
  final List<String> lines;
  final String? note;
  final IconData icon;
  final VoidCallback onTap;
}

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  late final OdometerProvider _odo;
  late final ServiceProvider _services;
  late final RenewalProvider _renewals;

  @override
  void initState() {
    super.initState();
    // Grabbed once, so we never touch `context` after an await.
    _odo = context.read<OdometerProvider>();
    _services = context.read<ServiceProvider>();
    _renewals = context.read<RenewalProvider>();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _renewals.loadRenewals();

      // The Dashboard already loads the active motorcycle's services.
      // Load them here only if nothing is loaded yet, so opening this
      // screen does not flip the loading state under the Dashboard.
      final bike = context.read<MotorcycleProvider>().activeBike;
      if (bike != null && !_services.isLoading && _services.overviews.isEmpty) {
        _loadServices(bike);
      }
    });
  }

  Future<void> _loadServices(Motorcycle bike) async {
    await _odo.loadReadings(
      motorcycleId: bike.id,
      dailyDistanceKm: bike.dailyDistanceKm,
      currentOdometerFallback: bike.currentOdometer,
    );
    final estimated = _odo.estimate?.estimatedKm ?? bike.currentOdometer;
    if (mounted) {
      await _services.loadData(
        motorcycleId: bike.id,
        estimatedOdometer: estimated,
      );
    }
  }

  Future<void> _refresh() async {
    final bike = context.read<MotorcycleProvider>().activeBike;
    await Future.wait([
      _renewals.loadRenewals(),
      if (bike != null) _loadServices(bike),
    ]);
  }

  void _push(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final bikeProvider = context.watch<MotorcycleProvider>();
    final odo = context.watch<OdometerProvider>();
    final services = context.watch<ServiceProvider>();
    final renewals = context.watch<RenewalProvider>();
    final theme = Theme.of(context);
    final side = _sidePadding(MediaQuery.sizeOf(context).width);

    final bike = bikeProvider.activeBike;
    final estimatedKm =
        bike == null ? 0 : (odo.estimate?.estimatedKm ?? bike.currentOdometer);
    final bikeNames = {
      for (final b in [...bikeProvider.activeBikes, ...bikeProvider.archivedBikes])
        b.id: b.nickname,
    };

    // --- Build the two groups ---
    final overdue = <_Reminder>[];
    final dueSoon = <_Reminder>[];

    if (bike != null) {
      for (final o in services.overviews) {
        final s = o.status.status;
        if (s != ServiceStatus.overdue && s != ServiceStatus.dueSoon) continue;
        final isOverdue = s == ServiceStatus.overdue;
        (isOverdue ? overdue : dueSoon).add(_Reminder(
          title: o.type.name,
          lines: _serviceLines(o, estimatedKm, isOverdue),
          icon: Icons.build_outlined,
          onTap: () => _push(ServiceScreen(bike: bike)),
        ));
      }
    }

    final sortedRenewals = renewals.renewals.toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    for (final Renewal r in sortedRenewals) {
      final s = renewals.getStatus(r);
      if (s == RenewalStatus.ok) continue;
      final isOverdue = s == RenewalStatus.overdue;
      final bikeName = r.motorcycleId == null ? null : bikeNames[r.motorcycleId];
      (isOverdue ? overdue : dueSoon).add(_Reminder(
        title: _typeLabel(r.renewalType),
        lines: [_relative(_daysLeft(r.dueDate))],
        note: [if (bikeName != null) bikeName, _shortDate(r.dueDate)].join(' · '),
        icon: _typeIcon(r.renewalType),
        onTap: () => _push(const RenewalsScreen()),
      ));
    }

    final total = overdue.length + dueSoon.length;
    final loading = services.isLoading || renewals.isLoading;
    final summary = [
      if (overdue.isNotEmpty) '${overdue.length} overdue',
      if (dueSoon.isNotEmpty) '${dueSoon.length} due soon',
    ].join(', ');
    final isStale = bike != null && (odo.estimate?.isStale ?? false);

    return Scaffold(
      appBar: AppBar(title: const Text('Reminders')),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(side, AppSpacing.md, side, AppSpacing.xl),
            children: [
              if (bike != null) ...[
                _BikeBanner(name: bike.nickname),
                const SizedBox(height: AppSpacing.md),
              ],

              if (services.errorMessage != null) ...[
                _ErrorBanner(message: services.errorMessage!, onRetry: _refresh),
                const SizedBox(height: AppSpacing.md),
              ],
              if (renewals.errorMessage != null) ...[
                _ErrorBanner(message: renewals.errorMessage!, onRetry: _refresh),
                const SizedBox(height: AppSpacing.md),
              ],

              if (isStale) ...[
                _StaleBanner(
                  onUpdate: () => _push(UpdateOdometerScreen(bike: bike)),
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              if (bike == null) ...[
                const _NoBikeNote(),
                const SizedBox(height: AppSpacing.md),
              ],

              if (loading && total == 0)
                const Padding(
                  padding: EdgeInsets.all(48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (total == 0)
                _AllCaughtUp(hasBike: bike != null)
              else ...[
                if (summary.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 12),
                    child: Text(summary, style: theme.textTheme.bodyMedium),
                  ),
                if (overdue.isNotEmpty)
                  _Section(title: 'Overdue', isOverdue: true, items: overdue),
                if (overdue.isNotEmpty && dueSoon.isNotEmpty)
                  const SizedBox(height: AppSpacing.lg),
                if (dueSoon.isNotEmpty)
                  _Section(title: 'Due soon', isOverdue: false, items: dueSoon),
              ],

              const SizedBox(height: AppSpacing.xl),
              Text(
                'This list is your reminder on every device. Phone '
                'notifications are planned for a future version.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------
// Pieces
// -------------------------------------------------------------------

({Color bg, Color fg}) _colors(ThemeData theme, bool overdue) {
  final isDark = theme.brightness == Brightness.dark;
  return overdue
      ? (
          bg: isDark ? AppTokens.overdueBgDark : AppTokens.overdueBgLight,
          fg: isDark ? AppTokens.overdueDark : AppTokens.overdueLight,
        )
      : (
          bg: isDark ? AppTokens.dueSoonBgDark : AppTokens.dueSoonBgLight,
          fg: isDark ? AppTokens.dueSoonDark : AppTokens.dueSoonLight,
        );
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.isOverdue,
    required this.items,
  });

  final String title;
  final bool isOverdue;
  final List<_Reminder> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = _colors(theme, isOverdue);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The heading uses the normal text color. The status color is only
        // on the small icon, where contrast is not a problem.
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Row(
            children: [
              Icon(
                isOverdue ? Icons.warning_amber_rounded : Icons.schedule,
                size: 20,
                color: c.fg,
              ),
              const SizedBox(width: 8),
              Text(
                '$title (${items.length})',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        for (final item in items)
          _ReminderCard(item: item, isOverdue: isOverdue),
      ],
    );
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({required this.item, required this.isOverdue});

  final _Reminder item;
  final bool isOverdue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final c = _colors(theme, isOverdue);

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: item.onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.bg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(item.icon, size: 22, color: c.fg),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    for (final line in item.lines)
                      Text(line, style: theme.textTheme.bodyMedium),
                    if (item.note != null && item.note!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(item.note!, style: theme.textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: c.bg,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  isOverdue ? 'Overdue' : 'Due soon',
                  style: TextStyle(
                    color: c.fg,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _AllCaughtUp extends StatelessWidget {
  const _AllCaughtUp({required this.hasBike});
  final bool hasBike;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          children: [
            Icon(Icons.check_circle_outline,
                size: 32, color: theme.colorScheme.primary),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('All caught up',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    hasBike
                        ? 'No services or renewals need attention right now.'
                        : 'No renewals need attention right now.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoBikeNote extends StatelessWidget {
  const _NoBikeNote();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 20, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Service reminders need an active motorcycle. Choose one in the '
              'Motorcycles tab. Renewals are shown below.',
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _StaleBanner extends StatelessWidget {
  const _StaleBanner({required this.onUpdate});
  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) {
    final c = _colors(Theme.of(context), false);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: c.fg, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Your mileage estimate may be out of date. Update your '
              'odometer to keep these reminders accurate.',
              style: TextStyle(color: c.fg, fontSize: 14),
            ),
          ),
          TextButton(
            onPressed: onUpdate,
            child: Text(
              'Update',
              style: TextStyle(color: c.fg, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

class _BikeBanner extends StatelessWidget {
  const _BikeBanner({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.two_wheeler, size: 20, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Service reminders for $name',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: scheme.error.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: scheme.error, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(message,
                  style: TextStyle(color: scheme.onErrorContainer)),
            ),
            TextButton(
              onPressed: onRetry,
              child: Text(
                'Retry',
                style: TextStyle(
                  color: scheme.onErrorContainer,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}