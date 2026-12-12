import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_palette.dart';
import '../../theme/app_spacing.dart';
import '../../theme/home_colors.dart';
import '../../theme/home_text_styles.dart';
import '../../widgets/profile/report_thumbnail.dart';
import '../home/models/report_model.dart';
import '../home/report_detail_screen.dart';
import '../report/create_report_screen.dart';
import 'data/user_profile_repository.dart';
import 'view_models/personal_stats_view_model.dart';
import 'widgets/upvote_line_chart_painter.dart';

/// Warna aksen upvote yang sudah dipakai di app (hijau emerald).
const Color _kUpvoteGreen = Color(0xFF10B981);

/// Warna aksen amber untuk kartu laporan terpopuler.
const Color _kAmber = Color(0xFFF59E0B);

/// Halaman Dashboard "Kontribusi Saya" (FR-17 & FR-B6).
///
/// Ringkasan kontribusi mahasiswa (bukan halaman analitik):
/// 1. Filter Periode ("Minggu Ini", "Bulan Ini", "Semua Waktu").
/// 2. Kartu metrik: Laporan Terbit & Total Upvote.
/// 3. Grafik garis upvote diterima per hari/minggu/bulan (mengikuti filter).
/// 4. Distribusi kategori ringkas (Kondisi Kampus vs Informasi Penting).
/// 5. Laporan Terpopuler Saya (navigasi ke detail laporan).
class PersonalStatsDashboardScreen extends StatefulWidget {
  const PersonalStatsDashboardScreen({super.key, this.viewModel});

  /// Opsional: injeksi [PersonalStatsViewModel] untuk pengujian widget.
  final PersonalStatsViewModel? viewModel;

  @override
  State<PersonalStatsDashboardScreen> createState() =>
      _PersonalStatsDashboardScreenState();
}

