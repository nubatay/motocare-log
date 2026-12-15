// test/suggestions_test.dart
//
// Tests for the suggestion engine and the notification planner.
// They run on your computer. No phone, internet, or database is needed.
//
// Every test uses a FIXED "today" (Dec 10, 2026), so the expected dates
// never change from one day to the next.

import 'package:flutter_test/flutter_test.dart';
import 'package:motocare_log/features/services/domain/service_calculator.dart';
import 'package:motocare_log/features/suggestions/domain/notification_planner.dart';
import 'package:motocare_log/features/suggestions/domain/suggestion_engine.dart';

/// "Today" for every test.
final today = DateTime(2026, 12, 10);

/// 8:00 AM on that day, so a 9:00 AM notification is still ahead.
final morning = DateTime(2026, 12, 10, 8);

/// A shortcut for building one service's status.
ServiceDueInfo info(
  String name,
  ServiceStatus status, {
  int? dueKm,
  DateTime? dueDate,
}) =>
    ServiceDueInfo(
      serviceName: name,
      status: ServiceStatusResult(status: status, dueKm: dueKm, dueDate: dueDate),
    );

/// Runs the engine and returns the list of suggestions.
List<Suggestion> build(
  List<ServiceDueInfo> services, {
  required int km,
  double daily = 25,
}) =>
    SuggestionEngine.build(
      services: services,
      estimatedKm: km,
      dailyDistanceKm: daily,
      today: today,
    );

/// Runs the engine for ONE service and returns its single suggestion.
Suggestion single(ServiceDueInfo i, {required int km, double daily = 25}) {
  final list = build([i], km: km, daily: daily);
  expect(list, hasLength(1));
  return list.single;
}

