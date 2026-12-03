import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../motorcycles/providers/motorcycle_provider.dart';
import '../../odometer/providers/odometer_provider.dart';
import '../../services/domain/service_calculator.dart';
import '../../services/providers/service_provider.dart';

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  Future<void> _loadData() async {
    final activeBike = context.read<MotorcycleProvider>().activeBike;
    if (activeBike != null) {
      final odoProvider = context.read<OdometerProvider>();
      await odoProvider.loadReadings(
        motorcycleId: activeBike.id,
        dailyDistanceKm: activeBike.dailyDistanceKm,
        currentOdometerFallback: activeBike.currentOdometer,
      );
      
      final estOdo = odoProvider.estimate?.estimatedKm ?? activeBike.currentOdometer;
      
      if (mounted) {
        await context.read<ServiceProvider>().loadData(
          motorcycleId: activeBike.id,
          estimatedOdometer: estOdo,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bikeProvider = context.watch<MotorcycleProvider>();
    final odoProvider = context.watch<OdometerProvider>();
    final serviceProvider = context.watch<ServiceProvider>();
    final activeBike = bikeProvider.activeBike;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (activeBike == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Reminders')),
        body: const Center(child: Text('No active motorcycle.')),
      );
    }

    final estimatedOdo = odoProvider.estimate?.estimatedKm ?? activeBike.currentOdometer;
    final overdueItems = serviceProvider.overviews.where((o) => o.status.status == ServiceStatus.overdue).toList();
    final dueSoonItems = serviceProvider.overviews.where((o) => o.status.status == ServiceStatus.dueSoon).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Reminders')),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            if (overdueItems.isEmpty && dueSoonItems.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 32),
                child: Center(child: Text('All caught up! No reminders.')),
              ),

            // OVERDUE SECTION
            if (overdueItems.isNotEmpty) ...[
              Text(
                'Overdue', 
                style: theme.textTheme.titleLarge?.copyWith(
                  color: isDark ? AppTokens.overdueDark : AppTokens.overdueLight, 
                  fontWeight: FontWeight.bold
                )
              ),
              const SizedBox(height: AppSpacing.sm),
              ...overdueItems.map((o) => Card(
                margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
                  title: Text(o.type.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('Was due at ${o.status.dueKm ?? ''} km'),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isDark ? AppTokens.overdueBgDark : AppTokens.overdueBgLight, 
                      borderRadius: BorderRadius.circular(AppRadius.pill)
                    ),
                    child: Text(
                      'Overdue', 
                      style: TextStyle(
                        color: isDark ? AppTokens.overdueDark : AppTokens.overdueLight, 
                        fontSize: 12, 
                        fontWeight: FontWeight.bold
                      )
                    ),
                  ),
                ),
              )),
            ],

            const SizedBox(height: AppSpacing.lg),

            // DUE SOON SECTION
            if (dueSoonItems.isNotEmpty) ...[
              Text(
                'Due soon', 
                style: theme.textTheme.titleLarge?.copyWith(
                  color: isDark ? AppTokens.dueSoonDark : AppTokens.dueSoonLight, 
                  fontWeight: FontWeight.bold
                )
              ),
              const SizedBox(height: AppSpacing.sm),
              ...dueSoonItems.map((o) {
                // Use estimatedOdo to match the ServiceCalculator logic
                final remaining = o.status.dueKm != null ? (o.status.dueKm! - estimatedOdo) : 0;
                
                return Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
                    title: Text(o.type.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(o.status.dueKm != null ? 'Due in about $remaining km' : 'Due soon'),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: isDark ? AppTokens.dueSoonBgDark : AppTokens.dueSoonBgLight, 
                        borderRadius: BorderRadius.circular(AppRadius.pill)
                      ),
                      child: Text(
                        'Due soon', 
                        style: TextStyle(
                          color: isDark ? AppTokens.dueSoonDark : AppTokens.dueSoonLight, 
                          fontSize: 12, 
                          fontWeight: FontWeight.bold
                        )
                      ),
                    ),
                  ),
                );
              }),
            ],

            const SizedBox(height: AppSpacing.xl),
            Center(
              child: Text(
                'On your phone, due soon and overdue items also arrive as notifications. On the web, this list is your reminder.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}