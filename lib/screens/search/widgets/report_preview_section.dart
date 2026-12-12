import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../theme/app_palette.dart';
import '../../../theme/app_radius.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/home_colors.dart';
import '../../../widgets/home/upvote_button.dart';
import '../../../widgets/home/video_player_box.dart';
import '../../home/models/report_model.dart';
import '../../home/report_detail_screen.dart';
import '../models/search_filter_models.dart';
import '../view_models/report_filter_view_model.dart';

/// Pratinjau laporan yang cocok dengan filter yang sedang diterapkan (FR-B3).
class ReportPreviewSection extends StatelessWidget {
  const ReportPreviewSection({
    super.key,
    required this.viewModel,
    required this.onVoteTooFast,
  });

  final ReportFilterViewModel viewModel;
  final VoidCallback onVoteTooFast;

  @override
  Widget build(BuildContext context) {
    final previewItems = viewModel.results.take(100).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Pratinjau hasil',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppPalette.textPrimary(context),
                ),
              ),
              Text(
                '${viewModel.totalCount} ditemukan',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: HomeColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Results card
          if (previewItems.isEmpty)
            const _EmptyResult()
          else
            Container(
              decoration: BoxDecoration(
                color: AppPalette.surface(context),
                borderRadius: BorderRadius.circular(AppRadius.large),
                border: Border.all(
                  color: AppPalette.divider(context),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppPalette.isDark(context)
                        ? Colors.black26
                        : const Color(0x0D000000),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  for (int i = 0; i < previewItems.length; i++) ...[
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Divider(
                          height: 1,
                          color: AppPalette.divider(context),
                        ),
                      ),
                    _ResultItem(
                      item: previewItems[i],
                      viewModel: viewModel,
                      onVoteTooFast: onVoteTooFast,
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyResult extends StatelessWidget {
  const _EmptyResult();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40),
      decoration: BoxDecoration(
        color: AppPalette.surfaceSubtle(context),
        borderRadius: BorderRadius.circular(AppRadius.large),
      ),
      child: Column(
        children: [
          Icon(
            Icons.search_off,
            color: AppPalette.textSecondary(context),
            size: 40,
          ),
          const SizedBox(height: 8),
          Text(
            'Tidak ada laporan ditemukan',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppPalette.textPrimary(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Coba ubah kata kunci atau filter lalu tekan Terapkan',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: AppPalette.textSecondary(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultItem extends StatelessWidget {
  const _ResultItem({
    required this.item,
    required this.viewModel,
    required this.onVoteTooFast,
  });

  final SearchResultItem item;
  final ReportFilterViewModel viewModel;
  final VoidCallback onVoteTooFast;

  Future<void> _openDetail(BuildContext context) async {
    final report = item.report;
    if (report == null) return;
    final updated = await Navigator.push<ReportModel>(
      context,
      MaterialPageRoute(builder: (_) => ReportDetailScreen(report: report)),
    );
    if (updated != null && context.mounted) viewModel.updateReport(updated);
  }

  @override
  Widget build(BuildContext context) {
    final isCondition = item.category == ReportCategory.kondisiKampus;
    final statusColor = isCondition
        ? HomeColors.statusCondition
        : HomeColors.primary;

    return InkWell(
      onTap: () => _openDetail(context),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Thumbnail
            _Thumbnail(item: item, statusColor: statusColor),
            const SizedBox(width: 12),
            // Text content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppPalette.textPrimary(context),
                      letterSpacing: 0.14,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on,
                        size: 11,
                        color: AppPalette.textSecondary(context),
                      ),
                      const SizedBox(width: 2),
                      Flexible(
                        child: Text(
                          item.location,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: AppPalette.textSecondary(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppPalette.textSecondary(context),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        item.timeAgo,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppPalette.textSecondary(context),
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // Upvote button (reusable modular component with anti-spam cooldown)
            UpvoteButton(
              initialCount: item.upvoteCount,
              initialIsUpvoted: item.isUpvoted,
              onChanged: (isUpvoted, count) =>
                  viewModel.upvote(item, isUpvoted, count),
              onCooldownTriggered: onVoteTooFast,
            ),
          ],
        ),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.item, required this.statusColor});

  final SearchResultItem item;
  final Color statusColor;

  @override
  Widget build(BuildContext context) {
    final hasMedia = item.imageUrl.isNotEmpty;
    final isNetwork =
        item.imageUrl.startsWith('http://') ||
        item.imageUrl.startsWith('https://');
    final isVideo = isVideoMedia(item.imageUrl);
    final isCondition = item.category == ReportCategory.kondisiKampus;

    Widget mediaContent;
    if (!hasMedia) {
      mediaContent = _CategoryFallback(isCondition: isCondition);
    } else if (isVideo) {
      mediaContent = Container(
        width: 48,
        height: 48,
        color: const Color(0xFF0F172A),
        child: const Center(
          child: Icon(
            Icons.play_circle_fill_rounded,
            color: Colors.white,
            size: 24,
          ),
        ),
      );
    } else if (isNetwork) {
      mediaContent = Image.network(
        item.imageUrl,
        width: 48,
        height: 48,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _CategoryFallback(isCondition: isCondition),
      );
    } else {
      mediaContent = kIsWeb
          ? Image.network(
              item.imageUrl,
              width: 48,
              height: 48,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  _CategoryFallback(isCondition: isCondition),
            )
          : Image.file(
              File(item.imageUrl),
              width: 48,
              height: 48,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  _CategoryFallback(isCondition: isCondition),
            );
    }

    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.small),
          child: SizedBox(width: 48, height: 48, child: mediaContent),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: statusColor,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(6),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryFallback extends StatelessWidget {
  const _CategoryFallback({required this.isCondition});

  final bool isCondition;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      color: isCondition ? HomeColors.conditionBg : HomeColors.bgBlue100,
      child: Center(
        child: Icon(
          isCondition ? Icons.apartment_rounded : Icons.campaign_rounded,
          color: isCondition ? HomeColors.conditionBorder : HomeColors.primary,
          size: 22,
        ),
      ),
    );
  }
}
