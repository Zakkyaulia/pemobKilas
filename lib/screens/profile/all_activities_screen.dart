import 'dart:ui';

import 'package:flutter/material.dart';

import '../../services/report_api_service.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_spacing.dart';
import '../../theme/home_colors.dart';
import '../../theme/home_shadows.dart';
import '../../theme/home_text_styles.dart';
import '../../utils/time_utils.dart';
import '../home/data/report_repository.dart';
import '../home/report_detail_screen.dart';
import 'data/user_profile_repository.dart';
import 'models/user_profile_model.dart';

/// Halaman penuh untuk melihat seluruh riwayat aktivitas pribadi (FR-C5).
///
/// Mendukung:
/// - Filter jenis aktivitas: Semua, Buat Laporan, Edit Laporan, Hapus Laporan, Upvote, Bookmark
/// - Filter tanggal: Semua Waktu, Hari Ini, 7 Hari Terakhir, 30 Hari Terakhir, Pilih Tanggal Kustom
/// - Hapus item aktivitas satuan (swipe atau tombol hapus) & Hapus Riwayat keseluruhan
/// - Navigasi ke [ReportDetailScreen] atau pesan "Laporan ini telah dihapus"
class AllActivitiesScreen extends StatefulWidget {
  const AllActivitiesScreen({super.key});

  @override
  State<AllActivitiesScreen> createState() => _AllActivitiesScreenState();
}

class _AllActivitiesScreenState extends State<AllActivitiesScreen> {
  String _selectedType = 'Semua';
  String _selectedDateRange = 'Semua Waktu';
  DateTimeRange? _customRange;
  bool _isOpeningReport = false;

  static const List<String> _typeFilters = [
    'Semua',
    'Buat Laporan',
    'Edit Laporan',
    'Hapus Laporan',
    'Upvote',
    'Bookmark',
  ];

