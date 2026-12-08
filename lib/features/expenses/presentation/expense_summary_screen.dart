import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../motorcycles/providers/motorcycle_provider.dart';
import '../../odometer/providers/odometer_provider.dart';
import '../../services/providers/service_provider.dart';

/// Widest the content may get on big screens (web, tablets).
const double _maxContentWidth = 560;

/// The label of the "show every type" chip.
const String _all = 'All types';

/// Most months shown in the "By month" list.
const int _maxMonths = 12;

final NumberFormat _money =
    NumberFormat.currency(locale: 'en_PH', symbol: '₱');

double _sidePadding(double screenWidth) =>
    math.max(AppSpacing.screen, (screenWidth - _maxContentWidth) / 2);

const _monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

/// 202611 -> "Nov 2026"
String _monthLabel(int key) => '${_monthNames[key % 100 - 1]} ${key ~/ 100}';

enum _Period { month, year, all }

String _periodTitle(_Period p) => switch (p) {
      _Period.month => 'this month',
      _Period.year => 'this year',
      _Period.all => 'all time',
    };

class ExpenseSummaryScreen extends StatefulWidget {
  const ExpenseSummaryScreen({super.key});

  @override
  State<ExpenseSummaryScreen> createState() => _ExpenseSummaryScreenState();
}

class _ExpenseSummaryScreenState extends State<ExpenseSummaryScreen> {
  late final ServiceProvider _services;
  late final OdometerProvider _odo;

  _Period _period = _Period.year;
  String _type = _all;

