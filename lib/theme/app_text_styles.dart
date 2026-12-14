import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

abstract final class AppTextStyles {

  static String get _fontFamily => GoogleFonts.plusJakartaSans().fontFamily!;

  static TextStyle _base({
    required double fontSize,
    required FontWeight fontWeight,
    required double height,
    Color? color,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height / fontSize,
      color: color ?? AppColors.textPrimary,
    );
  }

  static TextStyle get heading =>
      _base(fontSize: 26, fontWeight: FontWeight.w700, height: 32);

  static TextStyle get sectionHeading =>
      _base(fontSize: 20, fontWeight: FontWeight.w600, height: 28);

  static TextStyle get body => _base(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 20,
    color: AppColors.textSecondary,
  );

  static TextStyle get bodySmall => _base(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 16,
    color: AppColors.textMuted,
  );

  static TextStyle get label =>
      _base(fontSize: 12, fontWeight: FontWeight.w600, height: 16);

  static TextStyle get toggleLabel =>
      _base(fontSize: 14, fontWeight: FontWeight.w600, height: 20);

  static TextStyle get input =>
      _base(fontSize: 14, fontWeight: FontWeight.w400, height: 20);

  static TextStyle get inputHint => _base(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 20,
    color: AppColors.textMuted,
  );

  static TextStyle get button => _base(
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 24,
    color: AppColors.onPrimary,
  );

  static TextStyle get link => _base(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 20,
    color: AppColors.primaryBlue,
  );

  static TextStyle get caption => _base(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 16,
    color: AppColors.textMuted,
  );

  static String get fontFamily => _fontFamily;
}
