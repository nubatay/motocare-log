import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../motorcycles/data/motorcycle_repository.dart';
import '../../motorcycles/providers/motorcycle_provider.dart';
import '../../odometer/providers/odometer_provider.dart';
import '../../odometer/presentation/update_odometer_screen.dart';
import '../../services/domain/service_calculator.dart';
import '../../services/presentation/log_service_screen.dart';
import '../../services/presentation/service_screen.dart';
import '../../services/providers/service_provider.dart';
import '../../suggestions/presentation/suggestions_card.dart';
import '../../suggestions/providers/alerts_provider.dart';

/// Widest the content may get on big screens (web, tablets).
const double _maxContentWidth = 560;

/// A real reading older than this many days triggers the "update" banner.
const int _staleReadingDays = 90;

double _sidePadding(double screenWidth) =>
    math.max(AppSpacing.screen, (screenWidth - _maxContentWidth) / 2);

/// 12480 -> "12,480"
String _formatKm(int km) => km.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, this.onOpenMotorcycles});

  /// Switches to the Motorcycles tab. Provided by MainLayout.
  final VoidCallback? onOpenMotorcycles;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String? _lastLoadedBikeId;
  int? _lastLoadedOdometer;

  /// The motorcycle whose data is fully loaded. Alerts are only planned
  /// when this matches the active motorcycle, so a half-switched screen
  /// never schedules alerts for the wrong bike.
  String? _dataBikeId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final activeBike = context.watch<MotorcycleProvider>().activeBike;
    final currentEstimate =
        context.watch<OdometerProvider>().estimate?.estimatedKm;

    if (activeBike != null &&
        (activeBike.id != _lastLoadedBikeId ||
            currentEstimate != _lastLoadedOdometer)) {
      _lastLoadedBikeId = activeBike.id;
      _lastLoadedOdometer = currentEstimate;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadData(activeBike);
      });
    }
  }

  Future<void> _loadData(Motorcycle bike) async {
    final odoProvider = context.read<OdometerProvider>();
    final serviceProvider = context.read<ServiceProvider>();

    await odoProvider.loadReadings(
      motorcycleId: bike.id,
      dailyDistanceKm: bike.dailyDistanceKm,
      currentOdometerFallback: bike.currentOdometer,
    );

    // Remember the estimate we just loaded, so this screen does not see it
    // as a "change" and load everything a second time.
    _lastLoadedOdometer = odoProvider.estimate?.estimatedKm;

    final estimatedOdo =
        odoProvider.estimate?.estimatedKm ?? bike.currentOdometer;

    if (mounted) {
      await serviceProvider.loadData(
        motorcycleId: bike.id,
        estimatedOdometer: estimatedOdo,
      );
      if (mounted && serviceProvider.errorMessage == null) {
        _dataBikeId = bike.id;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bikeProvider = context.watch<MotorcycleProvider>();
    final activeBike = bikeProvider.activeBike;
    final odoProvider = context.watch<OdometerProvider>();
    final serviceProvider = context.watch<ServiceProvider>();

    if (activeBike == null) {
      final alerts = context.read<AlertsProvider>();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) alerts.clear();
      });
      return _NoBikeState(onOpenMotorcycles: widget.onOpenMotorcycles);
    }

    if (odoProvider.isLoading || serviceProvider.isLoading) {
      return const _DashboardSkeleton();
    }

    return _buildLoaded(context, activeBike, odoProvider, serviceProvider);
  }

  Widget _buildLoaded(
    BuildContext context,
    Motorcycle bike,
    OdometerProvider odo,
    ServiceProvider services,
  ) {
    final theme = Theme.of(context);
    final side = _sidePadding(MediaQuery.sizeOf(context).width);

    // Overdue first, then due soon.
    int rank(ServiceOverview o) =>
        o.status.status == ServiceStatus.overdue ? 0 : 1;
    final attention = services.overviews
        .where((o) =>
            o.status.status == ServiceStatus.overdue ||
            o.status.status == ServiceStatus.dueSoon)
        .toList()
      ..sort((a, b) => rank(a).compareTo(rank(b)));

    final overdueCount =
        attention.where((o) => rank(o) == 0).length;
    final dueSoonCount = attention.length - overdueCount;
    final summary = [
      if (overdueCount > 0) '$overdueCount overdue',
      if (dueSoonCount > 0) '$dueSoonCount due soon',
    ].join(', ');

    final estimatedKm = odo.estimate?.estimatedKm ?? bike.currentOdometer;
    if (_dataBikeId == bike.id) {
      final alerts = context.read<AlertsProvider>();
      final overviews = services.overviews;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          alerts.sync(
            bike: bike,
            estimatedKm: estimatedKm,
            overviews: overviews,
          );
        }
      });
    }

    final lastDate = odo.latestReading?.readingDate;
    final daysSince =
        lastDate == null ? null : DateTime.now().difference(lastDate).inDays;
    final isStale = daysSince != null && daysSince >= _staleReadingDays;

    void openUpdateOdometer() => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => UpdateOdometerScreen(bike: bike)),
        );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _loadData(bike),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                      side, AppSpacing.md, side, AppSpacing.lg),
                  children: [
                    _Header(
                      bikeName: bike.nickname,
                      onTap: widget.onOpenMotorcycles,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _MileageCard(
                      estimatedKm: estimatedKm,
                      lastReadingKm: odo.latestReading?.valueKm,
                      lastReadingDate: lastDate,
                      onUpdateOdometer: openUpdateOdometer,
                    ),
                    if (isStale) ...[
                      const SizedBox(height: AppSpacing.md),
                      _StaleBanner(
                        days: daysSince,
                        onUpdate: openUpdateOdometer,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    Text('Needs attention', style: theme.textTheme.titleLarge),
                    if (summary.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(summary, style: theme.textTheme.bodySmall),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    if (attention.isEmpty)
                      const _AllCaughtUp()
                    else
                      ...attention.map(
                        (o) => _AttentionTile(
                          overview: o,
                          estimatedKm: estimatedKm,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ServiceScreen(bike: bike),
                            ),
                          ),
                        ),
                      ),
                    SuggestionsCard(
                      bike: bike,
                      estimatedKm: estimatedKm,
                      overviews: services.overviews,
                      onSetDailyDistance: openUpdateOdometer,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(side, 0, side, AppSpacing.md),
              child: FilledButton(
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => LogServiceScreen(bike: bike),
                    ),
                  );
                  if (mounted) _loadData(bike);
                },
                child: const Text('Log service'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Title row: "Dashboard" and the active motorcycle chip.
class _Header extends StatelessWidget {
  const _Header({required this.bikeName, required this.onTap});

  final String bikeName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      children: [
        Expanded(
          child: Text(
            'Dashboard',
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        Semantics(
          button: onTap != null,
          label: onTap != null
              ? 'Active motorcycle $bikeName. Tap to switch.'
              : 'Active motorcycle $bikeName.',
          child: Material(
            color: scheme.surface,
            shape: StadiumBorder(
              side: BorderSide(color: scheme.outline.withValues(alpha: 0.4)),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.two_wheeler, size: 18, color: scheme.primary),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 140),
                        child: Text(
                          bikeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      if (onTap != null) ...[
                        const SizedBox(width: 4),
                        const Icon(Icons.expand_more, size: 18),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MileageCard extends StatelessWidget {
  const _MileageCard({
    required this.estimatedKm,
    required this.lastReadingKm,
    required this.lastReadingDate,
    required this.onUpdateOdometer,
  });

  final int estimatedKm;
  final int? lastReadingKm;
  final DateTime? lastReadingDate;
  final VoidCallback onUpdateOdometer;

  @override
  Widget build(BuildContext context) {
    final readingLine = lastReadingKm == null || lastReadingDate == null
        ? 'No real reading yet.'
        : 'Estimated. Last real reading: ${_formatKm(lastReadingKm!)} km on '
            '${_shortDate(lastReadingDate!)}.';

    return Semantics(
      container: true,
      label: 'Estimated mileage ${_formatKm(estimatedKm)} kilometers. '
          '$readingLine',
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTokens.mileageCard,
          borderRadius: BorderRadius.circular(20),
        ),
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Estimated mileage',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.75),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${_formatKm(estimatedKm)} km',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 40,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                readingLine,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white.withValues(alpha: 0.65),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Semantics(
                excludeSemantics: false,
                child: OutlinedButton(
                  onPressed: onUpdateOdometer,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.4)),
                    minimumSize: const Size(double.infinity, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.button),
                    ),
                    textStyle: GoogleFonts.inter(
                        fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  child: const Text('Update odometer'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _shortDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[d.month - 1]} ${d.day}';
  }
}

/// Shown when the last real odometer reading is old.
class _StaleBanner extends StatelessWidget {
  const _StaleBanner({required this.days, required this.onUpdate});

  final int days;
  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppTokens.dueSoonBgDark : AppTokens.dueSoonBgLight;
    final fg = isDark ? AppTokens.dueSoonDark : AppTokens.dueSoonLight;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: fg, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Your last real reading was $days days ago. '
              'Update it to keep reminders accurate.',
              style: TextStyle(color: fg, fontSize: 14),
            ),
          ),
          TextButton(
            onPressed: onUpdate,
            child: Text(
              'Update',
              style: TextStyle(color: fg, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

class _AttentionTile extends StatelessWidget {
  const _AttentionTile({
    required this.overview,
    required this.estimatedKm,
    required this.onTap,
  });

  final ServiceOverview overview;
  final int estimatedKm;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isOverdue = overview.status.status == ServiceStatus.overdue;

    final bg = isOverdue
        ? (isDark ? AppTokens.overdueBgDark : AppTokens.overdueBgLight)
        : (isDark ? AppTokens.dueSoonBgDark : AppTokens.dueSoonBgLight);
    final fg = isOverdue
        ? (isDark ? AppTokens.overdueDark : AppTokens.overdueLight)
        : (isDark ? AppTokens.dueSoonDark : AppTokens.dueSoonLight);
    final label = isOverdue ? 'Overdue' : 'Due soon';

    String subtitle;
    if (isOverdue) {
      subtitle = overview.status.dueKm != null
          ? 'Was due at ${_formatKm(overview.status.dueKm!)} km'
          : 'Overdue';
    } else if (overview.status.dueKm != null) {
      final remaining = overview.status.dueKm! - estimatedKm;
      subtitle = remaining > 0
          ? 'Due in about ${_formatKm(remaining)} km'
          : 'Due soon';
    } else {
      subtitle = 'Due soon';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: ListTile(
        onTap: onTap,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            isOverdue ? Icons.warning_amber_rounded : Icons.schedule,
            color: fg,
            size: 22,
          ),
        ),
        title: Text(overview.type.name,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: theme.textTheme.bodySmall),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Text(
            label,
            style: TextStyle(
                color: fg, fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}

class _AllCaughtUp extends StatelessWidget {
  const _AllCaughtUp();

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
                  Text('Nothing is due right now.',
                      style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoBikeState extends StatelessWidget {
  const _NoBikeState({required this.onOpenMotorcycles});

  final VoidCallback? onOpenMotorcycles;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.screen),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.two_wheeler,
                    size: 64, color: theme.colorScheme.outline),
                const SizedBox(height: AppSpacing.md),
                Text('No active motorcycle',
                    style: theme.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Add a motorcycle or choose one as active to see its mileage and reminders.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                if (onOpenMotorcycles != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton.tonal(
                    onPressed: onOpenMotorcycles,
                    child: const Text('Go to Motorcycles'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardSkeleton extends StatefulWidget {
  const _DashboardSkeleton();

  @override
  State<_DashboardSkeleton> createState() => _DashboardSkeletonState();
}

class _DashboardSkeletonState extends State<_DashboardSkeleton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.3, end: 1.0).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final side = _sidePadding(MediaQuery.sizeOf(context).width);
    return Scaffold(
      body: SafeArea(
        child: FadeTransition(
          opacity: _animation,
          child: ListView(
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(side, AppSpacing.md, side, 0),
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _SkeletonBox(width: 140, height: 28),
                  _SkeletonBox(width: 120, height: 40, radius: 20),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              const _SkeletonBox(
                  width: double.infinity, height: 190, radius: 20),
              const SizedBox(height: AppSpacing.xl),
              const _SkeletonBox(width: 140, height: 24),
              const SizedBox(height: AppSpacing.md),
              ...List.generate(
                2,
                (index) => const Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _SkeletonBox(
                      width: double.infinity, height: 72, radius: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SkeletonBox extends StatelessWidget {
  final double width;
  final double height;
  final double radius;

  const _SkeletonBox({
    required this.width,
    required this.height,
    this.radius = 8,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