void main() {
  // =================================================================
  // SuggestionEngine
  // =================================================================
  group('SuggestionEngine', () {
    test('skips a service that has no record yet', () {
      final list = build([info('Oil change', ServiceStatus.noRecord)], km: 15200);
      expect(list, isEmpty);
    });

    test('skips a service with no due point', () {
      final list = build([info('Oil change', ServiceStatus.ok)], km: 15200);
      expect(list, isEmpty);
    });

    test('overdue by mileage says where it was due', () {
      final s = single(
        info('Oil change', ServiceStatus.overdue, dueKm: 15500),
        km: 15600,
      );
      expect(s.urgency, SuggestionUrgency.overdue);
      expect(s.title, 'Oil change is overdue');
      expect(s.detail, 'It was due at 15,500 km.');
      expect(s.notifyOn, isNull); // overdue items get no heads-up
    });

    test('overdue by date says when it was due', () {
      final s = single(
        info('Brake check', ServiceStatus.overdue, dueDate: DateTime(2026, 12, 1)),
        km: 15200,
      );
      expect(s.detail, 'It was due on Dec 1, 2026.');
      expect(s.dueOn, DateTime(2026, 12, 1));
    });

    test('due soon predicts the day the due mileage is reached', () {
      // 300 km left at 25 km a day = 12 days -> Dec 22.
      final s = single(
        info('Oil change', ServiceStatus.dueSoon, dueKm: 15500),
        km: 15200,
      );
      expect(s.urgency, SuggestionUrgency.dueSoon);
      expect(s.kmRemaining, 300);
      expect(s.dueOn, DateTime(2026, 12, 22));
      expect(s.dueOnIsPredicted, isTrue);
      expect(s.detail, 'About 300 km left, around Dec 22, 2026.');
      expect(s.message,
          'Oil change is due soon. About 300 km left, around Dec 22, 2026.');
      expect(s.notifyOn, today); // already inside the "due soon" window
    });

    test('rounds the days UP, never down', () {
      // 290 km at 25 km a day = 11.6 days. Rounded up that is 12 (Dec 22).
      // Rounded down it would be 11 (Dec 21), which could be too early.
      final s = single(
        info('Oil change', ServiceStatus.dueSoon, dueKm: 15500),
        km: 15210,
      );
      expect(s.dueOn, DateTime(2026, 12, 22));
    });

    test('without a usable daily distance there is no predicted date', () {
      // 0, a negative number, "not a number", and infinity all count as unknown.
      for (final daily in [0.0, -5.0, double.nan, double.infinity]) {
        final s = single(
          info('Oil change', ServiceStatus.dueSoon, dueKm: 15500),
          km: 15200,
          daily: daily,
        );
        expect(s.dueOn, isNull, reason: 'daily distance: $daily');
        expect(s.dueOnIsPredicted, isFalse);
        expect(s.detail,
            'About 300 km left. Set your daily distance to see a date.');
      }
    });

    test('the due date wins when it comes before the predicted mileage day', () {
      // Mileage day would be Dec 22, but the due date is Dec 15.
      final s = single(
        info('Oil change', ServiceStatus.dueSoon,
            dueKm: 15500, dueDate: DateTime(2026, 12, 15)),
        km: 15200,
      );
      expect(s.dueOn, DateTime(2026, 12, 15));
      expect(s.dueOnIsPredicted, isFalse);
      expect(s.detail,
          'Due on Dec 15, 2026 (in 5 days), or in about 300 km, whichever comes first.');
    });

    test('the mileage day wins when it comes before the due date', () {
      // 100 km at 25 km a day = 4 days -> Dec 14. The due date is Dec 30.
      final s = single(
        info('Oil change', ServiceStatus.dueSoon,
            dueKm: 15500, dueDate: DateTime(2026, 12, 30)),
        km: 15400,
      );
      expect(s.dueOn, DateTime(2026, 12, 14));
      expect(s.dueOnIsPredicted, isTrue);
      expect(s.detail, 'About 100 km left, around Dec 14, 2026.');
    });

    test('a service due within 30 days is "coming up"', () {
      final s = single(
        info('Chain clean and lube', ServiceStatus.ok,
            dueDate: DateTime(2026, 12, 31)),
        km: 15200,
      );
      expect(s.urgency, SuggestionUrgency.upcoming);
      expect(s.title, 'Chain clean and lube coming up');
      expect(s.detail, 'Due on Dec 31, 2026 (in 21 days).');
      // Heads-up is 14 days before the due date.
      expect(s.notifyOn, DateTime(2026, 12, 17));
    });

    test('a service due in more than 30 days is left out', () {
      final list = build([
        info('Chain clean and lube', ServiceStatus.ok,
            dueDate: DateTime(2027, 2, 1)),
      ], km: 15200);
      expect(list, isEmpty);
    });

    test('a mileage-only service can be "coming up" and gets a heads-up day', () {
      // 1,300 km left at 100 km a day = 13 days -> Dec 23.
      // The "due soon" window opens at 300 km left: 1,000 km = 10 days -> Dec 20.
      final s = single(
        info('Oil change', ServiceStatus.ok, dueKm: 16500),
        km: 15200,
        daily: 100,
      );
      expect(s.urgency, SuggestionUrgency.upcoming);
      expect(s.dueOn, DateTime(2026, 12, 23));
      expect(s.notifyOn, DateTime(2026, 12, 20));
      expect(s.detail, 'About 1,300 km left, around Dec 23, 2026.');
    });

    test('sorts: overdue first, then due soon by date, then coming up', () {
      final list = build([
        info('Upcoming', ServiceStatus.ok, dueDate: DateTime(2026, 12, 31)),
        info('Soon late', ServiceStatus.dueSoon, dueKm: 15500), // Dec 22
        info('Soon early', ServiceStatus.dueSoon, dueKm: 15350), // Dec 16
        info('Late', ServiceStatus.overdue, dueKm: 15000),
      ], km: 15200);

      expect(
        list.map((s) => s.serviceName).toList(),
        ['Late', 'Soon early', 'Soon late', 'Upcoming'],
      );
    });
  });

  // =================================================================
  // NotificationPlanner
  // =================================================================
  group('NotificationPlanner', () {
    /// A "coming up" oil change: heads-up Dec 20, due Dec 23 (predicted).
    Suggestion comingUp() => single(
          info('Oil change', ServiceStatus.ok, dueKm: 16500),
          km: 15200,
          daily: 100,
        );

    /// A "due soon" oil change: heads-up today, due Dec 22 (predicted).
    Suggestion dueSoon() => single(
          info('Oil change', ServiceStatus.dueSoon, dueKm: 15500),
          km: 15200,
        );

    List<PlannedNotification> plan(
      List<Suggestion> suggestions, {
      DateTime? now,
      String bikeId = 'bike-1',
      bool showDetails = true,
    }) =>
        NotificationPlanner.plan(
          suggestions: suggestions,
          bikeId: bikeId,
          bikeName: 'Click',
          now: now ?? morning,
          showDetails: showDetails,
        );

    test('plans a heads-up and a due-day reminder at 9:00 AM', () {
      final planned = plan([comingUp()]);

      expect(planned, hasLength(2));

      expect(planned[0].kind, NotificationKind.headsUp);
      expect(planned[0].scheduledAt, DateTime(2026, 12, 20, 9));
      expect(planned[0].title, 'Oil change coming up');
      expect(planned[0].body, 'Click: About 1,300 km left, around Dec 23, 2026.');

      expect(planned[1].kind, NotificationKind.dueDay);
      expect(planned[1].scheduledAt, DateTime(2026, 12, 23, 9));
      expect(planned[1].title, 'Oil change may be due today');
      expect(
        planned[1].body,
        'Click: based on your daily distance, you have probably reached the '
        'due mileage. Update your odometer to check.',
      );
    });

    test('a due soon service gets its heads-up today at 9:00', () {
      final planned = plan([dueSoon()]);
      expect(planned, hasLength(2));
      expect(planned[0].kind, NotificationKind.headsUp);
      expect(planned[0].scheduledAt, DateTime(2026, 12, 10, 9));
    });

    test('a date that is not predicted says "due today" in the reminder', () {
      final s = single(
        info('Oil change', ServiceStatus.dueSoon,
            dueKm: 15500, dueDate: DateTime(2026, 12, 15)),
        km: 15200,
      );
      final planned = plan([s]);
      expect(planned.last.kind, NotificationKind.dueDay);
      expect(planned.last.scheduledAt, DateTime(2026, 12, 15, 9));
      expect(planned.last.body, 'Click: due today.');
    });

    test('skips a heads-up whose time has already passed', () {
      // It is 10:00 AM, so "today at 9:00" is already over.
      final planned = plan([dueSoon()], now: DateTime(2026, 12, 10, 10));
      expect(planned, hasLength(1));
      expect(planned.single.kind, NotificationKind.dueDay);
    });

    test('plans nothing once every time has passed', () {
      final planned = plan([dueSoon()], now: DateTime(2026, 12, 23, 10));
      expect(planned, isEmpty);
    });

    test('never plans notifications for overdue services', () {
      final overdue = single(
        info('Oil change', ServiceStatus.overdue, dueKm: 15000),
        km: 15200,
      );
      expect(plan([overdue]), isEmpty);
    });

    test('plans nothing when there are no suggestions', () {
      expect(plan([]), isEmpty);
    });

    test('the same input always gives the same ids', () {
      final a = plan([comingUp()]);
      final b = plan([comingUp()]);
      expect(a.map((n) => n.id).toList(), b.map((n) => n.id).toList());
    });

    test('ids differ between kinds and between motorcycles', () {
      final bike1 = plan([comingUp()], bikeId: 'bike-1');
      final bike2 = plan([comingUp()], bikeId: 'bike-2');

      expect(bike1[0].id, isNot(bike1[1].id)); // heads-up vs due day
      expect(bike1[0].id, isNot(bike2[0].id)); // different motorcycles

      for (final n in [...bike1, ...bike2]) {
        expect(n.id, inInclusiveRange(0, 2147483646));
      }
    });

    test('hides the details when asked', () {
      final planned = plan([comingUp()], showDetails: false);
      expect(planned, hasLength(2));
      for (final n in planned) {
        expect(n.title, 'Service reminder');
        expect(n.body, 'Open MotoCare Log to see details.');
      }
    });

    test('keeps only the nearest ${NotificationPlanner.maxNotifications}', () {
      // 15 due soon services, each with two notifications = 30 in total.
      final suggestions = build([
        for (var i = 0; i < 15; i++)
          info('Service ${i.toString().padLeft(2, '0')}',
              ServiceStatus.dueSoon, dueKm: 15500),
      ], km: 15200);

      final planned = plan(suggestions);

      expect(planned, hasLength(NotificationPlanner.maxNotifications));
      expect(planned.first.scheduledAt, DateTime(2026, 12, 10, 9));
      for (var i = 1; i < planned.length; i++) {
        expect(planned[i].scheduledAt.isBefore(planned[i - 1].scheduledAt),
            isFalse,
            reason: 'the list should be in time order');
      }
    });
  });
}