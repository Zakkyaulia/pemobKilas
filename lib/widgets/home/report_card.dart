import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../theme/app_spacing.dart';
import '../../theme/home_text_styles.dart';
import 'report_media_gallery.dart';
import 'report_card_footer.dart';

const double _kTitleDescGap = 4;

const double _kSectionGap = 12;

class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    required this.header,
    required this.title,
    required this.description,
    this.imageUrl,
    this.media = const [],
    this.imageHeight = 224,
    this.aspectRatio,
    this.imageSemanticLabel,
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
    this.onTap,
  });

  final String? timestamp;

  final bool isEdited;

  final CrossAxisAlignment timestampAlignment;

  final Widget header;

  final String title;

  final String description;

  final String? imageUrl;

  final List<String> media;

  final double imageHeight;

  final double? aspectRatio;

  final String? imageSemanticLabel;

  final int upvoteCount;

  final bool isUpvoted;

  final bool isBookmarked;

  final void Function(bool isUpvoted, int count)? onUpvoteChanged;

  final VoidCallback? onUpvoteCooldown;

  final void Function(bool isBookmarked)? onBookmarkChanged;

  final VoidCallback? onSharePressed;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            const SizedBox(height: _kSectionGap),
            _TitleDescription(title: title, description: description),
            if (media.isNotEmpty || imageUrl != null) ...[
              const SizedBox(height: _kSectionGap),
              ReportMediaGallery(
                media: media.isNotEmpty ? media : [imageUrl!],
                aspectRatio: aspectRatio,
                singleImageHeight: imageHeight,
                semanticLabel: imageSemanticLabel,
              ),
            ],
            const SizedBox(height: _kSectionGap),
            ReportCardFooter(
              upvoteCount: upvoteCount,
              isUpvoted: isUpvoted,
              isBookmarked: isBookmarked,
              onUpvoteChanged: onUpvoteChanged,
              onUpvoteCooldown: onUpvoteCooldown,
              onBookmarkChanged: onBookmarkChanged,
              onSharePressed: onSharePressed,
              timestamp: timestamp,
              isEdited: isEdited,
              timestampAlignment: timestampAlignment,
            ),
          ],
        ),
      ),
    );
  }
}

class _TitleDescription extends StatelessWidget {
  const _TitleDescription({
    required this.title,
    required this.description,
  });

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: HomeTextStyles.headlineSm.copyWith(
            fontWeight: FontWeight.w700,
            color: AppPalette.textPrimary(context),
            height: 1.375,
          ),
        ),
        const SizedBox(height: _kTitleDescGap),
        Text(
          description,
          style: HomeTextStyles.bodyMd.copyWith(
            color: AppPalette.textSecondary(context),
            height: 1.625,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
