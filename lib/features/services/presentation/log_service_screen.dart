import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/validators.dart';
import '../../motorcycles/data/motorcycle_repository.dart';
import '../../motorcycles/providers/motorcycle_provider.dart';
import '../../odometer/providers/odometer_provider.dart';
import '../domain/service_calculator.dart';
import '../providers/service_provider.dart';

/// Widest the content may get on big screens (web, tablets).
const double _maxContentWidth = 560;

double _sidePadding(double screenWidth) =>
    math.max(AppSpacing.screen, (screenWidth - _maxContentWidth) / 2);

/// 12480 -> "12,480"
String _formatKm(int km) => km.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );

class LogServiceScreen extends StatefulWidget {
  final Motorcycle bike;
  const LogServiceScreen({super.key, required this.bike});

  @override
  State<LogServiceScreen> createState() => _LogServiceScreenState();
}

class _LogServiceScreenState extends State<LogServiceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _odoFocus = FocusNode();
  late final TextEditingController _odoController;
  late final TextEditingController _costController;
  late final TextEditingController _notesController;

  /// We keep the id (a String), not the ServiceType object. The list is
  /// rebuilt every time data loads, and new objects would not match an
  /// old selection.
  String? _selectedTypeId;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    final estimate = context.read<OdometerProvider>().estimate?.estimatedKm ??
        widget.bike.currentOdometer;
    _odoController = TextEditingController(text: estimate.toString());
    _costController = TextEditingController();
    _notesController = TextEditingController();

    // Tapping the odometer field selects the estimate, so typing replaces it.
    _odoFocus.addListener(() {
      if (_odoFocus.hasFocus) {
        _odoController.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _odoController.text.length,
        );
      }
    });

    // Start with the first overdue service, or the first one in the list.
    final overviews = context.read<ServiceProvider>().overviews;
    if (overviews.isNotEmpty) {
      final overdue =
          overviews.where((o) => o.status.status == ServiceStatus.overdue);
      _selectedTypeId =
          (overdue.isNotEmpty ? overdue.first : overviews.first).type.id;
    }
  }

  @override
  void dispose() {
    _odoFocus.dispose();
    _odoController.dispose();
    _costController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _selectedTypeId == null) return;
    FocusScope.of(context).unfocus();

    // Trim BEFORE parsing. The validators trim, so "12500 " is accepted,
    // and parsing the untrimmed text would crash.
    final odo = int.parse(_odoController.text.trim());
    final costText = _costController.text.trim();
    final cost = costText.isEmpty ? 0.0 : double.parse(costText);
    final notesText = _notesController.text.trim();
    final notes = notesText.isEmpty ? null : notesText;
    final estOdo = context.read<OdometerProvider>().estimate?.estimatedKm ??
        widget.bike.currentOdometer;

    final success = await context.read<ServiceProvider>().addRecord(
          motorcycleId: widget.bike.id,
          serviceTypeId: _selectedTypeId!,
          odometerKm: odo,
          serviceDate: _selectedDate,
          cost: cost,
          notes: notes,
          estimatedOdometer: estOdo,
        );

    if (success && mounted) {
      context.read<MotorcycleProvider>().loadMotorcycles();
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ServiceProvider>();
    final odoProvider = context.watch<OdometerProvider>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final latest = odoProvider.latestReading;
    final side = _sidePadding(MediaQuery.sizeOf(context).width);
    final noTypes = provider.overviews.isEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Log service')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                    side, AppSpacing.md, side, AppSpacing.lg),
                child: Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _BikeBanner(name: widget.bike.nickname),
                      const SizedBox(height: AppSpacing.md),

                      // --- Error box ---
                      AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        alignment: Alignment.topCenter,
                        child: provider.errorMessage == null
                            ? const SizedBox(width: double.infinity)
                            : Padding(
                                padding: const EdgeInsets.only(
                                    bottom: AppSpacing.md),
                                child: Semantics(
                                  liveRegion: true,
                                  child: _ErrorBox(
                                      message: provider.errorMessage!),
                                ),
                              ),
                      ),

                      // --- Service type ---
                      if (noTypes)
                        Text(
                          'Service types are not loaded yet. Go back, pull '
                          'down to refresh the Dashboard, and try again.',
                          style: theme.textTheme.bodyMedium,
                        )
                      else
                        DropdownButtonFormField<String>(
                          initialValue: _selectedTypeId,
                          isExpanded: true,
                          items: provider.overviews
                              .map((o) => DropdownMenuItem(
                                    value: o.type.id,
                                    child: Text(o.type.name),
                                  ))
                              .toList(),
                          onChanged: (v) => setState(() => _selectedTypeId = v),
                          decoration: const InputDecoration(
                            labelText: 'Service type',
                            prefixIcon: Icon(Icons.build_outlined),
                          ),
                          validator: (v) =>
                              v == null ? 'Please choose a service type.' : null,
                        ),
                      const SizedBox(height: AppSpacing.md),

                      // --- Date ---
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: _pickDate,
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Date',
                            prefixIcon: Icon(Icons.event_outlined),
                            suffixIcon: Icon(Icons.arrow_drop_down),
                          ),
                          child: Text(_shortDate(_selectedDate)),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // --- Odometer ---
                      TextFormField(
                        controller: _odoController,
                        focusNode: _odoFocus,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Odometer (km)',
                          hintText: '12500',
                          prefixIcon: const Icon(Icons.speed_outlined),
                          helperText: latest != null
                              ? 'Last reading: ${_formatKm(latest.valueKm)} km. '
                                  'Replace the estimate with your odometer.'
                              : 'Replace the estimate with your odometer.',
                          helperMaxLines: 2,
                        ),
                        validator: Validators.odometer,
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // --- Cost ---
                      TextFormField(
                        controller: _costController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Cost (PHP)',
                          hintText: '350.00',
                          prefixIcon: Icon(Icons.payments_outlined),
                        ),
                        validator: Validators.cost,
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // --- Notes ---
                      TextFormField(
                        controller: _notesController,
                        maxLines: 2,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                          hintText: 'Used synthetic oil',
                          prefixIcon: Icon(Icons.notes_outlined),
                        ),
                        validator: Validators.notes,
                      ),
                      const SizedBox(height: AppSpacing.md),

                      Text(
                        'Saving also records your odometer reading and '
                        'updates your reminders.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // --- Save button: pinned at the bottom ---
            Padding(
              padding: EdgeInsets.fromLTRB(side, 0, side, AppSpacing.md),
              child: FilledButton(
                onPressed: (provider.isLoading || noTypes) ? null : _save,
                child: provider.isLoading
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation(scheme.onPrimary),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Text('Saving...'),
                        ],
                      )
                    : const Text('Save service'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _shortDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }
}

/// Shows which motorcycle the service will be saved for.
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
              'Logging for $name',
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

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: scheme.error, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}