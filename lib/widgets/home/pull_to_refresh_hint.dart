import 'package:flutter/material.dart';

import '../../theme/home_colors.dart';

const double _kIconSize = 16;

class PullToRefreshHint extends StatelessWidget {
  const PullToRefreshHint({super.key});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.60,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: const BoxDecoration(
          color: HomeColors.surface,
          border: Border(
            bottom: BorderSide(color: HomeColors.surfaceContainer),
          ),
        ),
        child: const Icon(
          Icons.south,
          size: _kIconSize,
          color: HomeColors.primary,
        ),
      ),
    );
  }
}