  @override
  void initState() {
    super.initState();
    // Grabbed once, so we never touch `context` after an await.
    _services = context.read<ServiceProvider>();
    _odo = context.read<OdometerProvider>();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bike = context.read<MotorcycleProvider>().activeBike;
      // The Dashboard already loads this data. Load here only if nothing is
      // loaded yet, so opening this screen does not flip the loading state
      // under the Dashboard.
      if (bike != null && !_services.isLoading && _services.records.isEmpty) {
        _load(bike.id, bike.currentOdometer);
      }
    });
  }

  /// Uses the ESTIMATED mileage, like the Dashboard. This screen writes to
  /// the same ServiceProvider, so it must calculate with the same value.
  Future<void> _load(String bikeId, int fallbackOdometer) {
    return _services.loadData(
      motorcycleId: bikeId,
      estimatedOdometer: _odo.estimate?.estimatedKm ?? fallbackOdometer,
    );
  }

  Future<void> _refresh() async {
    final bike = context.read<MotorcycleProvider>().activeBike;
    if (bike != null) await _load(bike.id, bike.currentOdometer);
  }

  @override
  Widget build(BuildContext context) {
    final bike = context.watch<MotorcycleProvider>().activeBike;
    final service = context.watch<ServiceProvider>();
    final theme = Theme.of(context);
    final side = _sidePadding(MediaQuery.sizeOf(context).width);

    if (bike == null) return const _NoBikeState();

    final records = service.records;
    final now = DateTime.now();

    // Chips: "All types" plus one per service type that has records.
    final names = <String>{for (final r in records) r.serviceTypeName}.toList()
      ..sort();
    final type = (_type == _all || names.contains(_type)) ? _type : _all;

    bool inPeriod(DateTime d) => switch (_period) {
          _Period.month => d.year == now.year && d.month == now.month,
          _Period.year => d.year == now.year,
          _Period.all => true,
        };

    final filtered = records
        .where((r) =>
            inPeriod(r.serviceDate) &&
            (type == _all || r.serviceTypeName == type))
        .toList();

    // --- Totals ---
    var total = 0.0;
    final typeTotals = <String, double>{};
    final typeCounts = <String, int>{};
    final monthTotals = <int, double>{};
    for (final r in filtered) {
      total += r.cost;
      typeTotals[r.serviceTypeName] =
          (typeTotals[r.serviceTypeName] ?? 0) + r.cost;
      typeCounts[r.serviceTypeName] = (typeCounts[r.serviceTypeName] ?? 0) + 1;
      final key = r.serviceDate.year * 100 + r.serviceDate.month;
      monthTotals[key] = (monthTotals[key] ?? 0) + r.cost;
    }

    final byType = typeTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final monthKeys = (monthTotals.keys.toList()..sort((a, b) => b.compareTo(a)))
        .take(_maxMonths)
        .toList();
    final maxMonth = monthTotals.values.fold<double>(0, math.max);

    final showSpinner = service.isLoading && records.isEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Expense summary')),
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 3,
              child: (service.isLoading && records.isNotEmpty)
                  ? const LinearProgressIndicator(minHeight: 3)
                  : null,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                      side, AppSpacing.md, side, AppSpacing.xl),
                  children: [
                    _BikeBanner(name: bike.nickname),
                    const SizedBox(height: AppSpacing.md),

                    if (service.errorMessage != null) ...[
                      _ErrorBanner(
                        message: service.errorMessage!,
                        onRetry: _refresh,
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],

                    if (showSpinner)
                      const Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (records.isEmpty)
                      const _EmptyState(
                        title: 'No expenses yet',
                        message:
                            'Log a service to see how much your maintenance costs.',
                      )
                    else ...[
                      // --- Period ---
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<_Period>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: _Period.month,
                              label: Text('This month', maxLines: 1),
                            ),
                            ButtonSegment(
                              value: _Period.year,
                              label: Text('This year', maxLines: 1),
                            ),
                            ButtonSegment(
                              value: _Period.all,
                              label: Text('All time', maxLines: 1),
                            ),
                          ],
                          selected: {_period},
                          onSelectionChanged: (s) =>
                              setState(() => _period = s.first),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // --- Type chips ---
                      SizedBox(
                        height: 48,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final name in [_all, ...names])
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(name),
                                  selected: type == name,
                                  onSelected: (_) =>
                                      setState(() => _type = name),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      // --- Total ---
                      _TotalCard(
                        periodLabel: _periodTitle(_period),
                        total: total,
                        count: filtered.length,
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      if (filtered.isEmpty)
                        const _EmptyState(
                          title: 'Nothing in this period',
                          message: 'Try another period or service type.',
                        )
                      else ...[
                        // --- By service type ---
                        if (type == _all) ...[
                          _SectionTitle('By service type'),
                          for (final e in byType)
                            _BarRow(
                              label: e.key,
                              detail: _countText(typeCounts[e.key] ?? 0),
                              amount: _money.format(e.value),
                              share: total > 0 ? e.value / total : 0,
                              percent: total > 0
                                  ? '${(e.value / total * 100).round()}%'
                                  : null,
                            ),
                          const SizedBox(height: AppSpacing.md),
                        ],

                        // --- By month ---
                        if (_period != _Period.month) ...[
                          _SectionTitle('By month'),
                          for (final key in monthKeys)
                            _BarRow(
                              label: _monthLabel(key),
                              amount: _money.format(monthTotals[key]!),
                              share: maxMonth > 0
                                  ? monthTotals[key]! / maxMonth
                                  : 0,
                            ),
                        ],
                      ],

                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Totals come from your saved service records for '
                        '${bike.nickname}.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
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

  String _countText(int n) => '$n ${n == 1 ? 'service' : 'services'}';
}

// -------------------------------------------------------------------
// Pieces
// -------------------------------------------------------------------

class _TotalCard extends StatelessWidget {
  const _TotalCard({
    required this.periodLabel,
    required this.total,
    required this.count,
  });

  final String periodLabel;
  final double total;
  final int count;

  @override
  Widget build(BuildContext context) {
    final detail = count == 0
        ? 'No services in this period.'
        : '$count ${count == 1 ? 'service' : 'services'} · about '
            '${_money.format(total / count)} each';

    return Semantics(
      container: true,
      label: 'Total spent $periodLabel: ${_money.format(total)}. $detail',
      child: Container(
        width: double.infinity,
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
                'Total spent · $periodLabel',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.75),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                _money.format(total),
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 40,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                detail,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white.withValues(alpha: 0.65),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: theme.textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// A label, an amount, and a bar showing a share of something.
class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.label,
    required this.amount,
    required this.share,
    this.detail,
    this.percent,
  });

  final String label;
  final String amount;
  final double share; // 0.0 to 1.0
  final String? detail;
  final String? percent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sub = [
      if (detail != null) detail!,
      if (percent != null) percent!,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                amount,
                style: theme.textTheme.bodyLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          if (sub.isNotEmpty)
            Text(sub, style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: share.clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: scheme.surfaceContainerHighest,
              color: scheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Icon(Icons.payments_outlined,
              size: 56, color: theme.colorScheme.outline),
          const SizedBox(height: AppSpacing.md),
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _NoBikeState extends StatelessWidget {
  const _NoBikeState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Expense summary')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.screen),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.two_wheeler,
                  size: 64, color: theme.colorScheme.outline),
              const SizedBox(height: AppSpacing.md),
              Text('No active motorcycle', style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Choose an active motorcycle in the Motorcycles tab to see its expenses.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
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
              'Expenses for $name',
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