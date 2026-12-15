// lib/features/suggestions/providers/alerts_provider.dart
//
// Connects the SuggestionEngine and NotificationPlanner to the phone.
// It keeps the current plan (for the "Upcoming alerts" preview) and, when
// the rider has turned phone reminders on, schedules it.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../motorcycles/data/motorcycle_repository.dart';
import '../../services/providers/service_provider.dart';
import '../data/notification_service.dart';
import '../domain/notification_planner.dart';
import '../domain/suggestion_engine.dart';

class AlertsProvider extends ChangeNotifier {
  AlertsProvider({
    required this.notifications,
    required this.userId,
    this.showDetails = true,
  }) {
    _loadEnabled();
  }

  final NotificationService notifications;

  /// The signed-in rider. The "phone reminders" choice is saved per rider.
  final String? userId;

  /// False = lock-screen text without the service or motorcycle names.
  final bool showDetails;

  // ---------------------------------------------------------------
  // State
  // ---------------------------------------------------------------
  bool _enabled = false;
  bool _permissionDenied = false;
  List<PlannedNotification> _plan = const [];
  String _signature = '';

  // Scheduling queue: only the newest waiting plan is kept.
  List<PlannedNotification>? _pendingPlan;
  bool _running = false;
  bool _disposed = false;

  // ---------------------------------------------------------------
  // Getters
  // ---------------------------------------------------------------

  /// Scheduled notifications exist only on Android and iOS.
  bool get isSupported => notifications.isSupported;

  /// True when the rider turned phone reminders on (and allowed them).
  bool get enabled => _enabled;

  /// True when the rider said no in the system permission dialog.
  bool get permissionDenied => _permissionDenied;

  /// What would be sent, earliest first. Used by the preview list.
  List<PlannedNotification> get plan => List.unmodifiable(_plan);

  String get _prefKey => 'phoneReminders:${userId ?? 'none'}';

  // ---------------------------------------------------------------
  // Called by the Dashboard whenever its data is fresh
  // ---------------------------------------------------------------

  /// Rebuilds the plan from the current data. Cheap to call often: nothing
  /// happens unless the plan actually changed.
  void sync({
    required Motorcycle bike,
    required int estimatedKm,
    required List<ServiceOverview> overviews,
  }) {
    if (_disposed) return;

    final suggestions = SuggestionEngine.build(
      services: [
        for (final o in overviews)
          ServiceDueInfo(serviceName: o.type.name, status: o.status),
      ],
      estimatedKm: estimatedKm,
      dailyDistanceKm: bike.dailyDistanceKm,
    );

    final plan = NotificationPlanner.plan(
      suggestions: suggestions,
      bikeId: bike.id,
      bikeName: bike.nickname,
      showDetails: showDetails,
    );

    final signature = _signatureOf(plan);
    if (signature == _signature) return; // nothing changed

    _signature = signature;
    _plan = plan;
    if (kDebugMode) {
      debugPrint('Alerts: ${plan.length} notification(s) planned '
          '(${_enabled ? 'phone reminders ON' : 'preview only'}).');
    }
    notifyListeners();

    if (_enabled) _enqueue(plan);
  }

  /// Called when there is no active motorcycle: nothing to remind about.
  void clear() {
    if (_disposed) return;
    if (_signature.isEmpty && _plan.isEmpty) return;
    _signature = '';
    _plan = const [];
    _pendingPlan = null;
    notifyListeners();
    unawaited(notifications.cancelAll());
  }

  // ---------------------------------------------------------------
  // The rider's switch
  // ---------------------------------------------------------------

  /// Turns phone reminders on or off. Turning on asks the system for
  /// permission. Returns whether the switch is now in the requested state.
  Future<bool> setEnabled(bool value) async {
    if (_disposed || !isSupported) return false;

    if (value) {
      final allowed = await notifications.hasPermission(ask: true);
      if (_disposed) return false;
      if (!allowed) {
        _permissionDenied = true;
        _enabled = false;
        notifyListeners();
        return false;
      }
      _permissionDenied = false;
    }

    _enabled = value;
    notifyListeners();
    await _savePreference(value);

    if (value) {
      _enqueue(_plan);
    } else {
      _pendingPlan = null;
      await notifications.cancelAll();
    }
    return true;
  }

  // ---------------------------------------------------------------
  // Internals
  // ---------------------------------------------------------------

  Future<void> _loadEnabled() async {
    if (!notifications.isSupported) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!(prefs.getBool(_prefKey) ?? false) || _disposed) return;

      // The rider may have turned notifications off in the phone settings.
      final allowed = await notifications.hasPermission();
      if (_disposed) return;
      if (!allowed) {
        _permissionDenied = true;
        notifyListeners();
        return;
      }
      _enabled = true;
      notifyListeners();
      if (_plan.isNotEmpty) _enqueue(_plan);
    } catch (e) {
      debugPrint('Alerts: could not load the saved choice ($e)');
    }
  }

  Future<void> _savePreference(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, value);
    } catch (_) {
      // Not saved. The choice still works until the app is closed.
    }
  }

  /// Schedules [plan]. If another run is in progress, this plan waits and
  /// replaces any older waiting plan.
  Future<void> _enqueue(List<PlannedNotification> plan) async {
    _pendingPlan = plan;
    if (_running) return;
    _running = true;
    try {
      while (_pendingPlan != null && !_disposed) {
        final next = _pendingPlan!;
        _pendingPlan = null;
        await notifications.schedulePlan(next);
      }
    } finally {
      _running = false;
      // Logged out while a run was in progress: remove what it scheduled.
      if (_disposed) await notifications.cancelAll();
    }
  }

  String _signatureOf(List<PlannedNotification> plan) => plan
      .map((n) =>
          '${n.id}|${n.scheduledAt.millisecondsSinceEpoch}|${n.title}|${n.body}')
      .join(';');

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    // The rider logged out (or the app is closing). Remove their alerts so
    // the next person on this phone never receives them.
    if (!_running) unawaited(notifications.cancelAll());
    super.dispose();
  }
}