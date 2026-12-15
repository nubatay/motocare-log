// lib/features/suggestions/presentation/suggestions_card.dart
//
// The "Suggested for you" card on the Dashboard. It only draws: all the
// thinking is done by SuggestionEngine.

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../motorcycles/data/motorcycle_repository.dart';
import '../../services/providers/service_provider.dart';
import '../domain/suggestion_engine.dart';

/// Most suggestions shown on the Dashboard.
const int _maxShown = 3;

/// "Due soon" services also appear in "Needs attention". Set this to false
/// to show only "coming up" services in this card.
const bool _includeDueSoon = true;

class SuggestionsCard extends StatelessWidget {
  const SuggestionsCard({
    super.key,
    required this.bike,
    required this.estimatedKm,
    required this.overviews,
    required this.onSetDailyDistance,
  });

  final Motorcycle bike;
  final int estimatedKm;
  final List<ServiceOverview> overviews;

  /// Opens the screen where the rider can enter the daily distance.
  final VoidCallback onSetDailyDistance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // Overdue services are already in "Needs attention", so skip them here.
    final suggestions = SuggestionEngine.build(
      services: [
        for (final o in overviews)
          ServiceDueInfo(serviceName: o.type.name, status: o.status),
      ],
      estimatedKm: estimatedKm,
      dailyDistanceKm: bike.dailyDistanceKm,
    )
        .where((s) =>
            s.urgency == SuggestionUrgency.upcoming ||
            (_includeDueSoon && s.urgency == SuggestionUrgency.dueSoon))
        .take(_maxShown)
        .toList();

    // Without a daily distance, the app cannot predict dates.
    final needsDaily = bike.dailyDistanceKm <= 0 &&
        overviews.any((o) => o.latestRecord != null);

    if (suggestions.isEmpty && !needsDaily) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.lightbulb_outline,
                      size: 20, color: scheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    'Suggested for you',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'Based on your mileage and daily distance.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              for (var i = 0; i < suggestions.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                _SuggestionRow(suggestion: suggestions[i]),
              ],
              if (needsDaily) ...[
                if (suggestions.isNotEmpty) const SizedBox(height: 12),
                _DailyHint(onAdd: onSetDailyDistance),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({required this.suggestion});

  final Suggestion suggestion;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final soon = suggestion.urgency == SuggestionUrgency.dueSoon;

    final tileBg = soon
        ? (isDark ? AppTokens.dueSoonBgDark : AppTokens.dueSoonBgLight)
        : scheme.surfaceContainerHighest;
    final tileFg = soon
        ? (isDark ? AppTokens.dueSoonDark : AppTokens.dueSoonLight)
        : scheme.primary;
    final chipBg = soon ? tileBg : scheme.secondaryContainer;
    final chipFg = soon ? tileFg : scheme.onSecondaryContainer;
    final chipLabel = soon ? 'Due soon' : 'Coming up';

    // One sentence for screen readers instead of several fragments.
    return Semantics(
      container: true,
      label: suggestion.message,
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tileBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                soon ? Icons.schedule : Icons.event_outlined,
                size: 22,
                color: tileFg,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    suggestion.serviceName,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(suggestion.detail, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: chipBg,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                chipLabel,
                style: TextStyle(
                  color: chipFg,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown when the daily distance is empty.
class _DailyHint extends StatelessWidget {
  const _DailyHint({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.route_outlined, size: 20, color: scheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Add your average daily distance to see predicted dates.',
              style: theme.textTheme.bodyMedium,
            ),
          ),
          TextButton(onPressed: onAdd, child: const Text('Add')),
        ],
      ),
    );
  }
}