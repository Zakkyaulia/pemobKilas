import 'package:flutter/material.dart';

import 'home_colors.dart';

abstract final class AppPalette {

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color canvas(BuildContext context) =>
      isDark(context) ? const Color(0xFF081024) : HomeColors.canvasBase;

  static Color surface(BuildContext context) =>
      isDark(context) ? const Color(0xFF0F1A30) : HomeColors.surfacePure;

  static Color textPrimary(BuildContext context) =>
      isDark(context) ? const Color(0xFFF1F5F9) : HomeColors.onSurface;

  static Color textSecondary(BuildContext context) =>
      isDark(context) ? const Color(0xFF94A3B8) : HomeColors.onSurfaceVariant;

  static Color divider(BuildContext context) =>
      isDark(context) ? const Color(0xFF1E2D4A) : HomeColors.surfaceContainer;

  static Color surfaceSubtle(BuildContext context) =>
      isDark(context) ? const Color(0xFF162544) : HomeColors.surfaceSubtle;

  static Color glassBackground(BuildContext context) =>
      isDark(context) ? const Color(0xD90A1124) : const Color(0xD9FFFFFF);

  static Color primaryAccent(BuildContext context) =>
      isDark(context) ? const Color(0xFF60A5FA) : const Color(0xFF0048D4);
}
