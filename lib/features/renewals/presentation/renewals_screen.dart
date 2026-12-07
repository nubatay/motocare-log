import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../motorcycles/data/motorcycle_repository.dart';
import '../../motorcycles/providers/motorcycle_provider.dart';
import '../data/renewal_repository.dart';
import '../providers/renewal_provider.dart';

/// Widest the content may get on big screens (web, tablets).
const double _maxContentWidth = 560;

/// The only renewal types the database accepts.
const _types = ['registration', 'insurance', 'license'];

double _sidePadding(double screenWidth) =>
    math.max(AppSpacing.screen, (screenWidth - _maxContentWidth) / 2);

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

/// Lower number = shown first.
int _rank(RenewalStatus s) => switch (s) {
      RenewalStatus.overdue => 0,
      RenewalStatus.dueSoon => 1,
      RenewalStatus.ok => 2,
    };

({Color bg, Color fg, String label}) _styleFor(
  ThemeData theme,
  RenewalStatus status,
) {
  final isDark = theme.brightness == Brightness.dark;
  switch (status) {
    case RenewalStatus.overdue:
      return (
        bg: isDark ? AppTokens.overdueBgDark : AppTokens.overdueBgLight,
        fg: isDark ? AppTokens.overdueDark : AppTokens.overdueLight,
        label: 'Overdue',
      );
    case RenewalStatus.dueSoon:
      return (
        bg: isDark ? AppTokens.dueSoonBgDark : AppTokens.dueSoonBgLight,
        fg: isDark ? AppTokens.dueSoonDark : AppTokens.dueSoonLight,
        label: 'Due soon',
      );
    case RenewalStatus.ok:
      return (
        bg: isDark ? AppTokens.okBgDark : AppTokens.okBgLight,
        fg: isDark ? AppTokens.okDark : AppTokens.okLight,
        label: 'OK',
      );
  }
}

class RenewalsScreen extends StatefulWidget {
  const RenewalsScreen({super.key});

  @override
  State<RenewalsScreen> createState() => _RenewalsScreenState();
}

