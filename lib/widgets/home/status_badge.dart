import 'package:flutter/material.dart';

import '../../theme/home_text_styles.dart';

const double _kPillHorizontalPadding = 10;

const double _kPillVerticalPadding = 4;

const double _kIndicatorGap = 4;

const double _kDotSize = 6;

const double _kBadgeIconSize = 14;

class StatusBadge extends StatelessWidget {

  const StatusBadge.dot({
    super.key,
    required this.label,
    required this.dotColor,
    required this.backgroundColor,
    required this.textColor,
  }) : icon = null;

  const StatusBadge.icon({
    super.key,
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.textColor,
  }) : dotColor = null;

  final String label;

  final Color? dotColor;

  final IconData? icon;

  final Color backgroundColor;

  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: _kPillHorizontalPadding,
        vertical: _kPillVerticalPadding,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null)
            Container(
              width: _kDotSize,
              height: _kDotSize,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
          if (icon != null)
            Icon(icon, size: _kBadgeIconSize, color: textColor),
          const SizedBox(width: _kIndicatorGap),
          Text(
            label,
            style: HomeTextStyles.labelSm.copyWith(
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
