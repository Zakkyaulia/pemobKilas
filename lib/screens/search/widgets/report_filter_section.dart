import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../theme/app_palette.dart';
import '../../../theme/app_radius.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/home_colors.dart';
import '../models/search_filter_models.dart';
import '../view_models/report_filter_view_model.dart';

/// Pilihan filter laporan: kategori, urutan, dan rentang waktu (FR-B3).
class ReportFilterSection extends StatelessWidget {
  const ReportFilterSection({super.key, required this.viewModel});

  final ReportFilterViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CategorySection(viewModel: viewModel),
        const SizedBox(height: 24),
        _SortSection(viewModel: viewModel),
        const SizedBox(height: 24),
        _TimeRangeSection(viewModel: viewModel),
      ],
    );
  }
}

class _CategorySection extends StatelessWidget {
  const _CategorySection({required this.viewModel});

  final ReportFilterViewModel viewModel;

  @override
  Widget build(BuildContext context) {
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
                'Kategori',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppPalette.textPrimary(context),
                ),
              ),
              Text(
                'Pilih satu atau keduanya',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  color: AppPalette.textSecondary(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Kondisi Kampus card
          _CategoryCard(
            isSelected: viewModel.isSelected(ReportCategory.kondisiKampus),
            iconBgColor: HomeColors.conditionBg,
            iconWidget: Icon(
              Icons.location_on_outlined,
              color: HomeColors.conditionBorder,
              size: 20,
            ),
            title: 'Kondisi Kampus',
            badgeCount: viewModel.countOf(ReportCategory.kondisiKampus),
            badgeLabel: 'aktif',
            badgeBgColor: HomeColors.conditionBg,
            badgeTextColor: HomeColors.conditionText,
            description: 'Fasilitas rusak, jalan berlubang, pohon\ntumbang, lampu padam.',
            onTap: () => viewModel.toggleCategory(ReportCategory.kondisiKampus),
          ),
          const SizedBox(height: 12),

          // Informasi Penting card
          _CategoryCard(
            isSelected: viewModel.isSelected(ReportCategory.informasiPenting),
            iconBgColor: HomeColors.bgBlue100,
            iconWidget: Icon(
              Icons.campaign_outlined,
              color: HomeColors.primary,
              size: 20,
            ),
            title: 'Informasi Penting',
            badgeCount: viewModel.countOf(ReportCategory.informasiPenting),
            badgeLabel: 'aktif',
            badgeBgColor: HomeColors.bgBlue100,
            badgeTextColor: HomeColors.primaryDeep,
            description:
                'Barang hilang/ditemukan, pengumuman,\ndan informasi sivitas.',
            onTap: () =>
                viewModel.toggleCategory(ReportCategory.informasiPenting),
          ),
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.isSelected,
    required this.iconBgColor,
    required this.iconWidget,
    required this.title,
    required this.badgeCount,
    required this.badgeLabel,
    required this.badgeBgColor,
    required this.badgeTextColor,
    required this.description,
    required this.onTap,
  });

  final bool isSelected;
  final Color iconBgColor;
  final Widget iconWidget;
  final String title;
  final int badgeCount;
  final String badgeLabel;
  final Color badgeBgColor;
  final Color badgeTextColor;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppPalette.surface(context),
          borderRadius: BorderRadius.circular(AppRadius.medium),
          border: Border.all(
            color: isSelected
                ? HomeColors.primary
                : AppPalette.divider(context),
            width: 1.5,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Icon circle
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconBgColor,
                borderRadius: BorderRadius.circular(AppRadius.small),
              ),
              child: Center(child: iconWidget),
            ),
            const SizedBox(width: 12),
            // Texts
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppPalette.textPrimary(context),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Badge count
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: badgeBgColor,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                        child: Text(
                          '$badgeCount $badgeLabel',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: badgeTextColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: AppPalette.textSecondary(context),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Checkbox
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: isSelected ? HomeColors.primary : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected
                      ? HomeColors.primary
                      : HomeColors.outlineVariant,
                  width: 1.5,
                ),
              ),
              child: isSelected
                  ? const Center(
                      child: Icon(
                        Icons.check,
                        color: HomeColors.onPrimary,
                        size: 16,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _SortSection extends StatelessWidget {
  const _SortSection({required this.viewModel});

  final ReportFilterViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Urutkan',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppPalette.textPrimary(context),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: AppPalette.surfaceSubtle(context),
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
            child: Row(
              children: [
                // Terbaru
                Expanded(
                  child: _SortChip(
                    icon: Icons.access_time,
                    label: 'Terbaru',
                    isSelected: viewModel.sortMode == SortMode.terbaru,
                    onTap: () => viewModel.selectSort(SortMode.terbaru),
                  ),
                ),
                // Upvote terbanyak
                Expanded(
                  child: _SortChip(
                    icon: Icons.arrow_upward,
                    label: 'Upvote terbanyak',
                    isSelected: viewModel.sortMode == SortMode.upvoteTerbanyak,
                    onTap: () => viewModel.selectSort(SortMode.upvoteTerbanyak),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SortChip extends StatelessWidget {
  const _SortChip({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: isSelected ? AppPalette.surface(context) : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.full),
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected
                    ? HomeColors.primary
                    : AppPalette.textSecondary(context),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isSelected
                      ? HomeColors.primary
                      : AppPalette.textSecondary(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeRangeSection extends StatelessWidget {
  const _TimeRangeSection({required this.viewModel});

  final ReportFilterViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Rentang waktu',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppPalette.textPrimary(context),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _TimeChip(
                label: 'Hari ini',
                isSelected: viewModel.timeRange == TimeRange.hariIni,
                onTap: () => viewModel.selectTimeRange(TimeRange.hariIni),
              ),
              const SizedBox(width: 8),
              _TimeChip(
                label: '7 hari',
                isSelected: viewModel.timeRange == TimeRange.tujuhHari,
                onTap: () => viewModel.selectTimeRange(TimeRange.tujuhHari),
              ),
              const SizedBox(width: 8),
              _TimeChip(
                label: 'Bulan ini',
                isSelected: viewModel.timeRange == TimeRange.bulanIni,
                onTap: () => viewModel.selectTimeRange(TimeRange.bulanIni),
              ),
              const SizedBox(width: 8),
              _TimeChip(
                label: 'Semua',
                isSelected: viewModel.timeRange == TimeRange.semua,
                onTap: () => viewModel.selectTimeRange(TimeRange.semua),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimeChip extends StatelessWidget {
  const _TimeChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 40,
          decoration: BoxDecoration(
            color: isSelected
                ? HomeColors.primary
                : AppPalette.surface(context),
            borderRadius: BorderRadius.circular(AppRadius.full),
            border: isSelected
                ? null
                : Border.all(color: AppPalette.divider(context), width: 1.5),
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isSelected
                    ? HomeColors.onPrimary
                    : AppPalette.textSecondary(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