class _PersonalStatsDashboardScreenState
    extends State<PersonalStatsDashboardScreen> {
  late final PersonalStatsViewModel _viewModel =
      widget.viewModel ?? PersonalStatsViewModel();

  @override
  void dispose() {
    if (widget.viewModel == null) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final isDark = AppPalette.isDark(context);

    return Scaffold(
      backgroundColor: AppPalette.canvas(context),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          final stats = _viewModel.stats;
          final error = _viewModel.error;

          return Stack(
            children: [
              // ── Scrollable Body Konten ─────────────────────────────
              Positioned.fill(
                child: RefreshIndicator(
                  edgeOffset: topPadding + 64,
                  onRefresh: _viewModel.refresh,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      topPadding + 64 + 16,
                      AppSpacing.lg,
                      32,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_viewModel.isLoading)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 12),
                            child: LinearProgressIndicator(minHeight: 2),
                          ),
                        // Angka hanya ditampilkan jika berasal dari server.
                        if (stats == null) ...[
                          if (error != null)
                            _buildStatsErrorState(context, isDark, error)
                          else if (!_viewModel.isLoading)
                            _buildNewUserEmptyState(context, isDark),
                        ] else if (!_viewModel.isLoading &&
                            stats.allTimeReports == 0)
                          _buildNewUserEmptyState(context, isDark)
                        else ...[
                          // Periode ini gagal diperbarui: angkanya mungkin
                          // belum yang terbaru.
                          if (_viewModel.isStale)
                            _buildStatsStaleBanner(context, error!),
                          // 1. Selector Periode Waktu
                          _buildPeriodSelector(context, isDark),

                          const SizedBox(height: 12),

                          // 2. Kartu Metrik Utama
                          _buildPrimaryMetrics(
                            context: context,
                            isDark: isDark,
                            totalReports: stats.totalReports,
                            totalUpvotes: stats.totalUpvotesReceived,
                            reportsThisMonth: stats.reportsThisMonth,
                          ),

                          const SizedBox(height: 12),

                          // 3. Grafik Upvote Diterima
                          _buildUpvoteChartCard(
                            context: context,
                            isDark: isDark,
                            stats: stats,
                          ),

                          const SizedBox(height: 12),

                          // 4. Distribusi Kategori (ringkas)
                          _buildCategoryRatioSection(
                            context: context,
                            isDark: isDark,
                            conditionCount: stats.kondisiKampusCount,
                            infoCount: stats.informasiPentingCount,
                            total: stats.totalReports,
                          ),

                          const SizedBox(height: 16),

                          // 5. Laporan Terpopuler Saya
                          _buildMostUpvotedReportCard(
                            context: context,
                            isDark: isDark,
                            topReport: stats.topReport,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // ── Frosted-Glass App Bar Header ───────────────────────
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    child: Container(
                      height: topPadding + 64,
                      color: AppPalette.surface(context).withValues(
                        alpha: isDark ? 0.85 : 0.90,
                      ),
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  size: 20,
                                ),
                                tooltip: 'Kembali',
                                color: AppPalette.textPrimary(context),
                                onPressed: () => Navigator.pop(context),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Kontribusi Saya',
                                      style: HomeTextStyles.headlineSm.copyWith(
                                        color: AppPalette.textPrimary(context),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      'Dashboard Kontribusi @${_viewModel.username}',
                                      style: HomeTextStyles.labelSm.copyWith(
                                        color:
                                            AppPalette.textSecondary(context),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ═════════════════════════════════════════════════════════════════════════
  // Komponen Sub-Widgets
  // ═════════════════════════════════════════════════════════════════════════

  /// Ditampilkan saat statistik belum pernah berhasil dimuat dari backend.
  Widget _buildStatsErrorState(
    BuildContext context,
    bool isDark,
    String message,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
      decoration: BoxDecoration(
        color: AppPalette.surface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.divider(context), width: 1),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFFDC2626).withValues(alpha: 0.15)
                  : const Color(0xFFFEF2F2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.cloud_off_rounded,
              color: Color(0xFFDC2626),
              size: 28,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: HomeTextStyles.bodyMd.copyWith(
              color: AppPalette.textPrimary(context),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Statistik belum bisa ditampilkan. Periksa koneksi, lalu coba lagi.',
            textAlign: TextAlign.center,
            style: HomeTextStyles.bodySm.copyWith(
              color: AppPalette.textSecondary(context),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: _viewModel.refresh,
              style: FilledButton.styleFrom(
                backgroundColor: HomeColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              label: const Text(
                'Coba lagi',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Banner kecil saat statistik periode terpilih gagal diperbarui.
  Widget _buildStatsStaleBanner(BuildContext context, String message) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          child: Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: Color(0xFF92400E),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$message Angka mungkin belum terbaru.',
                  style: HomeTextStyles.bodySm.copyWith(
                    color: const Color(0xFF92400E),
                  ),
                ),
              ),
              TextButton(
                onPressed: _viewModel.refresh,
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNewUserEmptyState(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
      decoration: BoxDecoration(
        color: AppPalette.surface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.divider(context), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF2563EB).withValues(alpha: 0.15)
                  : const Color(0xFFEFF6FF),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.campaign_rounded,
              color: Color(0xFF2563EB),
              size: 28,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Belum ada laporan. Buat laporan pertamamu.',
            textAlign: TextAlign.center,
            style: HomeTextStyles.bodyMd.copyWith(
              color: AppPalette.textPrimary(context),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const CreateReportScreen(),
                  ),
                );
              },
              style: FilledButton.styleFrom(
                backgroundColor: HomeColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.add_rounded, color: Colors.white),
              label: Text(
                'Buat Laporan',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodSelector(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppPalette.surface(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppPalette.divider(context), width: 1),
      ),
      child: Row(
        children: [
          _buildPeriodChip(
            label: 'Minggu Ini',
            period: StatsPeriod.mingguIni,
            isDark: isDark,
          ),
          _buildPeriodChip(
            label: 'Bulan Ini',
            period: StatsPeriod.bulanIni,
            isDark: isDark,
          ),
          _buildPeriodChip(
            label: 'Semua Waktu',
            period: StatsPeriod.semuaWaktu,
            isDark: isDark,
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodChip({
    required String label,
    required StatsPeriod period,
    required bool isDark,
  }) {
    final isSelected = _viewModel.period == period;

    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: 'Filter periode $label',
        child: GestureDetector(
          onTap: () => _viewModel.selectPeriod(period),
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected
                  ? (isDark ? const Color(0xFF1D4ED8) : HomeColors.primary)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: HomeColors.primary.withValues(alpha: 0.25),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected
                    ? Colors.white
                    : AppPalette.textSecondary(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPrimaryMetrics({
    required BuildContext context,
    required bool isDark,
    required int totalReports,
    required int totalUpvotes,
    required int reportsThisMonth,
  }) {
    return Row(
      children: [
        Expanded(
          child: _buildMetricTile(
            context: context,
            isDark: isDark,
            title: 'Laporan Terbit',
            value: '$totalReports',
            unit: _viewModel.period == StatsPeriod.semuaWaktu
                ? '+$reportsThisMonth bulan ini'
                : 'laporan',
            icon: Icons.campaign_rounded,
            iconColor: const Color(0xFF2563EB),
            iconBg: const Color(0xFFEFF6FF),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildMetricTile(
            context: context,
            isDark: isDark,
            title: 'Total Upvote',
            value: '$totalUpvotes',
            unit: 'dari mahasiswa lain',
            icon: Icons.arrow_upward_rounded,
            iconColor: _kUpvoteGreen,
            iconBg: const Color(0xFFECFDF5),
          ),
        ),
      ],
    );
  }

  Widget _buildMetricTile({
    required BuildContext context,
    required bool isDark,
    required String title,
    required String value,
    required String unit,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: AppPalette.surface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.divider(context), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: HomeTextStyles.labelSm.copyWith(
                    color: AppPalette.textSecondary(context),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: isDark ? iconColor.withValues(alpha: 0.15) : iconBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 16),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppPalette.textPrimary(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            unit,
            style: HomeTextStyles.labelSm.copyWith(
              color: AppPalette.textSecondary(context),
              fontSize: 11,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildUpvoteChartCard({
    required BuildContext context,
    required bool isDark,
    required PersonalStatsData stats,
  }) {
    final isEmpty = stats.trendValues.every((v) => v == 0);
    final semanticsPoints = List<String>.generate(
      stats.trendValues.length,
      (i) => '${stats.trendLabels[i]}: ${stats.trendValues[i]}',
    ).join(', ');

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: AppPalette.surface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.divider(context), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'UPVOTE DITERIMA PER ${stats.trendUnit.toUpperCase()}',
            style: HomeTextStyles.labelSm.copyWith(
              letterSpacing: 0.8,
              color: AppPalette.textSecondary(context),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            label: 'Grafik garis upvote diterima per ${stats.trendUnit.toLowerCase()}. '
                '${isEmpty ? 'Belum ada upvote pada periode ini.' : semanticsPoints}',
            child: ExcludeSemantics(
              child: SizedBox(
                height: 130,
                width: double.infinity,
                child: CustomPaint(
                  painter: UpvoteLineChartPainter(
                    values: stats.trendValues,
                    labels: stats.trendLabels,
                    lineColor: _kUpvoteGreen,
                    gridColor: AppPalette.divider(context),
                    pointFillColor: AppPalette.surface(context),
                    labelStyle: HomeTextStyles.labelSm.copyWith(
                      color: AppPalette.textSecondary(context),
                      fontSize: 10,
                    ),
                    valueStyle: HomeTextStyles.labelSm.copyWith(
                      color: _kUpvoteGreen,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (isEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Belum ada upvote pada periode ini',
              style: HomeTextStyles.labelSm.copyWith(
                color: AppPalette.textSecondary(context),
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCategoryRatioSection({
    required BuildContext context,
    required bool isDark,
    required int conditionCount,
    required int infoCount,
    required int total,
  }) {
    final conditionPct = total > 0 ? (conditionCount / total) : 0.0;
    final infoPct = total > 0 ? (infoCount / total) : 0.0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppPalette.surface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.divider(context), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'DISTRIBUSI KATEGORI',
                style: HomeTextStyles.labelSm.copyWith(
                  letterSpacing: 0.8,
                  color: AppPalette.textSecondary(context),
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Total $total laporan',
                style: HomeTextStyles.labelSm.copyWith(
                  color: AppPalette.textSecondary(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Stacked Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 12,
              color: AppPalette.divider(context),
              child: Row(
                children: [
                  if (conditionCount > 0)
                    Expanded(
                      flex: conditionCount,
                      child: Container(
                        color: HomeColors.statusCondition,
                      ),
                    ),
                  if (infoCount > 0)
                    Expanded(
                      flex: infoCount,
                      child: Container(
                        color: HomeColors.primary,
                      ),
                    ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Legenda dua kolom
          Row(
            children: [
              Expanded(
                child: _buildLegendItem(
                  context: context,
                  color: HomeColors.statusCondition,
                  label: 'Kondisi Kampus',
                  detail:
                      '$conditionCount laporan (${(conditionPct * 100).toStringAsFixed(0)}%)',
                ),
              ),
              Expanded(
                child: _buildLegendItem(
                  context: context,
                  color: HomeColors.primary,
                  label: 'Informasi Penting',
                  detail:
                      '$infoCount laporan (${(infoPct * 100).toStringAsFixed(0)}%)',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLegendItem({
    required BuildContext context,
    required Color color,
    required String label,
    required String detail,
  }) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: HomeTextStyles.bodySm.copyWith(
                  color: AppPalette.textPrimary(context),
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                detail,
                style: HomeTextStyles.labelSm.copyWith(
                  color: AppPalette.textSecondary(context),
                  fontSize: 11,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMostUpvotedReportCard({
    required BuildContext context,
    required bool isDark,
    required ReportModel? topReport,
  }) {
    final cardDecoration = BoxDecoration(
      color: AppPalette.surface(context),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: _kAmber.withValues(alpha: 0.5),
        width: 1.5,
      ),
      boxShadow: [
        BoxShadow(
          color: _kAmber.withValues(alpha: isDark ? 0.15 : 0.06),
          blurRadius: 10,
          offset: const Offset(0, 3),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'LAPORAN TERPOPULER SAYA',
          style: HomeTextStyles.labelSm.copyWith(
            letterSpacing: 0.8,
            color: AppPalette.textSecondary(context),
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        if (topReport == null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: cardDecoration,
            child: Text(
              'Belum ada laporan pada periode ini.',
              style: HomeTextStyles.bodySm.copyWith(
                color: AppPalette.textSecondary(context),
              ),
            ),
          )
        else
          Semantics(
            button: true,
            label:
                'Laporan terpopuler: ${topReport.title ?? 'Laporan Tanpa Judul'}, ${topReport.upvoteCount} upvote. Ketuk untuk membuka detail.',
            child: GestureDetector(
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ReportDetailScreen(report: topReport),
                  ),
                );
                if (mounted) _viewModel.refresh();
              },
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: cardDecoration,
                child: Row(
                  children: [
                    // Thumbnail gambar laporan jika ada
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: topReport.imageUrl != null
                            ? ReportThumbnail(source: topReport.imageUrl!, isCondition: topReport.badgeLabel == 'Kondisi Kampus')
                            : Container(
                                color: HomeColors.surfaceVariant,
                                child: const Icon(
                                  Icons.campaign_rounded,
                                  color: HomeColors.primary,
                                  size: 28,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            topReport.title ?? 'Laporan Tanpa Judul',
                            style: HomeTextStyles.labelLg.copyWith(
                              color: AppPalette.textPrimary(context),
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on,
                                size: 13,
                                color: HomeColors.primary,
                              ),
                              const SizedBox(width: 3),
                              Expanded(
                                child: Text(
                                  topReport.locationName ?? 'UNAND',
                                  style: HomeTextStyles.labelSm.copyWith(
                                    color: AppPalette.textSecondary(context),
                                    fontSize: 11,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.arrow_upward_rounded,
                          size: 18,
                          color: _kUpvoteGreen,
                        ),
                        Text(
                          '${topReport.upvoteCount}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: _kUpvoteGreen,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
