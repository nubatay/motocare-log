// lib/features/suggestions/domain/suggestion_engine.dart
//
// Pure Dart. No UI, database, or notification code.
//
// Turns "how each service stands" into plain-language suggestions, and
// predicts the day the rider will reach each due mileage, using the
// estimated mileage and the rider's average daily distance.

import 'dart:math' as math;

import '../../services/domain/service_calculator.dart';

/// How urgent a suggestion is. The order matters: lower index = more urgent.
enum SuggestionUrgency { overdue, dueSoon, upcoming }

/// The input for one service: its name and the status the calculator found.
/// (Built from a ServiceOverview in a later step.)
class ServiceDueInfo {
  const ServiceDueInfo({required this.serviceName, required this.status});

  final String serviceName;
  final ServiceStatusResult status;
}

class Suggestion {
  const Suggestion({
    required this.serviceName,
    required this.urgency,
    required this.title,
    required this.message,
    required this.detail,
    this.kmRemaining,
    this.dueOn,
    this.notifyOn,
    this.dueOnIsPredicted = false,
  });

  final String serviceName;
  final SuggestionUrgency urgency;

  /// Short, for a notification title or a card heading.
  final String title;

  /// One or two sentences, for a card or a notification body.
  final String message;

  /// Only the second sentence, for example "About 100 km left, around Dec 22."
  final String detail;

  /// Kilometers left until the due mileage. Null when overdue, or when the
  /// service is only due by date.
  final int? kmRemaining;

  /// The expected due day: the earlier of the predicted day the due
  /// mileage is reached and the due date. Null when it cannot be known.
  final DateTime? dueOn;

  /// The day to send a heads-up (the day the "due soon" window starts).
  /// Null for overdue services, which are handled separately.
  final DateTime? notifyOn;

  /// True when [dueOn] was predicted from mileage and daily distance.
  final bool dueOnIsPredicted;
}

class SuggestionEngine {
  SuggestionEngine._();

  /// Services that will be due within this many days are shown as "upcoming".
  static const int upcomingWindowDays = 30;

  /// Builds the suggestions, most urgent first.
  ///
  /// [today] is only for tests; the app uses the real date.
  static List<Suggestion> build({
    required List<ServiceDueInfo> services,
    required int estimatedKm,
    required double dailyDistanceKm,
    DateTime? today,
    int upcomingDays = upcomingWindowDays,
  }) {
    final now = today ?? DateTime.now();
    final day = DateTime(now.year, now.month, now.day);

    // A missing, negative, or invalid daily distance means "unknown".
    final daily =
        (dailyDistanceKm.isFinite && dailyDistanceKm > 0) ? dailyDistanceKm : 0.0;

    final result = <Suggestion>[];
    for (final info in services) {
      final s = _forService(
        info: info,
        estimatedKm: estimatedKm,
        daily: daily,
        day: day,
        upcomingDays: upcomingDays,
      );
      if (s != null) result.add(s);
    }

    result.sort((a, b) {
      final byUrgency = a.urgency.index.compareTo(b.urgency.index);
      if (byUrgency != 0) return byUrgency;

      final ad = a.dueOn;
      final bd = b.dueOn;
      if (ad != null && bd != null) {
        final byDate = ad.compareTo(bd);
        if (byDate != 0) return byDate;
      } else if (ad != null) {
        return -1; // a has a date, b does not: a first
      } else if (bd != null) {
        return 1;
      }
      return a.serviceName.compareTo(b.serviceName);
    });

    return result;
  }