class _RenewalsScreenState extends State<RenewalsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<RenewalProvider>().loadRenewals();
    });
  }

  Future<void> _reload() => context.read<RenewalProvider>().loadRenewals();

  void _say(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // ---------------------------------------------------------------
  // Add / edit (bottom sheet)
  // ---------------------------------------------------------------
  Future<void> _openSheet({Renewal? renewal}) async {
    final bikeProvider = context.read<MotorcycleProvider>();
    // Active AND archived bikes, so an old renewal still finds its bike.
    final bikes = [...bikeProvider.activeBikes, ...bikeProvider.archivedBikes];

    final result = await showModalBottomSheet<_SheetResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _RenewalSheet(renewal: renewal, bikes: bikes),
    );
    if (result == null || !mounted) return;

    if (result.delete) {
      await _delete(renewal!);
      return;
    }

    final provider = context.read<RenewalProvider>();
    final ok = renewal == null
        ? await provider.addRenewal(
            renewalType: result.type,
            motorcycleId: result.bikeId,
            dueDate: result.dueDate!,
          )
        : await provider.updateRenewal(
            id: renewal.id,
            renewalType: result.type,
            motorcycleId: result.bikeId,
            dueDate: result.dueDate!,
          );

    if (!mounted) return;
    _say(ok
        ? (renewal == null ? 'Renewal added.' : 'Renewal updated.')
        : (provider.errorMessage ?? 'Could not save the renewal.'));
  }

  // ---------------------------------------------------------------
  // Delete (confirmation first)
  // ---------------------------------------------------------------
  Future<void> _delete(Renewal renewal) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this renewal?'),
        content: Text(
          '${_typeLabel(renewal.renewalType)} due '
          '${_shortDate(renewal.dueDate)} will be removed.',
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

    final provider = context.read<RenewalProvider>();
    final ok = await provider.deleteRenewal(renewal.id);
    if (!mounted) return;
    _say(ok
        ? 'Renewal deleted.'
        : (provider.errorMessage ?? 'Could not delete the renewal.'));
  }

  // ---------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RenewalProvider>();
    final bikeProvider = context.watch<MotorcycleProvider>();
    final theme = Theme.of(context);
    final side = _sidePadding(MediaQuery.sizeOf(context).width);

    final bikeNames = {
      for (final b in [...bikeProvider.activeBikes, ...bikeProvider.archivedBikes])
        b.id: b.nickname,
    };

    // Most urgent first, then the nearest due date.
    final items = provider.renewals.toList()
      ..sort((a, b) {
        final byStatus = _rank(provider.getStatus(a))
            .compareTo(_rank(provider.getStatus(b)));
        return byStatus != 0 ? byStatus : a.dueDate.compareTo(b.dueDate);
      });

    final counts = <RenewalStatus, int>{};
    for (final r in items) {
      final s = provider.getStatus(r);
      counts[s] = (counts[s] ?? 0) + 1;
    }

    final showSpinner = provider.isLoading && items.isEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Renewal dates')),
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 3,
              child: (provider.isLoading && items.isNotEmpty)
                  ? const LinearProgressIndicator(minHeight: 3)
                  : null,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _reload,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(side, AppSpacing.md, side, 96),
                  children: [
                    if (provider.errorMessage != null) ...[
                      _ErrorBanner(
                        message: provider.errorMessage!,
                        onRetry: _reload,
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    if (showSpinner)
                      const Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (items.isEmpty)
                      _EmptyState(onAdd: () => _openSheet())
                    else ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final s in RenewalStatus.values)
                            if ((counts[s] ?? 0) > 0)
                              _SummaryChip(status: s, count: counts[s]!),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      for (final r in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: Dismissible(
                            key: ValueKey(r.id),
                            direction: DismissDirection.endToStart,
                            background: const _DeleteBackground(),
                            // Delete inside confirmDismiss and return false:
                            // the list rebuilds from the provider, so the
                            // Dismissible never removes the card itself.
                            confirmDismiss: (_) async {
                              await _delete(r);
                              return false;
                            },
                            child: _RenewalCard(
                              renewal: r,
                              status: provider.getStatus(r),
                              bikeName: r.motorcycleId == null
                                  ? null
                                  : bikeNames[r.motorcycleId],
                              onTap: () => _openSheet(renewal: r),
                            ),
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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openSheet(),
        icon: const Icon(Icons.add),
        label: const Text('Add renewal'),
      ),
    );
  }
}

// -------------------------------------------------------------------
// Pieces
// -------------------------------------------------------------------

class _RenewalCard extends StatelessWidget {
  const _RenewalCard({
    required this.renewal,
    required this.status,
    required this.bikeName,
    required this.onTap,
  });

  final Renewal renewal;
  final RenewalStatus status;
  final String? bikeName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final style = _styleFor(theme, status);
    final days = _daysLeft(renewal.dueDate);
    final urgent = status != RenewalStatus.ok;

    final subtitle = [
      if (bikeName != null) bikeName!,
      _shortDate(renewal.dueDate),
    ].join(' · ');

