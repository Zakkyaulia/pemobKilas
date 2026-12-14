import 'package:flutter/material.dart';

abstract final class HomeColors {

  static const Color primary = Color(0xFF0048D4);

  static const Color onPrimary = Color(0xFFFFFFFF);

  static const Color primaryContainer = Color(0xFF1E60FF);

  static const Color onPrimaryContainer = Color(0xFFF2F2FF);

  static const Color inversePrimary = Color(0xFFB6C4FF);

  static const Color secondary = Color(0xFF006A61);

  static const Color onSecondary = Color(0xFFFFFFFF);

  static const Color secondaryContainer = Color(0xFF86F2E4);

  static const Color onSecondaryContainer = Color(0xFF006F66);

  static const Color tertiary = Color(0xFF7A4C00);

  static const Color onTertiary = Color(0xFFFFFFFF);

  static const Color tertiaryContainer = Color(0xFF9C6200);

  static const Color onTertiaryContainer = Color(0xFFFFF1E4);

  static const Color error = Color(0xFFBA1A1A);

  static const Color onError = Color(0xFFFFFFFF);

  static const Color errorContainer = Color(0xFFFFDAD6);

  static const Color onErrorContainer = Color(0xFF93000A);

  static const Color surface = Color(0xFFF8F9FF);

  static const Color surfaceDim = Color(0xFFCBDBF5);

  static const Color surfaceBright = Color(0xFFF8F9FF);

  static const Color surfaceContainerLowest = Color(0xFFFFFFFF);

  static const Color surfaceContainerLow = Color(0xFFEFF4FF);

  static const Color surfaceContainer = Color(0xFFE5EEFF);

  static const Color surfaceContainerHigh = Color(0xFFDCE9FF);

  static const Color surfaceContainerHighest = Color(0xFFD3E4FE);

  static const Color surfaceVariant = Color(0xFFD3E4FE);

  static const Color surfaceTint = Color(0xFF004FE5);

  static const Color onSurface = Color(0xFF0B1C30);

  static const Color onSurfaceVariant = Color(0xFF434656);

  static const Color inverseSurface = Color(0xFF213145);

  static const Color inverseOnSurface = Color(0xFFEAF1FF);

  static const Color outline = Color(0xFF737687);

  static const Color outlineVariant = Color(0xFFC3C5D9);

  static const Color primaryFixed = Color(0xFFDCE1FF);

  static const Color primaryFixedDim = Color(0xFFB6C4FF);

  static const Color onPrimaryFixed = Color(0xFF00164F);

  static const Color onPrimaryFixedVariant = Color(0xFF003BB0);

  static const Color secondaryFixed = Color(0xFF89F5E7);

  static const Color secondaryFixedDim = Color(0xFF6BD8CB);

  static const Color onSecondaryFixed = Color(0xFF00201D);

  static const Color onSecondaryFixedVariant = Color(0xFF005049);

  static const Color tertiaryFixed = Color(0xFFFFDDB8);

  static const Color tertiaryFixedDim = Color(0xFFFFB95F);

  static const Color onTertiaryFixed = Color(0xFF2A1700);

  static const Color onTertiaryFixedVariant = Color(0xFF653E00);

  static const Color background = Color(0xFFF8F9FF);

  static const Color onBackground = Color(0xFF0B1C30);

  static const Color canvasBase = Color(0xFFF8FAFC);

  static const Color surfaceSubtle = Color(0xFFF1F5F9);

  static const Color surfacePure = Color(0xFFFFFFFF);

  static const Color statusFacility = Color(0xFFEF4444);

  static const Color statusCondition = Color(0xFFF59E0B);

  static const Color statusAnnouncement = Color(0xFF1E60FF);

  static const Color statusResolved = Color(0xFF10B981);

  static const Color conditionBg = Color(0xFFFEF3DC);

  static const Color conditionBorder = Color(0xFF9C6200);

  static const Color conditionText = Color(0xFF653E00);

  static const Color bgBlue100 = Color(0xFFE5EEFF);

  static const Color primaryDeep = Color(0xFF0B3A9C);
}

@immutable
class StatusColors extends ThemeExtension<StatusColors> {
  const StatusColors({
    required this.facility,
    required this.condition,
    required this.announcement,
    required this.resolved,
  });

  final Color facility;

  final Color condition;

  final Color announcement;

  final Color resolved;

  static const StatusColors light = StatusColors(
    facility: HomeColors.statusFacility,
    condition: HomeColors.statusCondition,
    announcement: HomeColors.statusAnnouncement,
    resolved: HomeColors.statusResolved,
  );

  static StatusColors of(BuildContext context) =>
      Theme.of(context).extension<StatusColors>()!;

  @override
  StatusColors copyWith({
    Color? facility,
    Color? condition,
    Color? announcement,
    Color? resolved,
  }) {
    return StatusColors(
      facility: facility ?? this.facility,
      condition: condition ?? this.condition,
      announcement: announcement ?? this.announcement,
      resolved: resolved ?? this.resolved,
    );
  }

  @override
  StatusColors lerp(StatusColors? other, double t) {
    if (other is! StatusColors) return this;
    return StatusColors(
      facility: Color.lerp(facility, other.facility, t)!,
      condition: Color.lerp(condition, other.condition, t)!,
      announcement: Color.lerp(announcement, other.announcement, t)!,
      resolved: Color.lerp(resolved, other.resolved, t)!,
    );
  }
}
