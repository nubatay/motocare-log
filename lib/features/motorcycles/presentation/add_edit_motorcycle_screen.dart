import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/validators.dart';
import '../data/motorcycle_repository.dart';
import '../providers/motorcycle_provider.dart';

/// Widest the content may get on big screens (web, tablets).
const double _maxContentWidth = 560;

/// When true, the odometer cannot be typed over in edit mode. The rider
/// changes it with "Update odometer", which keeps the readings consistent.
const bool _lockOdometerWhenEditing = true;

double _sidePadding(double screenWidth) =>
    math.max(AppSpacing.screen, (screenWidth - _maxContentWidth) / 2);

/// Allows only text that matches [pattern] as a whole, so a wrong key press
/// is simply ignored. This is convenience only; the validators and the
/// database remain the real checks.
TextInputFormatter _onlyMatching(RegExp pattern) =>
    TextInputFormatter.withFunction(
      (oldValue, newValue) =>
          pattern.hasMatch(newValue.text) ? newValue : oldValue,
    );

class AddEditMotorcycleScreen extends StatefulWidget {
  final Motorcycle? bike;

  const AddEditMotorcycleScreen({super.key, this.bike});

  @override
  State<AddEditMotorcycleScreen> createState() =>
      _AddEditMotorcycleScreenState();
}