    return Card(
      margin: EdgeInsets.zero,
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
                child: Icon(
                  _typeIcon(renewal.renewalType),
                  size: 22,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _typeLabel(renewal.renewalType),
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 4),
                    Text(
                      _relative(days),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: urgent ? style.fg : null,
                        fontWeight: urgent ? FontWeight.w600 : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({required this.status, required this.count});

  final RenewalStatus status;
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
  const _EmptyState({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Column(
        children: [
          Icon(Icons.event_repeat_outlined,
              size: 64, color: theme.colorScheme.outline),
          const SizedBox(height: AppSpacing.md),
          Text('No renewals yet', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Add your registration, insurance, or license to get a reminder before it is due.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton.tonal(
            onPressed: onAdd,
            child: const Text('Add renewal'),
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

// -------------------------------------------------------------------
// Add / edit sheet
// -------------------------------------------------------------------

/// What the sheet returns: new values, or a request to delete.
class _SheetResult {
  const _SheetResult.save(this.type, this.bikeId, this.dueDate) : delete = false;
  const _SheetResult.delete()
      : type = '',
        bikeId = null,
        dueDate = null,
        delete = true;

  final String type;
  final String? bikeId;
  final DateTime? dueDate;
  final bool delete;
}

class _RenewalSheet extends StatefulWidget {
  const _RenewalSheet({required this.renewal, required this.bikes});

  final Renewal? renewal;
  final List<Motorcycle> bikes;

  @override
  State<_RenewalSheet> createState() => _RenewalSheetState();
}

class _RenewalSheetState extends State<_RenewalSheet> {
  final _formKey = GlobalKey<FormState>();
  late String _type;
  String? _bikeId;
  late DateTime _date;

  bool get _isEditing => widget.renewal != null;

  @override
  void initState() {
    super.initState();
    final r = widget.renewal;
    _type = (r != null && _types.contains(r.renewalType))
        ? r.renewalType
        : 'registration';
    _date = r?.dueDate ?? DateTime.now().add(const Duration(days: 30));

    final ids = widget.bikes.map((b) => b.id).toSet();
    if (r?.motorcycleId != null && ids.contains(r!.motorcycleId)) {
      _bikeId = r.motorcycleId;
    } else if (_type != 'license') {
      // Start with the first bike that is not archived, if any.
      final open = widget.bikes.where((b) => !b.isArchived).toList();
      _bikeId = open.isNotEmpty ? open.first.id : null;
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _SheetResult.save(
        _type,
        _type == 'license' ? null : _bikeId,
        _dayOnly(_date),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final needsBike = _type != 'license';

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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isEditing ? 'Edit renewal' : 'Add renewal',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),

              // --- Type ---
              DropdownButtonFormField<String>(
                initialValue: _type,
                isExpanded: true,
                items: [
                  for (final t in _types)
                    DropdownMenuItem(value: t, child: Text(_typeLabel(t))),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _type = v;
                    if (v == 'license') {
                      _bikeId = null;
                    } else if (_bikeId == null) {
                      final open =
                          widget.bikes.where((b) => !b.isArchived).toList();
                      _bikeId = open.isNotEmpty ? open.first.id : null;
                    }
                  });
                },
                decoration: InputDecoration(
                  labelText: 'Type',
                  prefixIcon: Icon(_typeIcon(_type)),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // --- Motorcycle (not for a driver's license) ---
              if (needsBike) ...[
                if (widget.bikes.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Text(
                      'Add a motorcycle first to track a registration or '
                      'insurance renewal.',
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: scheme.error),
                    ),
                  )
                else ...[
                  DropdownButtonFormField<String>(
                    key: ValueKey(_type),
                    initialValue: _bikeId,
                    isExpanded: true,
                    items: [
                      for (final b in widget.bikes)
                        DropdownMenuItem(
                          value: b.id,
                          child: Text(
                            b.isArchived ? '${b.nickname} (archived)' : b.nickname,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _bikeId = v),
                    decoration: const InputDecoration(
                      labelText: 'Motorcycle',
                      prefixIcon: Icon(Icons.two_wheeler),
                    ),
                    validator: (v) =>
                        v == null ? 'Please choose a motorcycle.' : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
              ],

              // --- Due date ---
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _pickDate,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Due date',
                    prefixIcon: Icon(Icons.event_outlined),
                    suffixIcon: Icon(Icons.arrow_drop_down),
                  ),
                  child: Text(_shortDate(_date)),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              Row(
                children: [
                  if (_isEditing)
                    TextButton.icon(
                      onPressed: () => Navigator.pop(
                        context,
                        const _SheetResult.delete(),
                      ),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete'),
                      style:
                          TextButton.styleFrom(foregroundColor: scheme.error),
                    ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  // The FilledButton theme sets a full-width minimum (infinite
                  // min width). A Row lays out non-flex children with
                  // unbounded main-axis constraints, which conflicts with
                  // that and throws "BoxConstraints forces an infinite
                  // width". Relax the minimum width for this inline button.
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 44),
                    ),
                    onPressed: _save,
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