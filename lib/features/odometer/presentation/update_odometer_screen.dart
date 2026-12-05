import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/validators.dart';
import '../../motorcycles/data/motorcycle_repository.dart';
import '../../motorcycles/providers/motorcycle_provider.dart';
import '../providers/odometer_provider.dart';

/// Widest the content may get on big screens (web, tablets).
const double _maxContentWidth = 560;

/// A jump bigger than this (km since the last reading) asks for confirmation.
const int _bigJumpKm = 1000;

double _sidePadding(double screenWidth) =>
    math.max(AppSpacing.screen, (screenWidth - _maxContentWidth) / 2);

/// 12480 -> "12,480"
String _formatKm(int km) => km.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );

String _shortDate(DateTime d) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return '${months[d.month - 1]} ${d.day}, ${d.year}';
}

class UpdateOdometerScreen extends StatefulWidget {
  final Motorcycle bike;
  const UpdateOdometerScreen({super.key, required this.bike});

  @override
  State<UpdateOdometerScreen> createState() => _UpdateOdometerScreenState();
}

class _UpdateOdometerScreenState extends State<UpdateOdometerScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _valueController;
  late final TextEditingController _dailyDistanceController;
  DateTime _selectedDate = DateTime.now();

  /// True for the whole save flow. The provider's own isLoading flips off
  /// between our two calls, so we keep our own lock against double taps.
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _valueController = TextEditingController();
    _dailyDistanceController = TextEditingController(
      text: widget.bike.dailyDistanceKm > 0
          ? widget.bike.dailyDistanceKm.toString()
          : '',
    );
  }

  @override
  void dispose() {
    _valueController.dispose();
    _dailyDistanceController.dispose();
    super.dispose();
  }

  /// The earliest selectable date is the day of the last real reading,
  /// so a newer reading can never be dated before an older one.
  Future<void> _pickDate(DateTime? latestDate) async {
    final now = DateTime.now();
    var first = DateTime(1900);
    if (latestDate != null) {
      final day = DateTime(latestDate.year, latestDate.month, latestDate.day);
      if (!day.isAfter(now)) first = day;
    }
    var initial = _selectedDate;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(now)) initial = now;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: now,
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    final provider = context.read<OdometerProvider>();
    final motorcycleProvider = context.read<MotorcycleProvider>();
    final latest = provider.latestReading;

    // Trim BEFORE parsing. The validators trim, so "12100 " is accepted,
    // and parsing the untrimmed text would crash.
    final value = int.parse(_valueController.text.trim());
    final dailyText = _dailyDistanceController.text.trim();
    final dailyDistance = dailyText.isEmpty ? 0.0 : double.parse(dailyText);

    // Large jump check.
    if (latest != null) {
      final jump = value - latest.valueKm;
      if (jump > _bigJumpKm) {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Large jump'),
            content: Text(
              'This is ${_formatKm(jump)} km more than your last reading on '
              '${_shortDate(latest.readingDate)}. Is that correct?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Check again'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Yes, save it'),
              ),
            ],
          ),
        );
        if (confirm != true) return;
      }
    }

    if (!mounted) return;
    setState(() => _saving = true);
    try {
      // Save the daily distance first, if it changed.
      if (dailyDistance != widget.bike.dailyDistanceKm) {
        final ok = await provider.updateDailyDistance(
          motorcycleId: widget.bike.id,
          km: dailyDistance,
          currentOdometerFallback: widget.bike.currentOdometer,
        );
        // On failure the provider already holds the message, which the
        // error box shows. Stop here instead of saving half of the change.
        if (!ok) return;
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
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OdometerProvider>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final latest = provider.latestReading;
    final estimated =
        provider.estimate?.estimatedKm ?? widget.bike.currentOdometer;
    final side = _sidePadding(MediaQuery.sizeOf(context).width);
    final busy = _saving || provider.isLoading;

    // Offer the suggestion only when it is a sensible value.
    final suggestion = provider.suggestDailyDistance();
    final suggestionText = (suggestion != null &&
            suggestion > 0 &&
            suggestion <= Validators.dailyDistanceMax)
        ? suggestion.toStringAsFixed(1)
        : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Update odometer')),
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
                      _EstimateCard(
                        estimatedKm: estimated,
                        lastKm: latest?.valueKm,
                        lastDate: latest?.readingDate,
                      ),
                      const SizedBox(height: AppSpacing.lg),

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

                      // --- New reading ---
                      TextFormField(
                        controller: _valueController,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'New reading (km)',
                          hintText: '12500',
                          prefixIcon: const Icon(Icons.speed_outlined),
                          helperText: latest != null
                              ? 'Must be ${_formatKm(latest.valueKm)} km or '
                                  'more. That was your last reading.'
                              : 'Enter the number shown on your odometer.',
                          helperMaxLines: 2,
                        ),
                        validator: (value) {
                          final baseError = Validators.odometer(value);
                          if (baseError != null) return baseError;

                          // Trim here too: the validator above accepts
                          // spaces, and int.parse would crash on them.
                          if (latest != null &&
                              int.parse(value!.trim()) < latest.valueKm) {
                            return 'Must be ${_formatKm(latest.valueKm)} km '
                                'or more.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // --- Date ---
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _pickDate(latest?.readingDate),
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

                      // --- Daily distance ---
                      TextFormField(
                        controller: _dailyDistanceController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Average daily distance (km)',
                          hintText: '25',
                          prefixIcon: Icon(Icons.route_outlined),
                          helperText:
                              'Optional. Used to estimate mileage between readings.',
                          helperMaxLines: 2,
                        ),
                        validator: Validators.dailyDistance,
                      ),

                      // Suggestion chip, hidden once the field matches it.
                      if (suggestionText != null)
                        ListenableBuilder(
                          listenable: _dailyDistanceController,
                          builder: (context, _) {
                            if (_dailyDistanceController.text.trim() ==
                                suggestionText) {
                              return const SizedBox.shrink();
                            }
                            return Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: ActionChip(
                                  avatar: const Icon(Icons.auto_awesome,
                                      size: 18),
                                  label: Text(
                                    'Use $suggestionText km/day from recent '
                                    'readings',
                                  ),
                                  onPressed: () => _dailyDistanceController
                                      .text = suggestionText,
                                ),
                              ),
                            );
                          },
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
                onPressed: busy ? null : _save,
                child: busy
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
                    : const Text('Save reading'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Top card: the estimated mileage and the last real reading.
class _EstimateCard extends StatelessWidget {
  const _EstimateCard({
    required this.estimatedKm,
    required this.lastKm,
    required this.lastDate,
  });

  final int estimatedKm;
  final int? lastKm;
  final DateTime? lastDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasReading = lastKm != null && lastDate != null;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.speed_outlined, size: 18, color: scheme.primary),
              const SizedBox(width: 8),
              Text(
                'Estimated now',
                style: theme.textTheme.titleSmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${_formatKm(estimatedKm)} km',
            style: GoogleFonts.spaceGrotesk(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hasReading
                ? 'Last real reading: ${_formatKm(lastKm!)} km on '
                    '${_shortDate(lastDate!)}'
                : 'No real reading yet. This will be your first one.',
            style: theme.textTheme.bodyMedium,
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