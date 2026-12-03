import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/validators.dart';
import '../../motorcycles/data/motorcycle_repository.dart';
import '../../motorcycles/providers/motorcycle_provider.dart';
import '../providers/odometer_provider.dart';

class UpdateOdometerScreen extends StatefulWidget {
  final Motorcycle bike;
  const UpdateOdometerScreen({super.key, required this.bike});

  @override
  State<UpdateOdometerScreen> createState() => _UpdateOdometerScreenState();
}

class _UpdateOdometerScreenState extends State<UpdateOdometerScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _valueController;
  late TextEditingController _dailyDistanceController;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _valueController = TextEditingController();
    _dailyDistanceController = TextEditingController(
        text: widget.bike.dailyDistanceKm > 0
            ? widget.bike.dailyDistanceKm.toString()
            : '');
  }

  @override
  void dispose() {
    _valueController.dispose();
    _dailyDistanceController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final value = int.parse(_valueController.text);
    final dailyDistance = _dailyDistanceController.text.trim().isEmpty
        ? 0.0
        : double.parse(_dailyDistanceController.text.trim());

    final provider = context.read<OdometerProvider>();
    final motorcycleProvider = context.read<MotorcycleProvider>();
    final latestReading = provider.latestReading;

    // Unrealistic jump check
    if (latestReading != null) {
      final jump = value - latestReading.valueKm;
      if (jump > 1000) {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Unrealistic Jump'),
            content: Text('You entered a jump of $jump km. Is this correct?'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Cancel')),
              FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Yes, save it')),
            ],
          ),
        );
        if (confirm != true) return;
      }
    }

    if (!mounted) return;

    // Save daily distance if changed
        // Save daily distance if changed
    if (dailyDistance != widget.bike.dailyDistanceKm) {
      await provider.updateDailyDistance(
        motorcycleId: widget.bike.id,
        km: dailyDistance,
        currentOdometerFallback: widget.bike.currentOdometer,
      );
    }

    final success = await provider.addReading(
      motorcycleId: widget.bike.id,
      valueKm: value,
      date: _selectedDate,
      dailyDistanceKm: dailyDistance,
      currentOdometerFallback: widget.bike.currentOdometer,
    );

    if (success && mounted) {
      motorcycleProvider.loadMotorcycles(); 
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OdometerProvider>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final latest = provider.latestReading;
    final estimated = provider.estimate?.estimatedKm ?? widget.bike.currentOdometer;

    return Scaffold(
      appBar: AppBar(title: const Text('Update odometer')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // --- Top Info Section ---
              Text('Estimated now',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 4),
              Text(
                '$estimated km',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              if (latest != null)
                Text(
                  'Last real reading: ${latest.valueKm} km on '
                  '${_shortDate(latest.readingDate)}',
                  style: theme.textTheme.bodyMedium,
                ),
              const SizedBox(height: AppSpacing.xl),

              // --- New Reading ---
              TextFormField(
                controller: _valueController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'New reading (km)',
                  hintText: '12100',
                  helperText: latest != null
                      ? 'Must be ${latest.valueKm} km or more. That was your last reading.'
                      : null,
                ),
                validator: (value) {
                  final baseError = Validators.odometer(value);
                  if (baseError != null) return baseError;

                  if (latest != null && int.parse(value!) < latest.valueKm) {
                    return 'Must be ${latest.valueKm} km or more.';
                  }
                  return null;
                },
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

              // --- Daily Distance ---
              TextFormField(
                controller: _dailyDistanceController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Average daily distance (km)',
                  hintText: '25',
                  helperText: 'Optional. Used to estimate mileage between readings.',
                ),
                validator: Validators.dailyDistance,
              ),
              const SizedBox(height: AppSpacing.xl),

              // --- Save Button ---
              FilledButton(
                onPressed: provider.isLoading ? null : _save,
                child: provider.isLoading
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Save reading'),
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