import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/validators.dart';
import '../../motorcycles/data/motorcycle_repository.dart';
import '../../motorcycles/providers/motorcycle_provider.dart';
import '../../odometer/providers/odometer_provider.dart';
import '../data/service_repository.dart';
import '../providers/service_provider.dart';
import 'log_service_screen.dart';

/// Widest the content may get on big screens (web, tablets).
const double _maxContentWidth = 560;

/// The label of the "show everything" chip.
const String _all = 'All';

double _sidePadding(double screenWidth) =>
    math.max(AppSpacing.screen, (screenWidth - _maxContentWidth) / 2);

/// 12480 -> "12,480"
String _formatKm(int km) => km.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );

/// 4250.5 -> "PHP 4,250.50"
String _formatMoney(double value) {
  final parts = value.toStringAsFixed(2).split('.');
  final whole = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return 'PHP $whole.${parts[1]}';
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];
const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'
];

String _shortDate(DateTime d) => '${_months[d.month - 1]} ${d.day}, ${d.year}';
String _monthYear(DateTime d) => '${_monthNames[d.month - 1]} ${d.year}';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String _filter = _all;

  /// Uses the ESTIMATED mileage, like the Dashboard does. Both screens
  /// write to the same ServiceProvider, so they must calculate with the
  /// same odometer value.
  int _estimate(Motorcycle bike) =>
      context.read<OdometerProvider>().estimate?.estimatedKm ??
      bike.currentOdometer;

  Future<void> _refresh(Motorcycle bike) {
    return context.read<ServiceProvider>().loadData(
          motorcycleId: bike.id,
          estimatedOdometer: _estimate(bike),
        );
  }

  // ---------------------------------------------------------------
  // Edit (bottom sheet)
  // ---------------------------------------------------------------
  Future<void> _editRecord(ServiceRecord record, Motorcycle bike) async {
    final result = await showModalBottomSheet<_EditResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _EditRecordSheet(record: record),
    );
    if (result == null || !mounted) return;

    if (result.delete) {
      await _deleteRecord(record, bike);
      return;
    }

    final service = context.read<ServiceProvider>();
    final bikes = context.read<MotorcycleProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final estimate = _estimate(bike);

    final ok = await service.updateRecord(
      id: record.id,
      cost: result.cost,
      notes: result.notes,
      motorcycleId: bike.id,
      estimatedOdometer: estimate,
    );
    if (ok) bikes.loadMotorcycles();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(ok
            ? 'Record updated.'
            : (service.errorMessage ?? 'Could not update the record.')),
      ));
  }

  // ---------------------------------------------------------------
  // Delete (confirmation first)
  // ---------------------------------------------------------------
  Future<void> _deleteRecord(ServiceRecord record, Motorcycle bike) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this record?'),
        content: Text(
          '${record.serviceTypeName} on ${_shortDate(record.serviceDate)} '
          '(${_formatKm(record.odometerValue.toInt())} km). '
          'The odometer reading stays in your history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    final service = context.read<ServiceProvider>();
    final bikes = context.read<MotorcycleProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final estimate = _estimate(bike);

    final ok = await service.deleteRecord(
      id: record.id,
      motorcycleId: bike.id,
      estimatedOdometer: estimate,
    );
    if (ok) bikes.loadMotorcycles();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(ok
            ? 'Record deleted.'
            : (service.errorMessage ?? 'Could not delete the record.')),
      ));
  }

  // ---------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final bike = context.watch<MotorcycleProvider>().activeBike;
    final service = context.watch<ServiceProvider>();
    final theme = Theme.of(context);
    final side = _sidePadding(MediaQuery.sizeOf(context).width);

    if (bike == null) return const _NoBikeState();

    final records = service.records;

    // Chips: "All" plus one per service type that has records.
    final names = <String>{for (final r in records) r.serviceTypeName}.toList()
      ..sort();
    final filter = (_filter == _all || names.contains(_filter)) ? _filter : _all;

    // Newest first, filtered.
    final visible = (filter == _all
        ? records.toList()
        : records.where((r) => r.serviceTypeName == filter).toList())
      ..sort((a, b) => b.serviceDate.compareTo(a.serviceDate));
    final total = visible.fold<double>(0, (sum, r) => sum + r.cost);

    // Flat list of month headers (String) and records.
    final items = <Object>[];
    String? lastMonth;
    for (final r in visible) {
      final month = _monthYear(r.serviceDate);
      if (month != lastMonth) {
        items.add(month);
        lastMonth = month;
      }
      items.add(r);
    }

    final showInitialSpinner = service.isLoading && records.isEmpty;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // --- Title row ---
            Padding(
              padding:
                  EdgeInsets.fromLTRB(side, AppSpacing.md, side, AppSpacing.sm),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'History',
                      style: theme.textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(bike.nickname, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ),

            // --- Filter chips ---
            if (names.isNotEmpty)
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: side),
                  children: [
                    for (final name in [_all, ...names])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(name),
                          selected: filter == name,
                          onSelected: (_) => setState(() => _filter = name),
                        ),
                      ),
                  ],
                ),
              ),

            // --- Summary line ---
            if (visible.isNotEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(side, 4, side, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${visible.length} '
                    '${visible.length == 1 ? 'service' : 'services'}'
                    ' · ${_formatMoney(total)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),

            // --- List ---
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _refresh(bike),
                child: showInitialSpinner
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: const [
                          SizedBox(height: 120),
                          Center(child: CircularProgressIndicator()),
                        ],
                      )
                    : items.isEmpty
                        ? _EmptyState(
                            side: side,
                            error: service.errorMessage,
                            hasRecords: records.isNotEmpty,
                            onRetry: () => _refresh(bike),
                            onLog: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => LogServiceScreen(bike: bike),
                              ),
                            ),
                          )
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding:
                                EdgeInsets.fromLTRB(side, 4, side, 24),
                            itemCount: items.length +
                                (service.errorMessage != null ? 1 : 0),
                            itemBuilder: (context, i) {
                              // A failure keeps the list and adds a banner.
                              if (service.errorMessage != null) {
                                if (i == 0) {
                                  return Padding(
                                    padding: const EdgeInsets.only(
                                        bottom: AppSpacing.md),
                                    child: _ErrorBanner(
                                      message: service.errorMessage!,
                                      onRetry: () => _refresh(bike),
                                    ),
                                  );
                                }
                                i -= 1;
                              }
                              final item = items[i];
                              if (item is String) {
                                return Padding(
                                  padding: EdgeInsets.only(
                                      top: i == 0 ? 0 : 12, bottom: 8, left: 4),
                                  child: Text(
                                    item,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                );
                              }
                              final record = item as ServiceRecord;
                              return Padding(
                                padding: const EdgeInsets.only(
                                    bottom: AppSpacing.sm),
                                child: Dismissible(
                                  key: ValueKey(record.id),
                                  direction: DismissDirection.endToStart,
                                  background: const _DeleteBackground(),
                                  // Delete inside confirmDismiss and return
                                  // false: the list rebuilds from the
                                  // provider, so the card is not removed by
                                  // the Dismissible itself.
                                  confirmDismiss: (_) async {
                                    await _deleteRecord(record, bike);
                                    return false;
                                  },
                                  child: _RecordCard(
                                    record: record,
                                    onTap: () => _editRecord(record, bike),
                                  ),
                                ),
                              );
                            },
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
// Pieces
// -------------------------------------------------------------------

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.record, required this.onTap});

  final ServiceRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final notes = record.notes;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.build_outlined, size: 22, color: scheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.serviceTypeName,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_shortDate(record.serviceDate)} · '
                      '${_formatKm(record.odometerValue.toInt())} km',
                      style: theme.textTheme.bodySmall,
                    ),
                    if (notes != null && notes.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        notes,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _formatMoney(record.cost),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: scheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 20),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.side,
    required this.error,
    required this.hasRecords,
    required this.onRetry,
    required this.onLog,
  });

  final double side;
  final String? error;
  final bool hasRecords;
  final VoidCallback onRetry;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.symmetric(horizontal: side),
      children: [
        if (error != null) ...[
          const SizedBox(height: AppSpacing.md),
          _ErrorBanner(message: error!, onRetry: onRetry),
        ],
        const SizedBox(height: 72),
        Icon(Icons.history, size: 64, color: theme.colorScheme.outline),
        const SizedBox(height: AppSpacing.md),
        Text(
          hasRecords ? 'Nothing for this filter' : 'No services logged yet',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          hasRecords
              ? 'Choose another service type, or All.'
              : 'Your service history will appear here after you log your first service.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        if (!hasRecords) ...[
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: FilledButton.tonal(
              onPressed: onLog,
              child: const Text('Log service'),
            ),
          ),
        ],
      ],
    );
  }
}

