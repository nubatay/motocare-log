import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../motorcycles/data/motorcycle_repository.dart';
import '../../motorcycles/providers/motorcycle_provider.dart';
import '../../odometer/providers/odometer_provider.dart';
import '../domain/service_calculator.dart';
import '../providers/service_provider.dart';
import 'log_service_screen.dart';
import 'service_history_screen.dart';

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

/// Lower number = shown first.
int _rank(ServiceStatus s) => switch (s) {
      ServiceStatus.overdue => 0,
      ServiceStatus.dueSoon => 1,
      ServiceStatus.ok => 2,
      ServiceStatus.noRecord => 3,
    };

/// Colors, label, and icon for a status. Shared by the summary and cards.
({Color bg, Color fg, String label, IconData icon}) _styleFor(
  ThemeData theme,
  ServiceStatus status,
) {
  final isDark = theme.brightness == Brightness.dark;
  switch (status) {
    case ServiceStatus.overdue:
      return (
        bg: isDark ? AppTokens.overdueBgDark : AppTokens.overdueBgLight,
        fg: isDark ? AppTokens.overdueDark : AppTokens.overdueLight,
        label: 'Overdue',
        icon: Icons.warning_amber_rounded,
      );
    case ServiceStatus.dueSoon:
      return (
        bg: isDark ? AppTokens.dueSoonBgDark : AppTokens.dueSoonBgLight,
        fg: isDark ? AppTokens.dueSoonDark : AppTokens.dueSoonLight,
        label: 'Due soon',
        icon: Icons.schedule,
      );
    case ServiceStatus.ok:
      return (
        bg: isDark ? AppTokens.okBgDark : AppTokens.okBgLight,
        fg: isDark ? AppTokens.okDark : AppTokens.okLight,
        label: 'OK',
        icon: Icons.check_circle_outline,
      );
    case ServiceStatus.noRecord:
      return (
        bg: theme.colorScheme.surfaceContainerHighest,
        fg: theme.colorScheme.onSurfaceVariant,
        label: 'No record',
        icon: Icons.help_outline,
      );
  }
}

class ServiceScreen extends StatefulWidget {
  final Motorcycle bike;
  const ServiceScreen({super.key, required this.bike});

  @override
  State<ServiceScreen> createState() => _ServiceScreenState();
}

class _ServiceScreenState extends State<ServiceScreen> {
  late final OdometerProvider _odo;
  late final ServiceProvider _services;

  bool _hasLoaded = false;
  int? _lastLoadedOdometer;

