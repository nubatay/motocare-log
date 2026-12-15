// lib/features/suggestions/domain/notification_planner.dart
//
// Pure Dart. Decides WHICH notifications to send and WHEN. It does not talk
// to the phone: that is the notification service's job (a later file).
// Because it is pure, it can be unit-tested and previewed on any platform.

import 'suggestion_engine.dart';

enum NotificationKind { headsUp, dueDay }

class PlannedNotification {
  const PlannedNotification({
    required this.id,
    required this.kind,
    required this.serviceName,
    required this.scheduledAt,
    required this.title,
    required this.body,
  });

  /// The same service, motorcycle, and kind always give the same id, so
  /// scheduling again replaces the old notification.
  final int id;
  final NotificationKind kind;
  final String serviceName;

  /// When to show it, in the phone's local time.
  final DateTime scheduledAt;
  final String title;
  final String body;
}

class NotificationPlanner {
  NotificationPlanner._();

  /// Notifications are sent at this hour (24-hour clock, local time).
  static const int sendHour = 9;

  /// Never plan more than this many. iPhones allow 64 pending
  /// notifications, and a rider does not need that many anyway.
  static const int maxNotifications = 20;

  /// The text on a lock screen when details are hidden.
  static const String _hiddenTitle = 'Service reminder';
  static const String _hiddenBody = 'Open MotoCare Log to see details.';

  /// Builds the list of notifications to schedule, earliest first.
  ///
  /// [showDetails] false hides the service and motorcycle names, which is
  /// useful if the rider does not want them on a lock screen.
  /// [now] is only for tests; the app uses the real time.
  static List<PlannedNotification> plan({
    required List<Suggestion> suggestions,
    required String bikeId,
    required String bikeName,
    DateTime? now,
    int hour = sendHour,
    bool showDetails = true,
  }) {
    final current = now ?? DateTime.now();
    final result = <PlannedNotification>[];

    for (final s in suggestions) {
      // Overdue services are already visible in the app. A repeating
      // notification about them would only annoy the rider.
      if (s.urgency == SuggestionUrgency.overdue) continue;

      final dueOn = s.dueOn;
      final notifyOn = s.notifyOn;
      final dueAt = dueOn == null ? null : _at(dueOn, hour);
      final headsUpAt = notifyOn == null ? null : _at(notifyOn, hour);

      // 1) Heads-up: only if it is still in the future, and earlier than
      //    the due-day reminder (otherwise the two would repeat each other).
      if (headsUpAt != null &&
          headsUpAt.isAfter(current) &&
          (dueAt == null || headsUpAt.isBefore(dueAt))) {
        result.add(PlannedNotification(
          id: _stableId('$bikeId|${s.serviceName}|headsUp'),
          kind: NotificationKind.headsUp,
          serviceName: s.serviceName,
          scheduledAt: headsUpAt,
          title: showDetails ? s.title : _hiddenTitle,
          body: showDetails ? '$bikeName: ${s.detail}' : _hiddenBody,
        ));
      }

      // 2) Due-day reminder: only if it is still in the future.
      if (dueAt != null && dueAt.isAfter(current)) {
        final String body;
        if (s.dueOnIsPredicted) {
          // The date is a prediction from the daily distance, so say so.
          body = '$bikeName: based on your daily distance, you have probably '
              'reached the due mileage. Update your odometer to check.';
        } else {
          body = '$bikeName: due today.';
        }
        result.add(PlannedNotification(
          id: _stableId('$bikeId|${s.serviceName}|dueDay'),
          kind: NotificationKind.dueDay,
          serviceName: s.serviceName,
          scheduledAt: dueAt,
          title: showDetails
              ? '${s.serviceName} may be due today'
              : _hiddenTitle,
          body: showDetails ? body : _hiddenBody,
        ));
      }
    }

    result.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return result.length > maxNotifications
        ? result.sublist(0, maxNotifications)
        : result;
  }

  /// Midnight-free helper: a date at a given hour, in local time.
  static DateTime _at(DateTime day, int hour) =>
      DateTime(day.year, day.month, day.day, hour);

  /// A number made from text that stays the same every time the app runs.
  /// (Dart's own `hashCode` is not guaranteed to stay the same.)
  /// The result is between 0 and 2,147,483,646: a valid notification id.
  static int _stableId(String text) {
    var hash = 7;
    for (final unit in text.codeUnits) {
      hash = (hash * 31 + unit) % 2147483647;
    }
    return hash;
  }
}