class _NoBikeState extends StatelessWidget {
  const _NoBikeState();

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
                Text('No active motorcycle', style: theme.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Choose an active motorcycle in the Motorcycles tab to see its service history.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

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

// -------------------------------------------------------------------
// Edit sheet
// -------------------------------------------------------------------

/// What the edit sheet returns: new values, or a request to delete.
class _EditResult {
  const _EditResult.save(this.cost, this.notes) : delete = false;
  const _EditResult.delete()
      : cost = 0,
        notes = null,
        delete = true;

  final double cost;
  final String? notes;
  final bool delete;
}

class _EditRecordSheet extends StatefulWidget {
  const _EditRecordSheet({required this.record});
  final ServiceRecord record;

  @override
  State<_EditRecordSheet> createState() => _EditRecordSheetState();
}

class _EditRecordSheetState extends State<_EditRecordSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _costController;
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    _costController =
        TextEditingController(text: widget.record.cost.toStringAsFixed(2));
    _notesController = TextEditingController(text: widget.record.notes ?? '');
  }

  @override
  void dispose() {
    _costController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    // Trim BEFORE parsing.
    final costText = _costController.text.trim();
    final cost = costText.isEmpty ? 0.0 : double.parse(costText);
    final notesText = _notesController.text.trim();
    Navigator.pop(
      context,
      _EditResult.save(cost, notesText.isEmpty ? null : notesText),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final record = widget.record;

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
              Text('Edit record', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                '${record.serviceTypeName} · ${_shortDate(record.serviceDate)} '
                '· ${_formatKm(record.odometerValue.toInt())} km',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 2),
              Text(
                "The type, date, and odometer can't be changed here. To change "
                'them, delete this record and log it again.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _costController,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Cost (PHP)',
                  prefixIcon: Icon(Icons.payments_outlined),
                ),
                validator: Validators.cost,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _notesController,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
                validator: Validators.notes,
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () =>
                        Navigator.pop(context, const _EditResult.delete()),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                    style: TextButton.styleFrom(foregroundColor: scheme.error),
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