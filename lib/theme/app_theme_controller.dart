import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract final class AppThemeController {
  static const String _prefKey = 'kilas_dark_mode';

  static final ValueNotifier<ThemeMode> themeMode =
      ValueNotifier<ThemeMode>(ThemeMode.light);

  static bool get isDark => themeMode.value == ThemeMode.dark;

  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isDarkSaved = prefs.getBool(_prefKey) ?? false;
      themeMode.value = isDarkSaved ? ThemeMode.dark : ThemeMode.light;
    } catch (_) {

    }
  }

  static Future<void> toggle() async {
    final nextIsDark = themeMode.value != ThemeMode.dark;
    themeMode.value = nextIsDark ? ThemeMode.dark : ThemeMode.light;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, nextIsDark);
    } catch (_) {

    }
  }
}
