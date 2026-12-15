// lib/features/suggestions/data/notification_service.dart
//
// Talks to the phone's notification system. It only SCHEDULES what the
// NotificationPlanner decided. Written for flutter_local_notifications 19.5.
//
// Works on Android and iOS. On the web and on desktop it does nothing and
// never throws, so it is safe to call from anywhere.

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../domain/notification_planner.dart';

class NotificationService {
  NotificationService([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  static const String _channelId = 'service_reminders';
  static const String _channelName = 'Service reminders';
  static const String _channelDescription =
      'Reminders for services and renewals that are due soon.';

  /// Scheduled notifications only exist on Android and iOS here.
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  // -----------------------------------------------------------------
  // Setup
  // -----------------------------------------------------------------
  Future<bool> _init() async {
    if (!isSupported) return false;
    if (_ready) return true;
    try {
      await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          // Permission is requested later, at a moment the rider chooses,
          // not the instant the app starts.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Notifications: setup failed ($e)');
    }
    return _ready;
  }

  // -----------------------------------------------------------------
  // Permission
  // -----------------------------------------------------------------

  /// Whether notifications are allowed. When [ask] is true and permission
  /// has not been given yet, the system permission dialog is shown.
  Future<bool> hasPermission({bool ask = false}) async {
    if (!await _init()) return false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        if (await android.areNotificationsEnabled() ?? false) return true;
        if (!ask) return false;
        return await android.requestNotificationsPermission() ?? false;
      }

      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        final current = await ios.checkPermissions();
        if (current?.isEnabled ?? false) return true;
        if (!ask) return false;
        return await ios.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }
    } catch (e) {
      debugPrint('Notifications: permission check failed ($e)');
    }
    return false;
  }

  // -----------------------------------------------------------------
  // Scheduling
  // -----------------------------------------------------------------

  /// Replaces everything that is scheduled with [plan]. Returns how many
  /// notifications were scheduled (0 when unsupported or not allowed).
  ///
  /// Only the active motorcycle's alerts exist at any time: switching
  /// motorcycles reschedules, and the old ones are removed first.
  Future<int> schedulePlan(
    List<PlannedNotification> plan, {
    bool askPermission = false,
  }) async {
    if (!await _init()) return 0;

    try {
      // Start clean so changed readings never leave old alerts behind.
      await _plugin.cancelAll();

      if (plan.isEmpty) return 0;
      if (!await hasPermission(ask: askPermission)) return 0;

      var scheduled = 0;
      final now = DateTime.now();
      for (final n in plan) {
        // A time in the past would fire immediately. Never allow that.
        if (!n.scheduledAt.isAfter(now)) continue;

        await _plugin.zonedSchedule(
          n.id,
          n.title,
          n.body,
          // The plan holds a local time. An exact moment in UTC is the same
          // instant, so no time zone database is needed.
          tz.TZDateTime.from(n.scheduledAt, tz.UTC),
          const NotificationDetails(
            android: AndroidNotificationDetails(
              _channelId,
              _channelName,
              channelDescription: _channelDescription,
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: DarwinNotificationDetails(
              presentAlert: true,
              presentBadge: true,
              presentSound: true,
            ),
          ),
          // "Inexact" may arrive a little late, but it needs no special
          // permission. That is fine for a 9:00 AM reminder.
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
        scheduled++;
      }
      return scheduled;
    } catch (e) {
      debugPrint('Notifications: scheduling failed ($e)');
      return 0;
    }
  }

  /// Removes every scheduled notification. Call this when the rider logs
  /// out, so the next person on the same phone never gets these alerts.
  Future<void> cancelAll() async {
    if (!await _init()) return;
    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('Notifications: cancel failed ($e)');
    }
  }
}