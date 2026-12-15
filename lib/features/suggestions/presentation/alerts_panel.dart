// lib/features/suggestions/presentation/alerts_panel.dart
//
// "Phone reminders" panel for the Reminders screen: the on/off switch and
// the preview of the alerts that are planned.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/notification_planner.dart';
import '../providers/alerts_provider.dart';

/// How many alerts are shown before "Show all".
const int _collapsedCount = 4;

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

/// 9 -> "9:00 AM", 15 -> "3:00 PM"
String _time(DateTime d) {
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  return '$h12:$minute ${d.hour < 12 ? 'AM' : 'PM'}';
}

class AlertsPanel extends StatefulWidget {
  const AlertsPanel({super.key});

  @override
  State<AlertsPanel> createState() => _AlertsPanelState();
}

class _AlertsPanelState extends State<AlertsPanel> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final alerts = context.watch<AlertsProvider>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final plan = alerts.plan;
    final shown = _showAll ? plan : plan.take(_collapsedCount).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- Title ---
            Row(
              children: [
                Icon(Icons.notifications_outlined,
                    size: 20, color: scheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Phone reminders',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            // --- Switch (phones) or note (web and desktop) ---
            if (alerts.isSupported) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Remind me on this phone'),
                subtitle: Text(
                  'A notification at 9:00 AM when a service is about to be due.',
                  style: theme.textTheme.bodySmall,
                ),
                value: alerts.enabled,
                onChanged: (value) {
                  alerts.setEnabled(value);
                },
              ),
              if (alerts.permissionDenied)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(
                    'Notifications are turned off for MotoCare Log on this '
                    'phone. Turn them on in your phone settings, then try '
                    'again.',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: scheme.error),
                  ),
                ),
            ] else
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, size: 20, color: scheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Phone reminders work in the Android and iPhone apps. '
                        'Below is what the app would send.',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),

            const Divider(height: AppSpacing.lg),

            // --- Upcoming alerts ---
            Text('Upcoming alerts', style: theme.textTheme.titleSmall),
            const SizedBox(height: 2),
            Text(
              'Planned from your estimated mileage. They update whenever you '
              'add a reading or a service.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),

            if (plan.isEmpty)
              Text(
                'No alerts planned yet. Alerts appear when a service is due '
                'soon or coming up and you have set your average daily '
                'distance.',
                style: theme.textTheme.bodyMedium,
              )
            else ...[
              for (var i = 0; i < shown.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                _AlertRow(alert: shown[i]),
              ],
              if (plan.length > _collapsedCount)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => setState(() => _showAll = !_showAll),
                    child: Text(
                      _showAll ? 'Show fewer' : 'Show all ${plan.length}',
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({required this.alert});

  final PlannedNotification alert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final when = alert.scheduledAt;
    final kind = alert.kind == NotificationKind.headsUp ? 'Heads-up' : 'Due day';

    return Semantics(
      container: true,
      label: '${_months[when.month - 1]} ${when.day} at ${_time(when)}. '
          '${alert.title}. ${alert.body}',
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Date box
            Container(
              width: 52,
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    _months[when.month - 1],
                    style: theme.textTheme.bodySmall,
                  ),
                  Text(
                    '${when.day}',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(alert.title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(alert.body, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 2),
                  Text(
                    '${_time(when)} · $kind',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}