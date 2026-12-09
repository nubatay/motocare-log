import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../motorcycles/data/motorcycle_repository.dart';
import '../../odometer/providers/odometer_provider.dart';
import '../providers/service_provider.dart';

/// Widest the content may get on big screens (web, tablets).
const double _maxContentWidth = 560;

/// Sensible upper limits for an interval. The database only checks that a
/// value is above 0, so these limits live in the app.
const int _maxIntervalKm = 100000;
const int _maxIntervalMonths = 120;

double _sidePadding(double screenWidth) =>
    math.max(AppSpacing.screen, (screenWidth - _maxContentWidth) / 2);

/// 12480 -> "12,480"
String _formatKm(int km) => km.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );

/// (3500, 6) -> "3,500 km or 6 months"
String _intervalText(int? km, int? months) {
  final parts = [
    if (km != null) '${_formatKm(km)} km',
    if (months != null) '$months ${months == 1 ? 'month' : 'months'}',
  ];
  return parts.join(' or ');
}

class ServiceIntervalsScreen extends StatelessWidget {
  final Motorcycle bike;
  const ServiceIntervalsScreen({super.key, required this.bike});

  /// The ESTIMATED mileage, like the Dashboard uses. Every reload here
  /// writes into the shared ServiceProvider, so it must calculate with the
  /// same value as the Dashboard.
  int _estimate(BuildContext context) =>
      context.read<OdometerProvider>().estimate?.estimatedKm ??
      bike.currentOdometer;

  Future<void> _refresh(BuildContext context) {
    return context.read<ServiceProvider>().loadData(
          motorcycleId: bike.id,
          estimatedOdometer: _estimate(context),
        );
  }

