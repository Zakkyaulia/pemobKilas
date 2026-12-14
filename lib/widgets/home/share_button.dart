import 'package:flutter/material.dart';

import '../../theme/home_colors.dart';

const double _kButtonSize = 40;

const double _kIconSize = 22;

class ShareButton extends StatelessWidget {
  const ShareButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onPressed,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: _kButtonSize,
        height: _kButtonSize,
        decoration: const BoxDecoration(
          color: HomeColors.surfaceSubtle,
          shape: BoxShape.circle,
        ),
        child: const Center(
          child: Icon(
            Icons.share_outlined,
            size: _kIconSize,
            color: HomeColors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