  @override
  void initState() {
    super.initState();
    // Grabbed once, so we never touch `context` after an await.
    _odo = context.read<OdometerProvider>();
    _services = context.read<ServiceProvider>();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // The shared providers hold ONE motorcycle at a time, and the Dashboard
    // keeps them in sync with the ACTIVE one. So we only load for the
    // active motorcycle. Otherwise the two screens would overwrite each
    // other's data.
    final active = context.watch<MotorcycleProvider>().activeBike;
    final estimate = context.watch<OdometerProvider>().estimate?.estimatedKm;
    if (active?.id != widget.bike.id) return;

    // `_hasLoaded` also covers the first build, when the estimate may still
    // be null and would otherwise look "unchanged".
    if (!_hasLoaded || estimate != _lastLoadedOdometer) {
      _hasLoaded = true;
      _lastLoadedOdometer = estimate;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshData();
      });
    }
  }

  Future<void> _refreshData() async {
    final bike = widget.bike;

    await _odo.loadReadings(
      motorcycleId: bike.id,
      dailyDistanceKm: bike.dailyDistanceKm,
      currentOdometerFallback: bike.currentOdometer,
    );

    // Remember what we just loaded, so it is not seen as a "change"
    // that starts a second load.
    _lastLoadedOdometer = _odo.estimate?.estimatedKm;
    final estimatedOdo = _odo.estimate?.estimatedKm ?? bike.currentOdometer;

    if (mounted) {
      await _services.loadData(
        motorcycleId: bike.id,
        estimatedOdometer: estimatedOdo,
      );
    }
  }

  Future<void> _openLogService() async {
    // Wait for the log screen to close, then refresh.
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => LogServiceScreen(bike: widget.bike)),
    );
    if (mounted) _refreshData();
  }

  @override
  Widget build(BuildContext context) {
    final active = context.watch<MotorcycleProvider>().activeBike;
    final isActive = active?.id == widget.bike.id;
    final side = _sidePadding(MediaQuery.sizeOf(context).width);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Services'),
        actions: [
          if (isActive)
            IconButton(
              icon: const Icon(Icons.history),
              tooltip: 'Service history',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ServiceHistoryScreen(bike: widget.bike),
                ),
              ),
            ),
        ],
      ),
      body: isActive
          ? _buildActive(context, side)
          : _NotActiveState(bike: widget.bike, side: side),
      floatingActionButton: isActive
          ? FloatingActionButton.extended(
              onPressed: _openLogService,
              icon: const Icon(Icons.build_outlined),
              label: const Text('Log service'),
            )
          : null,
    );
  }

  Widget _buildActive(BuildContext context, double side) {
    final provider = context.watch<ServiceProvider>();
    final odo = context.watch<OdometerProvider>();
    final theme = Theme.of(context);
    final estimated = odo.estimate?.estimatedKm ?? widget.bike.currentOdometer;

    final overviews = provider.overviews.toList()
      ..sort((a, b) => _rank(a.status.status).compareTo(_rank(b.status.status)));

    // Count per status for the summary chips.
    final counts = <ServiceStatus, int>{};
    for (final o in overviews) {
      counts[o.status.status] = (counts[o.status.status] ?? 0) + 1;
    }

    final showSpinner = provider.isLoading && overviews.isEmpty;

    return RefreshIndicator(
      onRefresh: _refreshData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(side, AppSpacing.md, side, 96),
        children: [
          _BikeBanner(name: widget.bike.nickname),
          const SizedBox(height: AppSpacing.md),

          if (provider.errorMessage != null) ...[
            _ErrorBanner(
              message: provider.errorMessage!,
              onRetry: _refreshData,
            ),
            const SizedBox(height: AppSpacing.md),
          ],

          if (showSpinner)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (overviews.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Column(
                children: [
                  Icon(Icons.build_outlined,
                      size: 56, color: theme.colorScheme.outline),
                  const SizedBox(height: AppSpacing.md),
                  Text('No services to show',
                      style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Pull down to try again.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
            )
          else ...[
            // --- Summary chips ---
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in ServiceStatus.values)
                  if ((counts[s] ?? 0) > 0)
                    _SummaryChip(status: s, count: counts[s]!),
              ],
            ),
            const SizedBox(height: AppSpacing.md),

            // --- Cards ---
            for (final o in overviews)
              _ServiceCard(overview: o, estimatedKm: estimated),
          ],
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------
// Pieces
// -------------------------------------------------------------------

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({required this.status, required this.count});

  final ServiceStatus status;
  final int count;

  @override
  Widget build(BuildContext context) {
    final s = _styleFor(Theme.of(context), status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: s.bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        '$count ${s.label.toLowerCase()}',
        style: TextStyle(
          color: s.fg,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.overview, required this.estimatedKm});

  final ServiceOverview overview;
  final int estimatedKm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = overview.status.status;
    final style = _styleFor(theme, status);
    final isOverdue = status == ServiceStatus.overdue;

    // --- Main lines: where this service is due ---
    final dueLines = <String>[];
    final dueKm = overview.status.dueKm;
    final dueDate = overview.status.dueDate;
    if (status == ServiceStatus.noRecord) {
      dueLines.add('Log your first service to start tracking.');
    } else {
      if (dueKm != null) {
        final remaining = dueKm - estimatedKm;
        if (isOverdue) {
          dueLines.add('Was due at ${_formatKm(dueKm)} km');
        } else if (remaining > 0) {
          dueLines.add('Due in about ${_formatKm(remaining)} km');
        } else {
          dueLines.add('Due at ${_formatKm(dueKm)} km');
        }
      }
      if (dueDate != null) {
        dueLines.add(isOverdue
            ? 'Was due on ${_shortDate(dueDate)}'
            : 'Due on ${_shortDate(dueDate)}');
      }
    }

    // --- Small lines: last service and interval ---
    final last = overview.latestRecord;
    final lastLine = last == null
        ? null
        : 'Last done ${_shortDate(last.serviceDate)} at '
            '${_formatKm(last.odometerValue.toInt())} km';

    final intervalParts = [
      if (overview.intervalKm != null) '${_formatKm(overview.intervalKm!)} km',
      if (overview.intervalMonths != null) '${overview.intervalMonths} months',
    ];
    final intervalLine = intervalParts.isEmpty
        ? 'No interval set'
        : 'Every ${intervalParts.join(' or ')}';

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: style.bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(style.icon, color: style.fg, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    overview.type.name,
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  for (final line in dueLines)
                    Text(
                      line,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontStyle: status == ServiceStatus.noRecord
                            ? FontStyle.italic
                            : null,
                      ),
                    ),
                  const SizedBox(height: 6),
                  if (lastLine != null)
                    Text(lastLine, style: theme.textTheme.bodySmall),
                  Text(intervalLine, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: style.bg,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                style.label,
                style: TextStyle(
                  color: style.fg,
                  fontSize: 12,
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

/// Shown for a motorcycle that is not the active one.
class _NotActiveState extends StatelessWidget {
  const _NotActiveState({required this.bike, required this.side});

  final Motorcycle bike;
  final double side;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<MotorcycleProvider>();
    final busy = provider.isLoading;

    return ListView(
      padding: EdgeInsets.symmetric(horizontal: side),
      children: [
        const SizedBox(height: 72),
        Icon(Icons.two_wheeler, size: 64, color: theme.colorScheme.outline),
        const SizedBox(height: AppSpacing.md),
        Text(
          bike.isArchived
              ? '${bike.nickname} is archived'
              : '${bike.nickname} is not your active motorcycle',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          bike.isArchived
              ? 'Its history is kept, but services are only shown for your active motorcycle.'
              : 'Services and reminders are shown for your active motorcycle. Make this one active to see its services.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        if (provider.errorMessage != null) ...[
          const SizedBox(height: AppSpacing.md),
          _ErrorBanner(
            message: provider.errorMessage!,
            onRetry: () async {
              await context
                  .read<MotorcycleProvider>()
                  .switchActiveMotorcycle(bike.id);
            },
          ),
        ],
        if (!bike.isArchived) ...[
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: busy
                ? null
                : () async {
                    await context
                        .read<MotorcycleProvider>()
                        .switchActiveMotorcycle(bike.id);
                  },
            child: Text('Make ${bike.nickname} active'),
          ),
        ],
      ],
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
              name,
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