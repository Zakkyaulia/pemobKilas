import 'package:flutter/material.dart';

import '../../theme/home_colors.dart';
import '../../theme/home_shadows.dart';
import '../../theme/home_text_styles.dart';

const double _kHorizontalPadding = 12;

const double _kVerticalPadding = 6;

const double _kGap = 6;

const double _kIconSize = 16;

class UpvoteButton extends StatefulWidget {
  const UpvoteButton({
    super.key,
    required this.initialCount,
    this.initialIsUpvoted = false,
    this.onChanged,
    this.cooldownDuration = const Duration(seconds: 2),
    this.onCooldownTriggered,
  });

  final int initialCount;

  final bool initialIsUpvoted;

  final void Function(bool isUpvoted, int count)? onChanged;

  final Duration cooldownDuration;

  final VoidCallback? onCooldownTriggered;

  @override
  State<UpvoteButton> createState() => _UpvoteButtonState();
}

class _UpvoteButtonState extends State<UpvoteButton> {
  late bool _isUpvoted;
  late int _count;
  DateTime? _lastTapTime;

  @override
  void initState() {
    super.initState();
    _isUpvoted = widget.initialIsUpvoted;
    _count = widget.initialCount;
  }

  @override
  void didUpdateWidget(covariant UpvoteButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialIsUpvoted != widget.initialIsUpvoted ||
        oldWidget.initialCount != widget.initialCount) {
      _isUpvoted = widget.initialIsUpvoted;
      _count = widget.initialCount;
    }
  }

  void _toggle() {
    final now = DateTime.now();

    if (_lastTapTime != null &&
        now.difference(_lastTapTime!) < widget.cooldownDuration) {
      widget.onCooldownTriggered?.call();
      return;
    }

    _lastTapTime = now;

    setState(() {
      _isUpvoted = !_isUpvoted;
      _count += _isUpvoted ? 1 : -1;
    });
    widget.onChanged?.call(_isUpvoted, _count);
  }

  @override
  Widget build(BuildContext context) {
    final backgroundColor = _isUpvoted
        ? HomeColors.primaryContainer
        : HomeColors.surfaceSubtle;
    final foregroundColor = _isUpvoted
        ? HomeColors.onPrimary
        : HomeColors.onSurfaceVariant;
    final shadows = _isUpvoted ? HomeShadows.sm : <BoxShadow>[];

    return GestureDetector(
      onTap: _toggle,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(
          horizontal: _kHorizontalPadding,
          vertical: _kVerticalPadding,
        ),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(9999),
          boxShadow: shadows,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.arrow_upward, size: _kIconSize, color: foregroundColor),
            const SizedBox(width: _kGap),
            Text(
              '$_count',
              style: HomeTextStyles.labelMd.copyWith(
                fontWeight: FontWeight.w700,
                color: foregroundColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
