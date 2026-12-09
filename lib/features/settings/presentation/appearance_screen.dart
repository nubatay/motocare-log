import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_provider.dart';

/// Widest the content may get on big screens (web, tablets).
const double _maxContentWidth = 560;

double _sidePadding(double screenWidth) =>
    math.max(AppSpacing.screen, (screenWidth - _maxContentWidth) / 2);

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final provider = context.watch<ThemeProvider>();
    final mode = provider.themeMode;
    final side = _sidePadding(MediaQuery.sizeOf(context).width);

    // What the device itself is set to (used by the System option).
    final deviceIsDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;

    // Which theme is actually in use right now.
    final activeIsDark = switch (mode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system => deviceIsDark,
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Appearance')),
      body: SafeArea(
        child: ListView(
          padding:
              EdgeInsets.fromLTRB(side, AppSpacing.md, side, AppSpacing.xl),
          children: [
            Text(
              'Choose how MotoCare Log looks. System matches your device '
              'setting.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.lg),

            // --- Options ---
            Container(
              clipBehavior: Clip.antiAlias, // keeps the ripple inside the corners
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border:
                    Border.all(color: scheme.outline.withValues(alpha: 0.15)),
              ),
              child: RadioGroup<ThemeMode>(
                groupValue: mode,
                onChanged: (value) {
                  if (value != null) provider.setThemeMode(value);
                },
                child: Column(
                  children: [
                    _ThemeOptionRow(
                      title: 'Light',
                      subtitle: 'Always use the light theme',
                      icon: Icons.light_mode_outlined,
                      value: ThemeMode.light,
                      selected: mode == ThemeMode.light,
                    ),
                    const Divider(height: 1),
                    _ThemeOptionRow(
                      title: 'Dark',
                      subtitle: 'Always use the dark theme',
                      icon: Icons.dark_mode_outlined,
                      value: ThemeMode.dark,
                      selected: mode == ThemeMode.dark,
                    ),
                    const Divider(height: 1),
                    _ThemeOptionRow(
                      title: 'System',
                      subtitle: 'Match your device settings',
                      icon: Icons.phone_android_outlined,
                      value: ThemeMode.system,
                      selected: mode == ThemeMode.system,
                    ),
                  ],
                ),
              ),
            ),

            if (mode == ThemeMode.system)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Text(
                  'Your device is set to ${deviceIsDark ? 'dark' : 'light'}, '
                  'so the app is using the ${deviceIsDark ? 'dark' : 'light'} '
                  'theme.',
                  style: theme.textTheme.bodySmall,
                ),
              ),

            const SizedBox(height: AppSpacing.xl),

            // --- Previews ---
            Text('Preview', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _MiniPreview(dark: false, selected: !activeIsDark),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MiniPreview(dark: true, selected: activeIsDark),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Your choice is saved on this device.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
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
    required this.selected,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final ThemeMode value;
  final bool selected;

  void _choose(BuildContext context) {
    final group = RadioGroup.maybeOf<ThemeMode>(context);
    if (group != null) group.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // One radio item for screen readers: the label says what it is, and
    // `checked` says whether it is selected. The visuals underneath are
    // hidden from the screen reader so it is not announced twice.
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      label: '$title. $subtitle',
      onTap: () => _choose(context),
      child: ExcludeSemantics(
        child: InkWell(
          onTap: () => _choose(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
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
                Radio<ThemeMode>(
                  value: value,
                  activeColor: scheme.primary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A small screen drawn in the Light or Dark colors, whatever the app is
/// currently using, so the rider can compare both before choosing.
class _MiniPreview extends StatelessWidget {
  const _MiniPreview({required this.dark, required this.selected});

  final bool dark;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final bg = dark ? AppTokens.darkBg : AppTokens.lightBg;
    final surface = dark ? AppTokens.darkSurface : AppTokens.lightSurface;
    final text = dark ? AppTokens.darkText : AppTokens.lightText;
    final muted = dark ? AppTokens.darkMuted : AppTokens.lightMuted;
    final primary = dark ? AppTokens.darkPrimary : AppTokens.lightPrimary;
    final onPrimary = dark ? AppTokens.darkOnPrimary : AppTokens.lightOnPrimary;
    final chipBg = dark ? AppTokens.dueSoonBgDark : AppTokens.dueSoonBgLight;
    final chipFg = dark ? AppTokens.dueSoonDark : AppTokens.dueSoonLight;

    return Semantics(
      label: '${dark ? 'Dark' : 'Light'} theme preview'
          '${selected ? ', in use' : ''}',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color: selected
                  ? scheme.primary
                  : scheme.outline.withValues(alpha: 0.3),
              width: selected ? 2.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    dark ? 'Dark' : 'Light',
                    style: TextStyle(
                      color: text,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const Spacer(),
                  if (selected)
                    Icon(Icons.check_circle, size: 18, color: scheme.primary),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Oil change',
                      style: TextStyle(
                        color: text,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Due in about 300 km',
                      style: TextStyle(color: muted, fontSize: 11),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: chipBg,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        'Due soon',
                        style: TextStyle(
                          color: chipFg,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Log service',
                  style: TextStyle(
                    color: onPrimary,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}