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

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String? _lastLoadedBikeId;
  int? _lastLoadedOdometer;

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

    final estimatedOdo =
        odoProvider.estimate?.estimatedKm ?? bike.currentOdometer;

    if (mounted) {
      await serviceProvider.loadData(
        motorcycleId: bike.id,
        estimatedOdometer: estimatedOdo,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bikeProvider = context.watch<MotorcycleProvider>();
    final activeBike = bikeProvider.activeBike;
    final odoProvider = context.watch<OdometerProvider>();
    final serviceProvider = context.watch<ServiceProvider>();
    final theme = Theme.of(context);

    if (activeBike == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Dashboard')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.two_wheeler,
                  size: 64, color: theme.colorScheme.outline),
              const SizedBox(height: AppSpacing.md),
              const Text('No active motorcycle.'),
              const SizedBox(height: AppSpacing.sm),
              const Text('Go to the Motorcycles tab to add or activate one.'),
            ],
          ),
        ),
      );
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
    final scheme = theme.colorScheme;

    final attention = services.overviews
        .where((o) =>
            o.status.status == ServiceStatus.overdue ||
            o.status.status == ServiceStatus.dueSoon)
        .toList();

    final estimatedKm = odo.estimate?.estimatedKm ?? bike.currentOdometer;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(
                      color: scheme.outline.withValues(alpha: 0.3)),
                ),
                child: Text(bike.nickname,
                    style: theme.textTheme.titleSmall),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => _loadData(bike),
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.screen),
                children: [
                  _MileageCard(
                    estimatedKm: estimatedKm,
                    lastReadingKm: odo.latestReading?.valueKm,
                    lastReadingDate: odo.latestReading?.readingDate,
                    onUpdateOdometer: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => UpdateOdometerScreen(bike: bike),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text('Needs attention',
                      style: theme.textTheme.titleLarge),
                  const SizedBox(height: AppSpacing.md),
                  if (attention.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.md),
                      child: Text('All caught up!',
                          style: theme.textTheme.bodyMedium),
                    )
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
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen, 0, AppSpacing.screen, AppSpacing.md),
            child: FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => LogServiceScreen(bike: bike),
                ),
              ),
              child: const Text('Log service'),
            ),
          ),
        ],
      ),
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
        : 'Estimated. Last real reading: $lastReadingKm km on '
            '${_shortDate(lastReadingDate!)}.';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTokens.mileageCard,
        borderRadius: BorderRadius.circular(20),
      ),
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
            '$estimatedKm km',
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
          OutlinedButton(
            onPressed: onUpdateOdometer,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.button),
              ),
              textStyle: GoogleFonts.inter(
                  fontSize: 16, fontWeight: FontWeight.w600),
            ),
            child: const Text('Update odometer'),
          ),
        ],
      ),
    );
  }

  static String _shortDate(DateTime d) {
    const months = [
      'Jan','Feb','Mar','Apr','May','Jun',
      'Jul','Aug','Sep','Oct','Nov','Dec'
    ];
    return '${months[d.month - 1]} ${d.day}';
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
          ? 'Was due at ${overview.status.dueKm} km'
          : 'Overdue';
    } else {
      if (overview.status.dueKm != null) {
        final remaining = overview.status.dueKm! - estimatedKm;
        subtitle = remaining > 0 ? 'Due in about $remaining km' : 'Due soon';
      } else {
        subtitle = 'Due soon';
      }
    }

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: ListTile(
        onTap: onTap,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 6),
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
    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard')),
      body: FadeTransition(
        opacity: _animation,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _SkeletonBox(width: 100, height: 24),
                        _SkeletonBox(width: 60, height: 24, radius: 20),
                      ],
                    ),
                    SizedBox(height: AppSpacing.lg),
                    _SkeletonBox(width: 120, height: 14),
                    SizedBox(height: AppSpacing.sm),
                    _SkeletonBox(width: 200, height: 40),
                    SizedBox(height: AppSpacing.sm),
                    _SkeletonBox(width: 180, height: 14),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            const _SkeletonBox(width: 140, height: 24),
            const SizedBox(height: AppSpacing.md),
            ...List.generate(
              2,
              (index) => Card(
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _SkeletonBox(width: 150, height: 18),
                          SizedBox(height: AppSpacing.sm),
                          _SkeletonBox(width: 100, height: 14),
                        ],
                      ),
                      _SkeletonBox(width: 80, height: 28, radius: 20),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Row(
              children: const [
                Expanded(
                    child: _SkeletonBox(
                        width: double.infinity, height: 52, radius: 26)),
                SizedBox(width: AppSpacing.md),
                Expanded(
                    child: _SkeletonBox(
                        width: double.infinity, height: 52, radius: 26)),
              ],
            ),
          ],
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