class _AddEditMotorcycleScreenState extends State<AddEditMotorcycleScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nicknameController;
  late final TextEditingController _modelController;
  late final TextEditingController _yearController;
  late final TextEditingController _odometerController;
  late final TextEditingController _dailyDistanceController;

  /// What the fields contained when the screen opened, to detect edits.
  late final List<String> _initial;

  /// True while any save, archive, or delete is running.
  bool _busy = false;

  /// The provider's error is shared across screens. We only show it after
  /// an action started on THIS screen, so an old error never appears here.
  bool _showError = false;

  bool get _isEditing => widget.bike != null;
  bool get _odometerLocked => _isEditing && _lockOdometerWhenEditing;

  List<String> get _currentTexts => [
        _nicknameController.text,
        _modelController.text,
        _yearController.text,
        _odometerController.text,
        _dailyDistanceController.text,
      ];

  bool get _dirty {
    final now = _currentTexts;
    for (var i = 0; i < now.length; i++) {
      if (now[i] != _initial[i]) return true;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    final bike = widget.bike;
    _nicknameController = TextEditingController(text: bike?.nickname ?? '');
    _modelController = TextEditingController(text: bike?.model ?? '');
    _yearController =
        TextEditingController(text: bike?.year?.toString() ?? '');
    _odometerController =
        TextEditingController(text: bike?.currentOdometer.toString() ?? '');
    _dailyDistanceController = TextEditingController(
      text: bike != null && bike.dailyDistanceKm > 0
          ? bike.dailyDistanceKm.toString()
          : '',
    );
    _initial = _currentTexts;
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    _modelController.dispose();
    _yearController.dispose();
    _odometerController.dispose();
    _dailyDistanceController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------
  // Save
  // ---------------------------------------------------------------
  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    final provider = context.read<MotorcycleProvider>();
    final messenger = ScaffoldMessenger.of(context);

    // Trim BEFORE sending or parsing.
    final nickname = _nicknameController.text.trim();
    final model = _modelController.text.trim();
    final yearText = _yearController.text.trim();
    final year = yearText.isEmpty ? null : int.parse(yearText);
    final odometer = _odometerLocked
        ? widget.bike!.currentOdometer
        : int.parse(_odometerController.text.trim());
    final dailyText = _dailyDistanceController.text.trim();
    final dailyDistance = dailyText.isEmpty ? 0.0 : double.parse(dailyText);

    setState(() {
      _busy = true;
      _showError = true;
    });
    try {
      final success = _isEditing
          ? await provider.updateMotorcycle(
              id: widget.bike!.id,
              nickname: nickname,
              model: model,
              year: year,
              currentOdometer: odometer,
              dailyDistance: dailyDistance,
            )
          : await provider.addMotorcycle(
              nickname: nickname,
              model: model,
              year: year,
              currentOdometer: odometer,
              dailyDistance: dailyDistance,
            );

      if (success && mounted) {
        Navigator.of(context).pop();
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('$nickname saved.')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------------------------------------------------------------
  // Archive
  // ---------------------------------------------------------------
  Future<void> _archiveBike() async {
    final bike = widget.bike!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Archive this motorcycle?'),
        content: Text(
          bike.isActive
              ? 'This is your active motorcycle. It will be hidden from your '
                  'main list, and you will need to choose another active '
                  'motorcycle. Its service history is kept.'
              : 'It will be hidden from your main list. You can still see it '
                  'under Archived, and its service history is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final provider = context.read<MotorcycleProvider>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _showError = true;
    });
    try {
      final ok = await provider.archiveMotorcycle(bike.id);
      if (ok && mounted) {
        Navigator.of(context).pop();
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('${bike.nickname} archived.')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------------------------------------------------------------
  // Delete permanently
  // ---------------------------------------------------------------
  Future<void> _deleteBike() async {
    final bike = widget.bike!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => _ConfirmDeleteDialog(bikeName: bike.nickname),
    );
    if (confirmed != true || !mounted) return;

    final provider = context.read<MotorcycleProvider>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _showError = true;
    });
    try {
      final ok = await provider.deleteMotorcycle(bike.id);
      if (ok && mounted) {
        Navigator.of(context).pop();
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('${bike.nickname} deleted.')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('You have unsaved changes on this screen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard == true;
  }

  // ---------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MotorcycleProvider>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final side = _sidePadding(MediaQuery.sizeOf(context).width);
    final busy = _busy || provider.isLoading;
    final bike = widget.bike;

    return PopScope(
      // Back asks first when there are unsaved edits, and is blocked while
      // saving. Navigator.pop() in our own code bypasses this on purpose.
      canPop: !_dirty && !_busy,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _busy) return;
        final discard = await _confirmDiscard();
        if (discard && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEditing ? 'Edit motorcycle' : 'Add motorcycle'),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                      side, AppSpacing.md, side, AppSpacing.lg),
                  child: Form(
                    key: _formKey,
                    onChanged: () => setState(() {}), // refreshes _dirty
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // --- Error box ---
                        AnimatedSize(
                          duration: const Duration(milliseconds: 200),
                          alignment: Alignment.topCenter,
                          child: (_showError && provider.errorMessage != null)
                              ? Padding(
                                  padding: const EdgeInsets.only(
                                      bottom: AppSpacing.md),
                                  child: Semantics(
                                    liveRegion: true,
                                    child: _ErrorBox(
                                        message: provider.errorMessage!),
                                  ),
                                )
                              : const SizedBox(width: double.infinity),
                        ),

                        // --- Nickname ---
                        TextFormField(
                          controller: _nicknameController,
                          autofocus: !_isEditing,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(
                                Validators.nicknameMax),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Nickname',
                            hintText: 'e.g. Daily Rider',
                            prefixIcon: Icon(Icons.badge_outlined),
                          ),
                          validator: Validators.nickname,
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // --- Model ---
                        TextFormField(
                          controller: _modelController,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(
                                Validators.modelMax),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Model',
                            hintText: 'e.g. Honda Click',
                            prefixIcon: Icon(Icons.two_wheeler),
                          ),
                          validator: Validators.model,
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // --- Year ---
                        TextFormField(
                          controller: _yearController,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(4),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Year (optional)',
                            hintText: 'e.g. 2023',
                            prefixIcon: Icon(Icons.calendar_today_outlined),
                          ),
                          validator: Validators.year,
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // --- Current odometer ---
                        TextFormField(
                          controller: _odometerController,
                          readOnly: _odometerLocked,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(7),
                          ],
                          decoration: InputDecoration(
                            labelText: 'Current odometer (km)',
                            hintText: 'e.g. 12500',
                            prefixIcon: const Icon(Icons.speed_outlined),
                            suffixIcon: _odometerLocked
                                ? const Icon(Icons.lock_outline)
                                : null,
                            helperText: _odometerLocked
                                ? 'To change it, use Update odometer.'
                                : 'The number shown on your odometer now.',
                            helperMaxLines: 2,
                          ),
                          validator:
                              _odometerLocked ? null : Validators.odometer,
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // --- Daily distance ---
                        TextFormField(
                          controller: _dailyDistanceController,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          textInputAction: TextInputAction.done,
                          inputFormatters: [
                            _onlyMatching(RegExp(r'^\d{0,4}(\.\d?)?$')),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Daily distance (km, optional)',
                            hintText: 'e.g. 25',
                            prefixIcon: Icon(Icons.route_outlined),
                            helperText:
                                'Used to estimate mileage between readings.',
                            helperMaxLines: 2,
                          ),
                          validator: Validators.dailyDistance,
                          onFieldSubmitted: (_) {
                            if (!busy) _submit();
                          },
                        ),

                        // --- Manage section (edit mode only) ---
                        if (_isEditing) ...[
                          const SizedBox(height: AppSpacing.xl),
                          const Divider(),
                          const SizedBox(height: AppSpacing.md),
                          Text('Manage this motorcycle',
                              style: theme.textTheme.titleSmall),
                          const SizedBox(height: AppSpacing.sm),
                          if (bike!.isArchived)
                            Text(
                              'This motorcycle is archived. Its history is kept.',
                              style: theme.textTheme.bodySmall,
                            )
                          else
                            OutlinedButton.icon(
                              onPressed: busy ? null : _archiveBike,
                              icon: const Icon(Icons.archive_outlined),
                              label: const Text('Archive motorcycle'),
                            ),
                          const SizedBox(height: AppSpacing.sm),
                          OutlinedButton.icon(
                            onPressed: busy ? null : _deleteBike,
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Delete permanently'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: scheme.error,
                              side: BorderSide(
                                color: scheme.error.withValues(alpha: 0.6),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // --- Save button: pinned at the bottom ---
              Padding(
                padding: EdgeInsets.fromLTRB(side, 0, side, AppSpacing.md),
                child: FilledButton(
                  onPressed: busy ? null : _submit,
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
                      : Text(_isEditing ? 'Save changes' : 'Add motorcycle'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks the rider to type the nickname before a permanent delete.
class _ConfirmDeleteDialog extends StatefulWidget {
  const _ConfirmDeleteDialog({required this.bikeName});
  final String bikeName;

  @override
  State<_ConfirmDeleteDialog> createState() => _ConfirmDeleteDialogState();
}

class _ConfirmDeleteDialogState extends State<_ConfirmDeleteDialog> {
  final _controller = TextEditingController();

  bool get _matches =>
      _controller.text.trim().toLowerCase() ==
      widget.bikeName.trim().toLowerCase();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Delete permanently?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This permanently deletes "${widget.bikeName}" together with '
              'its odometer readings, service records, service intervals, '
              'and renewal dates. This cannot be undone.',
            ),
            const SizedBox(height: 16),
            const Text('Type the nickname to confirm:'),
            const SizedBox(height: 8),
            TextField(
              controller: _controller,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(hintText: widget.bikeName),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
            disabledBackgroundColor: scheme.onSurface.withValues(alpha: 0.12),
            disabledForegroundColor: scheme.onSurface.withValues(alpha: 0.38),
          ),
          onPressed: _matches ? () => Navigator.pop(context, true) : null,
          child: const Text('Delete forever'),
        ),
      ],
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