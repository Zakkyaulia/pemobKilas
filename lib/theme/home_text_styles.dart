import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class HomeTextStyles {
  static TextStyle _base({
    required double fontSize,
    required FontWeight fontWeight,
    required double lineHeight,
    double? letterSpacing,
    Color? color,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: lineHeight / fontSize,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  static TextStyle get displayLg => _base(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        lineHeight: 40,
        letterSpacing: -0.96,
      );

  static TextStyle get headlineLg => _base(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        lineHeight: 32,
        letterSpacing: -0.48,
      );

  static TextStyle get headlineMd => _base(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        lineHeight: 28,
        letterSpacing: -0.30,
      );

  static TextStyle get headlineSm => _base(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        lineHeight: 24,
      );

  static TextStyle get bodyLg => _base(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        lineHeight: 24,
      );

  static TextStyle get bodyMd => _base(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        lineHeight: 20,
      );

  static TextStyle get bodySm => _base(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        lineHeight: 16,
      );

  static TextStyle get labelLg => _base(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        lineHeight: 20,
        letterSpacing: 0.14,
      );

  static TextStyle get labelMd => _base(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        lineHeight: 16,
        letterSpacing: 0.24,
      );

  static TextStyle get labelSm => _base(
        fontSize: 10,
        fontWeight: FontWeight.w700,
        lineHeight: 14,
        letterSpacing: 0.40,
      );
}
