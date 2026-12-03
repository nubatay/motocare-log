import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/validators.dart';
import '../../motorcycles/data/motorcycle_repository.dart';
import '../../motorcycles/providers/motorcycle_provider.dart';
import '../../odometer/providers/odometer_provider.dart';
import '../domain/service_calculator.dart';
import '../providers/service_provider.dart';
import '../data/service_repository.dart';

class LogServiceScreen extends StatefulWidget {
  final Motorcycle bike;
  const LogServiceScreen({super.key, required this.bike});

  @override
  State<LogServiceScreen> createState() => _LogServiceScreenState();
}

class _LogServiceScreenState extends State<LogServiceScreen> {
  final _formKey = GlobalKey<FormState>();
  ServiceType? _selectedType;
  late TextEditingController _odoController;
  late TextEditingController _costController;
  late TextEditingController _notesController;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    final odoEstimate = context.read<OdometerProvider>().estimate?.estimatedKm ?? widget.bike.currentOdometer;
    _odoController = TextEditingController(text: odoEstimate.toString());
    _costController = TextEditingController();
    _notesController = TextEditingController();

    // Auto-select first overdue service, or the first one in the list
    final overviews = context.read<ServiceProvider>().overviews;
    if (overviews.isNotEmpty) {
      final overdue = overviews.where((o) => o.status.status == ServiceStatus.overdue);
      _selectedType = overdue.isNotEmpty ? overdue.first.type : overviews.first.type;
    }
  }

  @override
  void dispose() {
    _odoController.dispose();
    _costController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _selectedType == null) return;

    final odo = int.parse(_odoController.text);
    final cost = _costController.text.trim().isEmpty ? 0.0 : double.parse(_costController.text);
    final notes = _notesController.text.trim().isEmpty ? null : _notesController.text.trim();
    final estOdo = context.read<OdometerProvider>().estimate?.estimatedKm ?? widget.bike.currentOdometer;

    final success = await context.read<ServiceProvider>().addRecord(
          motorcycleId: widget.bike.id,
          serviceTypeId: _selectedType!.id,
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
    
    return Scaffold(
      appBar: AppBar(title: const Text('Log service')), 
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.screen),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // --- Service Type ---
                    DropdownButtonFormField<ServiceType>(
                      initialValue: _selectedType,
                      items: provider.overviews.map((o) => DropdownMenuItem(value: o.type, child: Text(o.type.name))).toList(),
                      onChanged: (val) => setState(() => _selectedType = val),
                      decoration: const InputDecoration(
                        labelText: 'Service type',
                        hintText: 'Oil change',
                      ),
                      validator: (val) => val == null ? 'Required' : null,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    
                    // --- Date ---
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate,
                          firstDate: DateTime(1900),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) setState(() => _selectedDate = picked);
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Date',
                          hintText: 'Nov 14, 2026',
                        ),
                        child: Text(_shortDate(_selectedDate)),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // --- Odometer ---
                    TextFormField(
                      controller: _odoController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Odometer (km)',
                        hintText: '12500',
                        helperText: latest != null ? 'Your last reading was ${latest.valueKm} km.' : null,
                      ),
                      validator: Validators.odometer,
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // --- Cost ---
                    TextFormField(
                      controller: _costController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Cost (PHP)',
                        hintText: '350.00',
                      ),
                      validator: Validators.cost,
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // --- Notes ---
                    TextFormField(
                      controller: _notesController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Notes (optional)',
                        hintText: 'Used synthetic oil',
                      ),
                      validator: Validators.notes,
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // --- Helper Text ---
                    Text(
                      'Saving also records your odometer reading and updates your reminders.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),

                    // --- Save Button ---
                    FilledButton(
                      onPressed: provider.isLoading ? null : _save,
                      child: const Text('Save service'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  String _shortDate(DateTime d) {
    const months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }
}