  void _say(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------------------------------------------------------------
  // Edit one interval (bottom sheet)
  // ---------------------------------------------------------------
  Future<void> _edit(BuildContext context, ServiceOverview overview) async {
    // An empty id means this interval does not exist in the database yet.
    if (overview.intervalId.isEmpty) {
      _say(
        context,
        'This interval is not set up yet. Tap "Reset all to default" first.',
      );
      return;
    }

    final result = await showModalBottomSheet<_IntervalResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _EditIntervalSheet(overview: overview),
    );
    if (result == null || !context.mounted) return;

    final provider = context.read<ServiceProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final estimate = _estimate(context);

    final ok = await provider.updateInterval(
      id: overview.intervalId,
      motorcycleId: bike.id,
      estimatedOdometer: estimate,
      km: result.km,
      months: result.months,
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(ok
            ? '${overview.type.name} interval updated.'
            : (provider.errorMessage ?? 'Could not update the interval.')),
      ));
  }

  // ---------------------------------------------------------------
  // Reset all to default
  // ---------------------------------------------------------------
  Future<void> _resetDefaults(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset all to default?'),
        content: const Text(
          'Every service interval for this motorcycle goes back to its '
          'default. Your own changes will be lost, and your due dates will '
          'be recalculated.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;

    final provider = context.read<ServiceProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final estimate = _estimate(context);

    final ok = await provider.resetIntervals(
      motorcycleId: bike.id,
      estimatedOdometer: estimate,
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(ok
            ? 'Intervals reset to default.'
            : (provider.errorMessage ?? 'Could not reset the intervals.')),
      ));
  }

  // ---------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ServiceProvider>();
    final theme = Theme.of(context);
    final side = _sidePadding(MediaQuery.sizeOf(context).width);
    final overviews = provider.overviews;
    final showSpinner = provider.isLoading && overviews.isEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Service intervals')),
      body: SafeArea(
        child: Column(
          children: [
            // Thin bar while saving or reloading a list that is shown.
            SizedBox(
              height: 3,
              child: (provider.isLoading && overviews.isNotEmpty)
                  ? const LinearProgressIndicator(minHeight: 3)
                  : null,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _refresh(context),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                      side, AppSpacing.md, side, AppSpacing.xl),
                  children: [
                    _BikeBanner(name: bike.nickname),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'How often each service is due. Changes update your '
                      'due dates and reminders.',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.md),

                    if (provider.errorMessage != null) ...[
                      _ErrorBanner(
                        message: provider.errorMessage!,
                        onRetry: () => _refresh(context),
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
                            Icon(Icons.tune,
                                size: 56, color: theme.colorScheme.outline),
                            const SizedBox(height: AppSpacing.md),
                            Text('No intervals to show',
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
                      for (final o in overviews)
                        _IntervalCard(
                          overview: o,
                          onTap: () => _edit(context, o),
                        ),
                      const SizedBox(height: AppSpacing.lg),
                      OutlinedButton.icon(
                        onPressed:
                            provider.isLoading ? null : () => _resetDefaults(context),
                        icon: const Icon(Icons.restart_alt),
                        label: const Text('Reset all to default'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------
// Card
// -------------------------------------------------------------------

class _IntervalCard extends StatelessWidget {
  const _IntervalCard({required this.overview, required this.onTap});

  final ServiceOverview overview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final type = overview.type;

    final isCustom = overview.intervalKm != type.defaultIntervalKm ||
        overview.intervalMonths != type.defaultIntervalMonths;
    final text = _intervalText(overview.intervalKm, overview.intervalMonths);

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.tune_outlined, size: 22, color: scheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type.name,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      text.isEmpty ? 'No interval set' : 'Every $text',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: isCustom
                            ? scheme.primaryContainer
                            : scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        isCustom ? 'Customized' : 'Default',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isCustom
                              ? scheme.onPrimaryContainer
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.edit_outlined, size: 20, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------
// Edit sheet
// -------------------------------------------------------------------

/// What the edit sheet returns.
class _IntervalResult {
  const _IntervalResult(this.km, this.months);
  final int? km;
  final int? months;
}

class _EditIntervalSheet extends StatefulWidget {
  const _EditIntervalSheet({required this.overview});
  final ServiceOverview overview;

  @override
  State<_EditIntervalSheet> createState() => _EditIntervalSheetState();
}

class _EditIntervalSheetState extends State<_EditIntervalSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _kmController;
  late final TextEditingController _monthsController;

  @override
  void initState() {
    super.initState();
    _kmController = TextEditingController(
        text: widget.overview.intervalKm?.toString() ?? '');
    _monthsController = TextEditingController(
        text: widget.overview.intervalMonths?.toString() ?? '');
  }

  @override
  void dispose() {
    _kmController.dispose();
    _monthsController.dispose();
    super.dispose();
  }

  String? _validateKm(String? value) {
    final km = (value ?? '').trim();
    final months = _monthsController.text.trim();
    if (km.isEmpty && months.isEmpty) {
      return 'Enter kilometers, months, or both.';
    }
    if (km.isEmpty) return null;
    final n = int.tryParse(km);
    if (n == null || n < 1 || n > _maxIntervalKm) {
      return 'Enter a whole number from 1 to ${_formatKm(_maxIntervalKm)}.';
    }
    return null;
  }

  String? _validateMonths(String? value) {
    final months = (value ?? '').trim();
    if (months.isEmpty) return null;
    final n = int.tryParse(months);
    if (n == null || n < 1 || n > _maxIntervalMonths) {
      return 'Enter a whole number from 1 to $_maxIntervalMonths.';
    }
    return null;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    // Trim BEFORE parsing.
    final kmText = _kmController.text.trim();
    final monthsText = _monthsController.text.trim();
    Navigator.pop(
      context,
      _IntervalResult(
        kmText.isEmpty ? null : int.parse(kmText),
        monthsText.isEmpty ? null : int.parse(monthsText),
      ),
    );
  }

  void _useDefault() {
    final type = widget.overview.type;
    Navigator.pop(
      context,
      _IntervalResult(type.defaultIntervalKm, type.defaultIntervalMonths),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final type = widget.overview.type;
    final defaultText =
        _intervalText(type.defaultIntervalKm, type.defaultIntervalMonths);

    return Padding(
      // Lifts the sheet above the keyboard.
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(type.name, style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                defaultText.isEmpty
                    ? 'No default interval.'
                    : 'Default: $defaultText',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _kmController,
                autofocus: true,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: const InputDecoration(
                  labelText: 'Kilometers',
                  hintText: 'e.g. 5000',
                  prefixIcon: Icon(Icons.speed_outlined),
                  helperText: 'Leave empty if this service is only by time.',
                  helperMaxLines: 2,
                ),
                validator: _validateKm,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _monthsController,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(3),
                ],
                decoration: const InputDecoration(
                  labelText: 'Months',
                  hintText: 'e.g. 6',
                  prefixIcon: Icon(Icons.event_outlined),
                  helperText: 'Leave empty if this service is only by distance.',
                  helperMaxLines: 2,
                ),
                validator: _validateMonths,
                onFieldSubmitted: (_) => _save(),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: _useDefault,
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Use default'),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _save,
                    style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
                    child: const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------------
// Shared pieces
// -------------------------------------------------------------------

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