import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_provider.dart';

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final provider = context.watch<ThemeProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Appearance')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: [
          Text(
            'Choose how MotoCare Log looks. System matches your device setting.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(
                  color: scheme.outline.withValues(alpha: 0.15)),
            ),
            child: RadioGroup<ThemeMode>(
              groupValue: provider.themeMode,
              onChanged: (mode) {
                if (mode != null) provider.setThemeMode(mode);
              },
              child: Column(
                children: [
                  _ThemeOptionRow(
                    title: 'Light',
                    subtitle: 'Always use the light theme',
                    icon: Icons.light_mode_outlined,
                    value: ThemeMode.light,
                  ),
                  const Divider(height: 1),
                  _ThemeOptionRow(
                    title: 'Dark',
                    subtitle: 'Always use the dark theme',
                    icon: Icons.dark_mode_outlined,
                    value: ThemeMode.dark,
                  ),
                  const Divider(height: 1),
                  _ThemeOptionRow(
                    title: 'System',
                    subtitle: 'Match your device settings',
                    icon: Icons.phone_android_outlined,
                    value: ThemeMode.system,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text('Preview', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          const _PreviewCard(),
        ],
      ),
    );
  }
}

class _ThemeOptionRow extends StatelessWidget {
  const _ThemeOptionRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.value,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final ThemeMode value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return InkWell(
      onTap: () {
        final group = RadioGroup.maybeOf<ThemeMode>(context);
        if (group != null) {
          group.onChanged(value);
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            // 1. Icon on the left
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: scheme.primary, size: 24),
            ),
            const SizedBox(width: 16),
            
            // 2. Text in the middle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(subtitle, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            
            // 3. Radio button on the right
            Radio<ThemeMode>(
              value: value,
              activeColor: scheme.primary,
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border:
            Border.all(color: scheme.outline.withValues(alpha: 0.15)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Oil change', style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              Text('Due in about 300 km', style: theme.textTheme.bodySmall),
            ],
          ),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: isDark
                  ? AppTokens.dueSoonBgDark
                  : AppTokens.dueSoonBgLight,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Text(
              'Due soon',
              style: TextStyle(
                color: isDark
                    ? AppTokens.dueSoonDark
                    : AppTokens.dueSoonLight,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}