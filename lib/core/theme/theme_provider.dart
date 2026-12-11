// lib/core/theme/theme_provider.dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeProvider extends ChangeNotifier {
  /// Pass [initial] when the saved choice was already read (see [load]).
  /// Without it, the provider starts as System and loads the saved choice a
  /// moment later, which can show a brief flash of the wrong theme.
  ThemeProvider({ThemeMode? initial})
      : _themeMode = initial ?? ThemeMode.system {
    if (initial == null) _loadSaved();
  }

  static const _key = 'themeMode';

  ThemeMode _themeMode;

  /// True once the rider picks a theme. A late load must not override it.
  bool _changedByUser = false;

  ThemeMode get themeMode => _themeMode;

  /// Reads the saved choice, then builds the provider with it. Call this
  /// before runApp so the first screen already uses the right theme.
  static Future<ThemeProvider> load() async {
    final saved = await _readSaved();
    return ThemeProvider(initial: saved ?? ThemeMode.system);
  }

  static Future<ThemeMode?> _readSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final text = prefs.getString(_key);
      if (text == null) return null;

      // Accept the old format ('ThemeMode.dark') and the new one ('dark').
      final name = text.split('.').last;
      // Unknown text gives null, which means "use System".
      return ThemeMode.values.asNameMap()[name];
    } catch (_) {
      // Storage not available: fall back to System.
      return null;
    }
  }

  Future<void> _loadSaved() async {
    final saved = await _readSaved();
    if (saved == null || _changedByUser || saved == _themeMode) return;
    _themeMode = saved;
    notifyListeners();
  }

  /// Changes the theme right away and saves it for next time.
  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;

    _changedByUser = true;
    _themeMode = mode;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, mode.name);
    } catch (_) {
      // Could not save. The choice still works until the app is closed.
    }
  }
}