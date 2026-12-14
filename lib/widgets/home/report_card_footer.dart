import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../theme/app_spacing.dart';
import '../../theme/home_text_styles.dart';
import 'bookmark_button.dart';
import 'share_button.dart';
import 'upvote_button.dart';

const double _kActionGap = 4;

class ReportCardFooter extends StatelessWidget {
  const ReportCardFooter({
    super.key,
    required this.upvoteCount,
    this.isUpvoted = false,
    this.isBookmarked = false,
    this.onUpvoteChanged,
    this.onUpvoteCooldown,
    this.onBookmarkChanged,
    this.onSharePressed,
    this.timestamp,
    this.isEdited = false,
    this.timestampAlignment = CrossAxisAlignment.start,
  });

  final int upvoteCount;

  final bool isUpvoted;

  final bool isBookmarked;

  final void Function(bool isUpvoted, int count)? onUpvoteChanged;

  final VoidCallback? onUpvoteCooldown;

  final void Function(bool isBookmarked)? onBookmarkChanged;

  final VoidCallback? onSharePressed;

  final String? timestamp;

  final bool isEdited;

  final CrossAxisAlignment timestampAlignment;

  @override
  Widget build(BuildContext context) {
    final cleanTimestamp = timestamp?.replaceAll(RegExp(r'\s*•?\s*\(diedit\)'), '').trim();
    final hasEditedMarker = isEdited || (timestamp != null && timestamp!.contains('(diedit)'));

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: timestampAlignment,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              UpvoteButton(
                initialCount: upvoteCount,
                initialIsUpvoted: isUpvoted,
                onChanged: onUpvoteChanged,
                onCooldownTriggered: onUpvoteCooldown,
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BookmarkButton(
                    initialIsBookmarked: isBookmarked,
                    onChanged: onBookmarkChanged,
                  ),
                  const SizedBox(width: _kActionGap),
                  ShareButton(onPressed: onSharePressed),
                ],
              ),
            ],
          ),
          if (cleanTimestamp != null && cleanTimestamp.isNotEmpty) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 2, right: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.access_time_rounded,
                    size: 13,
                    color: AppPalette.textSecondary(context),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    cleanTimestamp,
                    style: HomeTextStyles.labelSm.copyWith(
                      color: AppPalette.textSecondary(context),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (hasEditedMarker) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: AppPalette.surfaceSubtle(context),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: AppPalette.divider(context),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.edit_outlined,
                            size: 10,
                            color: AppPalette.textSecondary(context),
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'diedit',
                            style: HomeTextStyles.labelSm.copyWith(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: AppPalette.textSecondary(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
