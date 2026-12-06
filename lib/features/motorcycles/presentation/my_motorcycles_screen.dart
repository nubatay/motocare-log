import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../odometer/presentation/odometer_screen.dart';
import '../../services/presentation/service_screen.dart';
import '../data/motorcycle_repository.dart';
import '../providers/motorcycle_provider.dart';
import 'add_edit_motorcycle_screen.dart';

/// Widest the content may get on big screens (web, tablets).
const double _maxContentWidth = 560;

double _sidePadding(double screenWidth) =>
    math.max(AppSpacing.screen, (screenWidth - _maxContentWidth) / 2);

/// 12480 -> "12,480"
String _formatKm(int km) => km.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );

/// 25.0 -> "25", 25.5 -> "25.5"
String _formatDaily(double km) =>
    km % 1 == 0 ? km.toInt().toString() : km.toStringAsFixed(1);

class MyMotorcyclesScreen extends StatefulWidget {
  const MyMotorcyclesScreen({super.key});

  @override
  State<MyMotorcyclesScreen> createState() => _MyMotorcyclesScreenState();
}

class _MyMotorcyclesScreenState extends State<MyMotorcyclesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<MotorcycleProvider>().loadMotorcycles();
    });
  }

  Future<void> _reload() => context.read<MotorcycleProvider>().loadMotorcycles();

  void _openAdd() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AddEditMotorcycleScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MotorcycleProvider>();
    final theme = Theme.of(context);
    final side = _sidePadding(MediaQuery.sizeOf(context).width);
    final hasBikes =
        provider.activeBikes.isNotEmpty || provider.archivedBikes.isNotEmpty;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                  side, AppSpacing.md, side, AppSpacing.sm),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'My motorcycles',
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            // Thin loading bar while reloading a list that is already shown.
            SizedBox(
              height: 3,
              child: (provider.isLoading && hasBikes)
                  ? const LinearProgressIndicator(minHeight: 3)
                  : null,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _reload,
                child: _buildContent(context, provider, side, hasBikes),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAdd,
        icon: const Icon(Icons.add),
        label: const Text('Add motorcycle'),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    MotorcycleProvider provider,
    double side,
    bool hasBikes,
  ) {
    final theme = Theme.of(context);

    // First load: nothing to show yet.
    if (provider.isLoading && !hasBikes) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 120),
          Center(child: CircularProgressIndicator()),
        ],
      );
    }

    // Failed and nothing to show: explain and offer a retry.
    if (!hasBikes && provider.errorMessage != null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(side, AppSpacing.lg, side, 0),
        children: [
          _ErrorBanner(message: provider.errorMessage!, onRetry: _reload),
        ],
      );
    }

    if (!hasBikes) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: side),
        children: [
          const SizedBox(height: 96),
          Icon(Icons.two_wheeler, size: 72, color: theme.colorScheme.outline),
          const SizedBox(height: AppSpacing.md),
          Text(
            'No motorcycles yet',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Add your motorcycle to see its mileage and reminders.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      );
    }

    final busy = provider.isLoading;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(side, AppSpacing.sm, side, 96),
      children: [
        // A failure keeps the list visible and adds a banner on top.
        if (provider.errorMessage != null) ...[
          _ErrorBanner(message: provider.errorMessage!, onRetry: _reload),
          const SizedBox(height: AppSpacing.md),
        ],
        if (provider.activeBikes.isNotEmpty) ...[
          _SectionLabel('Your motorcycles'),
          ...provider.activeBikes.map((b) => _BikeCard(bike: b, busy: busy)),
        ],
        if (provider.archivedBikes.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          _SectionLabel('Archived (${provider.archivedBikes.length})'),
          ...provider.archivedBikes.map((b) => _BikeCard(bike: b, busy: busy)),
        ],
      ],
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

class _BikeCard extends StatelessWidget {
  const _BikeCard({required this.bike, required this.busy});

  final Motorcycle bike;

  /// True while the provider is working. Disables "Switch to this".
  final bool busy;

  void _push(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  Future<void> _switch(BuildContext context) async {
    // Grab these before the await so we never use a stale context.
    final provider = context.read<MotorcycleProvider>();
    final messenger = ScaffoldMessenger.of(context);

    final ok = await provider.switchActiveMotorcycle(bike.id);
    if (ok) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('${bike.nickname} is now active.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final subtitle = '${bike.year != null ? '${bike.year} ' : ''}${bike.model}';
    final canSwitch = !bike.isActive && !bike.isArchived;

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _push(context, AddEditMotorcycleScreen(bike: bike)),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: bike.isActive
                          ? scheme.primary
                          : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.two_wheeler,
                      color: bike.isActive
                          ? scheme.onPrimary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bike.nickname,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  if (bike.isActive)
                    _Chip(
                      text: 'Active',
                      background: scheme.primaryContainer,
                      foreground: scheme.onPrimaryContainer,
                    ),
                  if (bike.isArchived)
                    _Chip(
                      text: 'Archived',
                      background: scheme.surfaceContainerHighest,
                      foreground: scheme.onSurfaceVariant,
                    ),
                  PopupMenuButton<String>(
                    tooltip: 'More actions',
                    onSelected: (value) {
                      switch (value) {
                        case 'edit':
                          _push(context, AddEditMotorcycleScreen(bike: bike));
                        case 'odometer':
                          _push(context, OdometerScreen(bike: bike));
                        case 'services':
                          _push(context, ServiceScreen(bike: bike));
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'edit',
                        child: _MenuRow(Icons.edit_outlined, 'Edit details'),
                      ),
                      PopupMenuItem(
                        value: 'odometer',
                        child:
                            _MenuRow(Icons.speed_outlined, 'Odometer history'),
                      ),
                      PopupMenuItem(
                        value: 'services',
                        child: _MenuRow(Icons.build_outlined, 'Service records'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Icon(Icons.speed_outlined, size: 18, color: scheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    '${_formatKm(bike.currentOdometer)} km',
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  if (bike.dailyDistanceKm > 0) ...[
                    const SizedBox(width: 12),
                    Text(
                      '${_formatDaily(bike.dailyDistanceKm)} km/day',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
              if (canSwitch) ...[
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonal(
                    onPressed: busy ? null : () => _switch(context),
                    child: const Text('Switch to this'),
                  ),
                ),
              ],
              if (bike.isArchived) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Archived. Its history is kept.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.text,
    required this.background,
    required this.foreground,
  });

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 12),
        Text(label),
      ],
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
              child: Text(
                message,
                style: TextStyle(color: scheme.onErrorContainer),
              ),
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