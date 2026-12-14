import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import '../../data/datasources/database_helper.dart';
import '../../core/theme/app_theme.dart';

class ThemeState {
  final ThemeMode themeMode;
  final AppAccentColor accentColor;
  final double fontScale;

  const ThemeState({
    this.themeMode = ThemeMode.dark,
    this.accentColor = AppAccentColor.emerald,
    this.fontScale = 1,
  });

  ThemeState copyWith({
    ThemeMode? themeMode,
    AppAccentColor? accentColor,
    double? fontScale,
  }) {
    return ThemeState(
      themeMode: themeMode ?? this.themeMode,
      accentColor: accentColor ?? this.accentColor,
      fontScale: fontScale ?? this.fontScale,
    );
  }
}

class ThemeNotifier extends Notifier<ThemeState> {
  @override
  ThemeState build() => const ThemeState();

  Future<void> loadPreferences() async {
    try {
      final db = await DatabaseHelper.instance.database;
      final rows = await db.query(
        'settings',
        where: 'key IN (?, ?, ?)',
        whereArgs: const ['theme_mode', 'accent_color', 'font_scale'],
      );
      final values = {
        for (final row in rows) row['key'] as String: row['value'] as String,
      };
      final mode = switch (values['theme_mode']) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      final accent = AppAccentColor.values.firstWhere(
        (value) => value.name == values['accent_color'],
        orElse: () => AppAccentColor.emerald,
      );
      final fontScale = (double.tryParse(values['font_scale'] ?? '') ?? 1)
          .clamp(.8, 1.3);
      state = ThemeState(
        themeMode: mode,
        accentColor: accent,
        fontScale: fontScale,
      );
    } catch (_) {
      // Keep accessible defaults if SQLite is unavailable on this platform.
    }
  }

  void _persist(String key, String value) {
    unawaited(() async {
      try {
        final db = await DatabaseHelper.instance.database;
        await db.insert('settings', {
          'id': 'preference_$key',
          'key': key,
          'value': value,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      } catch (_) {
        // Keep the in-memory preference active if local persistence fails.
      }
    }());
  }

  void setThemeMode(ThemeMode mode) {
    state = state.copyWith(themeMode: mode);
    _persist('theme_mode', mode.name);
  }

  void setAccentColor(AppAccentColor color) {
    state = state.copyWith(accentColor: color);
    _persist('accent_color', color.name);
  }

  void setFontScale(double scale) {
    final value = scale.clamp(.8, 1.3);
    state = state.copyWith(fontScale: value);
    _persist('font_scale', value.toString());
  }

  void toggleTheme() {
    if (state.themeMode == ThemeMode.dark) {
      state = state.copyWith(themeMode: ThemeMode.light);
    } else {
      state = state.copyWith(themeMode: ThemeMode.dark);
    }
    _persist('theme_mode', state.themeMode.name);
  }
}

final themeProvider = NotifierProvider<ThemeNotifier, ThemeState>(
  ThemeNotifier.new,
);
