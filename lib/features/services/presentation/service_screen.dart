import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../motorcycles/data/motorcycle_repository.dart';
import '../../odometer/providers/odometer_provider.dart';
import '../domain/service_calculator.dart';
import '../providers/service_provider.dart';
import 'service_history_screen.dart';
import 'log_service_screen.dart';

class ServiceScreen extends StatefulWidget {
  final Motorcycle bike;
  const ServiceScreen({super.key, required this.bike});

  @override
  State<ServiceScreen> createState() => _ServiceScreenState();
}

class _ServiceScreenState extends State<ServiceScreen> {
  // This is our "motion sensor" to detect if the odometer changed
  int? _lastLoadedOdometer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    
    // Watch the current estimated odometer
    final currentEstimate = context.watch<OdometerProvider>().estimate?.estimatedKm;
    
    // If the odometer changed (or this is the first load), refresh the data!
    if (currentEstimate != _lastLoadedOdometer) {
      _lastLoadedOdometer = currentEstimate;
      
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshData();
      });
    }
  }

  Future<void> _refreshData() async {
    final odometerProvider = context.read<OdometerProvider>();
    
    // Ensure odometer history is loaded
    await odometerProvider.loadReadings(
      motorcycleId: widget.bike.id,
      dailyDistanceKm: widget.bike.dailyDistanceKm,
      currentOdometerFallback: widget.bike.currentOdometer,
    );

    final estimatedOdo = odometerProvider.estimate?.estimatedKm ?? widget.bike.currentOdometer;

    if (mounted) {
      await context.read<ServiceProvider>().loadData(
        motorcycleId: widget.bike.id,
        estimatedOdometer: estimatedOdo,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ServiceProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.bike.nickname} - Services'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'View History',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ServiceHistoryScreen(bike: widget.bike),
                ),
              );
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshData,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            if (provider.errorMessage != null)
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                margin: const EdgeInsets.only(bottom: AppSpacing.md),
                color: theme.colorScheme.errorContainer,
                child: Text(provider.errorMessage!, style: TextStyle(color: theme.colorScheme.onErrorContainer)),
              ),

            if (provider.isLoading && provider.overviews.isEmpty)
              const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator())),

            if (!provider.isLoading && provider.overviews.isEmpty)
              const Center(child: Text('No service types found.')),

            ...provider.overviews.map((overview) => _ServiceCard(overview: overview)),
            const SizedBox(height: 80),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          // Wait for the log screen to close
          await Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => LogServiceScreen(bike: widget.bike), 
          ));
          // Force a refresh when we come back
          if (mounted) _refreshData();
        },
        icon: const Icon(Icons.build),
        label: const Text('Log Service'),
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  final ServiceOverview overview;
  const _ServiceCard({required this.overview});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    Color badgeColor;
    Color textColor;
    String statusText;

    switch (overview.status.status) {
      case ServiceStatus.overdue:
        badgeColor = isDark ? AppTokens.overdueBgDark : AppTokens.overdueBgLight;
        textColor = isDark ? AppTokens.overdueDark : AppTokens.overdueLight;
        statusText = 'Overdue';
        break;
      case ServiceStatus.dueSoon:
        badgeColor = isDark ? AppTokens.dueSoonBgDark : AppTokens.dueSoonBgLight;
        textColor = isDark ? AppTokens.dueSoonDark : AppTokens.dueSoonLight;
        statusText = 'Due soon';
        break;
      case ServiceStatus.ok:
        badgeColor = isDark ? AppTokens.okBgDark : AppTokens.okBgLight;
        textColor = isDark ? AppTokens.okDark : AppTokens.okLight;
        statusText = 'OK';
        break;
      case ServiceStatus.noRecord:
        badgeColor = theme.colorScheme.surfaceContainerHighest;
        textColor = theme.colorScheme.onSurfaceVariant;
        statusText = 'No Record';
        break;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(overview.type.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: badgeColor, borderRadius: BorderRadius.circular(20)),
                  child: Text(statusText, style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            
            if (overview.status.status == ServiceStatus.noRecord)
              Text('Log your first service to start tracking.', style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic, color: theme.colorScheme.onSurfaceVariant))
            else ...[
              if (overview.status.dueKm != null)
                Text('Due at: ${overview.status.dueKm} km', style: theme.textTheme.bodyMedium),
              if (overview.status.dueDate != null)
                Text('Due on: ${overview.status.dueDate!.year}-${overview.status.dueDate!.month.toString().padLeft(2, '0')}-${overview.status.dueDate!.day.toString().padLeft(2, '0')}', style: theme.textTheme.bodyMedium),
            ],
            
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Interval: ${overview.intervalKm != null ? '${overview.intervalKm} km' : ''}${overview.intervalKm != null && overview.intervalMonths != null ? ' / ' : ''}${overview.intervalMonths != null ? '${overview.intervalMonths} months' : ''}',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}