  // -----------------------------------------------------------------
  // One service
  // -----------------------------------------------------------------
  static Suggestion? _forService({
    required ServiceDueInfo info,
    required int estimatedKm,
    required double daily,
    required DateTime day,
    required int upcomingDays,
  }) {
    final st = info.status;
    final name = info.serviceName;
    final dueKm = st.dueKm;
    final dueDate = st.dueDate;

    // No record yet: the app does not guess. Nothing to suggest.
    if (st.status == ServiceStatus.noRecord) return null;
    // No due point at all (no interval set): nothing to suggest.
    if (dueKm == null && dueDate == null) return null;

    // ---------------- Overdue ----------------
    if (st.status == ServiceStatus.overdue) {
      final String detail;
      if (dueKm != null && estimatedKm >= dueKm) {
        detail = 'It was due at ${_km(dueKm)} km.';
      } else if (dueDate != null) {
        detail = 'It was due on ${_date(dueDate)}.';
      } else {
        detail = 'It is past its due point.';
      }
      return Suggestion(
        serviceName: name,
        urgency: SuggestionUrgency.overdue,
        title: '$name is overdue',
        message: '$name is overdue. $detail',
        detail: detail,
        dueOn: dueDate,
      );
    }

    // ---------------- Due soon or upcoming ----------------
    // Kilometers left, and the day that mileage is predicted to be reached.
    int? kmRemaining;
    DateTime? kmDate;
    if (dueKm != null) {
      kmRemaining = math.max(0, dueKm - estimatedKm);
      if (daily > 0) {
        kmDate = _addDays(day, (kmRemaining / daily).ceil());
      }
    }

    // The expected due day is whichever comes first: the predicted mileage
    // day or the due date.
    final predicted =
        kmDate != null && (dueDate == null || kmDate.isBefore(dueDate));
    final dueOn = predicted ? kmDate : dueDate;

    final isDueSoon = st.status == ServiceStatus.dueSoon;

    // Services that are not due soon only count as "upcoming" when the due
    // day is known and close.
    if (!isDueSoon) {
      if (dueOn == null) return null;
      if (_daysBetween(day, dueOn) > upcomingDays) return null;
    }

    // The day to send the heads-up.
    DateTime? notifyOn;
    if (isDueSoon) {
      notifyOn = day; // already inside the "due soon" window
    } else {
      final candidates = <DateTime>[];
      if (kmDate != null && kmRemaining != null) {
        final beforeSoonWindow = kmRemaining - dueSoonKm;
        candidates.add(beforeSoonWindow <= 0
            ? day
            : _addDays(day, (beforeSoonWindow / daily).ceil()));
      }
      if (dueDate != null) {
        candidates.add(_addDays(dueDate, -dueSoonDays));
      }
      if (candidates.isNotEmpty) {
        candidates.sort();
        final first = candidates.first;
        notifyOn = first.isBefore(day) ? day : first;
      }
    }

    final urgency =
        isDueSoon ? SuggestionUrgency.dueSoon : SuggestionUrgency.upcoming;
    final word = isDueSoon ? 'due soon' : 'coming up';
    final detail = _detail(
      kmRemaining: kmRemaining,
      dueOn: dueOn,
      predicted: predicted,
      day: day,
    );

    return Suggestion(
      serviceName: name,
      urgency: urgency,
      title: '$name $word',
      message: '$name is $word. $detail',
      detail: detail,
      kmRemaining: kmRemaining,
      dueOn: dueOn,
      notifyOn: notifyOn,
      dueOnIsPredicted: predicted,
    );
  }

  /// The second sentence: how much is left, and when.
  static String _detail({
    required int? kmRemaining,
    required DateTime? dueOn,
    required bool predicted,
    required DateTime day,
  }) {
    final distance = kmRemaining == null ? null : 'about ${_km(kmRemaining)} km';

    // Only a distance is known (no daily distance, no due date).
    if (dueOn == null) {
      return '${_cap(distance ?? 'No due point set')} left. '
          'Set your daily distance to see a date.';
    }

    // The due mileage is expected to be reached first.
    if (predicted) {
      return '${_cap('$distance left')}, around ${_date(dueOn)}.';
    }

    // The due date comes first.
    final when = '${_date(dueOn)} (${_inDays(_daysBetween(day, dueOn))})';
    if (distance == null) return 'Due on $when.';
    return 'Due on $when, or in $distance, whichever comes first.';
  }

  // -----------------------------------------------------------------
  // Small helpers
  // -----------------------------------------------------------------

  /// Adds days without the daylight-saving surprises of Duration math.
  static DateTime _addDays(DateTime d, int days) =>
      DateTime(d.year, d.month, d.day + days);

  /// Whole days from [a] to [b], comparing calendar days only.
  static int _daysBetween(DateTime a, DateTime b) =>
      DateTime.utc(b.year, b.month, b.day)
          .difference(DateTime.utc(a.year, a.month, a.day))
          .inDays;

  static String _inDays(int days) {
    if (days <= 0) return 'today';
    if (days == 1) return 'tomorrow';
    return 'in $days days';
  }

  /// 12480 -> "12,480"
  static String _km(int km) => km.toString().replaceAllMapped(
        RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (_) => ',',
      );

  static String _date(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }

  static String _cap(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}