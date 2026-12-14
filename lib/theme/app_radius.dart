import 'package:flutter/material.dart';

abstract final class AppRadius {

  static const double small = 8.0;

  static const double medium = 12.0;

  static const double large = 16.0;

  static const double xlarge = 24.0;

  static const double full = 100.0;

  static final BorderRadius smallAll = BorderRadius.circular(small);
  static final BorderRadius mediumAll = BorderRadius.circular(medium);
  static final BorderRadius largeAll = BorderRadius.circular(large);
  static final BorderRadius xlargeAll = BorderRadius.circular(xlarge);
  static final BorderRadius fullAll = BorderRadius.circular(full);
}