  static const List<String> _dateFilters = [
    'Semua Waktu',
    'Hari Ini',
    '7 Hari Terakhir',
    '30 Hari Terakhir',
    'Pilih Tanggal Kustom',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reloadFromBackend();
    });
  }

  String? get _apiTypeParam {
    switch (_selectedType) {
      case 'Buat Laporan':
        return 'CREATE_REPORT';
      case 'Edit Laporan':
        return 'UPDATE_REPORT';
      case 'Hapus Laporan':
        return 'DELETE_REPORT';
      case 'Upvote':
        return 'UPVOTE_REPORT';
      case 'Bookmark':
        return 'BOOKMARK_REPORT';
      default:
        return null;
    }
  }

  (DateTime?, DateTime?) get _resolvedDateBounds {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (_selectedDateRange) {
      case 'Hari Ini':
        return (today, today);
      case '7 Hari Terakhir':
        return (today.subtract(const Duration(days: 6)), today);
      case '30 Hari Terakhir':
        return (today.subtract(const Duration(days: 29)), today);
      case 'Pilih Tanggal Kustom':
        if (_customRange != null) {
          return (_customRange!.start, _customRange!.end);
        }
        return (null, null);
      default:
        return (null, null);
    }
  }

  Future<void> _reloadFromBackend() async {
    final (start, end) = _resolvedDateBounds;
    await UserProfileRepository.instance.fetchMyActivities(
      type: _apiTypeParam,
      startDate: start,
      endDate: end,
    );
  }

  Future<void> _selectDateFilter(String label) async {
    if (label == 'Pilih Tanggal Kustom') {
      final now = DateTime.now();
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2024, 1, 1),
        lastDate: now,
        initialDateRange: _customRange ??
            DateTimeRange(
              start: now.subtract(const Duration(days: 7)),
              end: now,
            ),
        helpText: 'Pilih Rentang Tanggal Aktivitas',
        cancelText: 'Batal',
        confirmText: 'Terapkan',
        saveText: 'Terapkan',
      );
      if (picked == null) return;
      setState(() {
        _selectedDateRange = 'Pilih Tanggal Kustom';
        _customRange = picked;
      });
    } else {
      setState(() {
        _selectedDateRange = label;
      });
    }
    await _reloadFromBackend();
  }

  bool _matchesLocalFilters(ActivityLogItem item) {
    final typeMatch = switch (_selectedType) {
      'Buat Laporan' => item.actionType == ActivityActionType.buatLaporan,
      'Edit Laporan' => item.actionType == ActivityActionType.ubahLaporan,
      'Hapus Laporan' => item.actionType == ActivityActionType.hapusLaporan,
      'Upvote' => item.actionType == ActivityActionType.upvote,
      'Bookmark' => item.actionType == ActivityActionType.bookmark,
      _ => true,
    };
    if (!typeMatch) return false;

    final (start, end) = _resolvedDateBounds;
    if (start == null && end == null) return true;
    final local = item.timestamp.toLocal();
    final itemDay = DateTime(local.year, local.month, local.day);
    if (start != null && itemDay.isBefore(DateTime(start.year, start.month, start.day))) {
      return false;
    }
    if (end != null && itemDay.isAfter(DateTime(end.year, end.month, end.day))) {
      return false;
    }
    return true;
  }

  Future<void> _openActivityTarget(ActivityLogItem item) async {
    if (_isOpeningReport) return;
    final reportId = item.reportId;
    if (reportId == null || reportId.isEmpty) {
      _showInfoSnackBar('Laporan ini telah dihapus');
      return;
    }

    final cached = ReportRepository.instance.findById(reportId);
    if (cached != null) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ReportDetailScreen(report: cached)),
      );
      return;
    }

    setState(() => _isOpeningReport = true);
    try {
      final remote = await ReportApiService.getReportById(reportId);
      if (!mounted) return;
      setState(() => _isOpeningReport = false);
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ReportDetailScreen(report: remote)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isOpeningReport = false);
      _showInfoSnackBar('Laporan ini telah dihapus');
    }
  }

  void _showInfoSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: HomeTextStyles.labelMd.copyWith(color: Colors.white),
          ),
          backgroundColor: const Color(0xFF1E293B),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(AppSpacing.lg),
        ),
      );
  }

  void _confirmClearAll(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppPalette.surface(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Hapus Riwayat Aktivitas?',
          style: HomeTextStyles.headlineSm.copyWith(
            fontWeight: FontWeight.w700,
            color: AppPalette.textPrimary(context),
          ),
        ),
        content: Text(
          'Seluruh catatan log aktivitas pribadi Anda akan dihapus permanen.',
          style: HomeTextStyles.bodyMd.copyWith(
            color: AppPalette.textSecondary(context),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Batal',
              style: HomeTextStyles.labelMd.copyWith(
                color: AppPalette.textSecondary(context),
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final ok = await UserProfileRepository.instance.clearActivities();
              if (!context.mounted) return;
              _showInfoSnackBar(
                ok
                    ? 'Riwayat aktivitas berhasil dibersihkan.'
                    : 'Gagal menghapus riwayat dari server.',
              );
            },
            child: Text(
              'Hapus Riwayat',
              style: HomeTextStyles.labelMd.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateLabel(String filter) {
    if (filter == 'Pilih Tanggal Kustom' && _customRange != null) {
      final s = _customRange!.start;
      final e = _customRange!.end;
      return '${s.day}/${s.month}/${s.year} - ${e.day}/${e.month}/${e.year}';
    }
    return filter;
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final headerHeight = topPadding + 64;

    return Scaffold(
      backgroundColor: AppPalette.canvas(context),
      body: ListenableBuilder(
        listenable: UserProfileRepository.instance,
        builder: (context, _) {
          final repo = UserProfileRepository.instance;
          final activities =
              repo.activities.where(_matchesLocalFilters).toList();

          return Stack(
            children: [
              RefreshIndicator(
                edgeOffset: headerHeight,
                color: HomeColors.primaryContainer,
                onRefresh: _reloadFromBackend,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    headerHeight + 16,
                    AppSpacing.lg,
                    40,
                  ),
                  children: [
                    // Filter Jenis Aktivitas
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _typeFilters.map((cat) {
                          final isSelected = _selectedType == cat;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(cat),
                              labelStyle: HomeTextStyles.labelSm.copyWith(
                                color: isSelected
                                    ? Colors.white
                                    : AppPalette.textSecondary(context),
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                              selected: isSelected,
                              onSelected: (_) async {
                                setState(() => _selectedType = cat);
                                await _reloadFromBackend();
                              },
                              backgroundColor: AppPalette.surface(context),
                              selectedColor: HomeColors.primaryContainer,
                              checkmarkColor: Colors.white,
                              side: BorderSide(
                                color: isSelected
                                    ? HomeColors.primaryContainer
                                    : AppPalette.divider(context),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),

                    const SizedBox(height: 8),

                    // Filter Rentang Tanggal
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _dateFilters.map((dateLabel) {
                          final isSelected = _selectedDateRange == dateLabel;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ActionChip(
                              avatar: Icon(
                                dateLabel == 'Pilih Tanggal Kustom'
                                    ? Icons.date_range_rounded
                                    : Icons.calendar_today_rounded,
                                size: 14,
                                color: isSelected
                                    ? HomeColors.primaryContainer
                                    : AppPalette.textSecondary(context),
                              ),
                              label: Text(_formatDateLabel(dateLabel)),
                              labelStyle: HomeTextStyles.labelSm.copyWith(
                                color: isSelected
                                    ? HomeColors.primaryContainer
                                    : AppPalette.textSecondary(context),
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                              backgroundColor: isSelected
                                  ? HomeColors.primaryContainer
                                      .withValues(alpha: 0.1)
                                  : AppPalette.surface(context),
                              side: BorderSide(
                                color: isSelected
                                    ? HomeColors.primaryContainer
                                    : AppPalette.divider(context),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                              onPressed: () => _selectDateFilter(dateLabel),
                            ),
                          );
                        }).toList(),
                      ),
                    ),

                    const SizedBox(height: 16),

                    if (repo.isLoadingActivities && activities.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 60),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (activities.isEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 60),
                        alignment: Alignment.center,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.history_toggle_off_rounded,
                              size: 48,
                              color: AppPalette.textSecondary(context)
                                  .withValues(alpha: 0.5),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Belum Ada Catatan Riwayat',
                              style: HomeTextStyles.headlineSm.copyWith(
                                color: AppPalette.textPrimary(context),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Aktivitas buat/edit/hapus laporan, upvote, dan bookmark akan tercatat otomatis di sini.',
                              style: HomeTextStyles.bodySm.copyWith(
                                color: AppPalette.textSecondary(context),
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    else
                      ...activities
                          .map((item) => _buildActivityItem(context, item)),
                  ],
                ),
              ),

              // Header frosted glass
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    child: Container(
                      padding: EdgeInsets.only(top: topPadding),
                      decoration: BoxDecoration(
                        color: AppPalette.glassBackground(context),
                        boxShadow: HomeShadows.headerGlass,
                        border: Border(
                          bottom: BorderSide(color: AppPalette.divider(context)),
                        ),
                      ),
                      child: SizedBox(
                        height: 64,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg),
                          child: Row(
                            children: [
                              IconButton(
                                icon: const Icon(
                                    Icons.arrow_back_ios_new_rounded,
                                    size: 20),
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
                                      'Semua Riwayat Aktivitas',
                                      style: HomeTextStyles.headlineSm.copyWith(
                                        color: AppPalette.textPrimary(context),
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      'Total ${activities.length} aktivitas tercatat',
                                      style: HomeTextStyles.labelSm.copyWith(
                                        color:
                                            AppPalette.textSecondary(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (repo.activities.isNotEmpty)
                                TextButton.icon(
                                  onPressed: () => _confirmClearAll(context),
                                  icon: const Icon(
                                    Icons.delete_sweep_outlined,
                                    size: 16,
                                    color: Color(0xFFEF4444),
                                  ),
                                  label: Text(
                                    'Hapus Riwayat',
                                    style: HomeTextStyles.labelSm.copyWith(
                                      color: const Color(0xFFEF4444),
                                      fontWeight: FontWeight.w700,
                                    ),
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

  Widget _buildActivityItem(BuildContext context, ActivityLogItem item) {
    final iconBg = item.color.withValues(alpha: 0.12);
    final timeAgo = TimeUtils.formatTimeAgo(item.timestamp);

    return Dismissible(
      key: ValueKey('act_${item.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.only(right: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: const Color(0xFFEF4444).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444)),
      ),
      onDismissed: (_) => UserProfileRepository.instance.removeActivity(item.id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: AppPalette.surface(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppPalette.divider(context), width: 1),
        ),
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(item.icon, color: item.color, size: 20),
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  item.title,
                  style: HomeTextStyles.labelMd.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppPalette.textPrimary(context),
                  ),
                ),
              ),
              Text(
                timeAgo,
                style: HomeTextStyles.labelSm.copyWith(
                  fontSize: 11,
                  color: AppPalette.textSecondary(context),
                ),
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              item.description.isNotEmpty
                  ? item.description
                  : item.actionLabel,
              style: HomeTextStyles.bodySm.copyWith(
                color: AppPalette.textSecondary(context),
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          trailing: IconButton(
            tooltip: 'Hapus item aktivitas',
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: AppPalette.textSecondary(context).withValues(alpha: 0.6),
            ),
            onPressed: () =>
                UserProfileRepository.instance.removeActivity(item.id),
          ),
          onTap: () => _openActivityTarget(item),
        ),
      ),
    );
  }
}
