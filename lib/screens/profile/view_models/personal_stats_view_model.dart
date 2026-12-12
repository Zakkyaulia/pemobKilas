import 'package:flutter/foundation.dart';

import '../../../utils/command.dart';
import '../../../utils/result.dart';
import '../../home/data/report_repository.dart';
import '../../home/models/report_model.dart';
import '../data/user_profile_repository.dart';

/// Pilihan filter periode statistik pribadi (FR-17).
enum StatsPeriod {
  semuaWaktu('semua'),
  bulanIni('bulan'),
  mingguIni('minggu');

  const StatsPeriod(this.apiKey);

  /// Nilai parameter `period` pada `GET /api/users/me/stats`.
  final String apiKey;
}

typedef _Trend = ({String unit, List<String> labels, List<int> values});

/// State Dashboard "Kontribusi Saya" (FR-B6).
class PersonalStatsViewModel extends ChangeNotifier {
  PersonalStatsViewModel({
    UserProfileRepository? profiles,
    ReportRepository? reports,
  }) : _profiles = profiles ?? UserProfileRepository.instance,
       _reports = reports ?? ReportRepository.instance {
    _revision = _reports.contentRevision;
    _profiles.addListener(notifyListeners);
    _reports.addListener(_onReportsChanged);
    refresh();
  }

  final UserProfileRepository _profiles;
  final ReportRepository _reports;
  late int _revision;
  int _pending = 0;
  bool _disposed = false;
  StatsPeriod _period = StatsPeriod.semuaWaktu;

  StatsPeriod get period => _period;

  String get username => _profiles.profile.username.replaceAll('@', '');

  /// Command anti-double-tap untuk memuat ulang statistik periode aktif.
  late final Command0<PersonalStatsData?> refreshCommand =
      Command0<PersonalStatsData?>(_loadStatsResult);

  bool get isLoading =>
      _pending > 0 || refreshCommand.running || _profiles.isLoadingStats;

  /// Pesan gagal; null selama masih memuat.
  String? get error => isLoading ? null : _profiles.statsError;

  /// Statistik [period], atau null selama server belum pernah memberi data.
  ///
  /// Jika periode ini belum termuat tetapi daftar laporan sendiri sudah ada
  /// dari server, angkanya dihitung sementara dari daftar itu. Feed Timeline
  /// tidak dipakai karena hanya berisi sebagian laporan.
  PersonalStatsData? get stats {
    final loaded = _profiles.statsForPeriod(_period.apiKey);
    if (loaded != null) return loaded;
    if (!_profiles.hasLoadedStats) return null;
    return _estimateFrom(_profiles.myReports, DateTime.now());
  }

  /// Angka yang tampil masih hitungan sementara karena pembaruan gagal.
  bool get isStale =>
      error != null && _profiles.statsForPeriod(_period.apiKey) == null;

  Future<Result<PersonalStatsData?>> _loadStatsResult() async {
    await refresh();
    final err = _profiles.statsError;
    if (err != null) {
      return Result.error(Exception(err));
    }
    return Result.ok(stats);
  }

  Future<void> refresh() async {
    _pending += 1;
    try {
      await _profiles.fetchMyStats(period: _period.apiKey);
    } finally {
      _pending -= 1;
      if (!_disposed) notifyListeners();
    }
  }

  void selectPeriod(StatsPeriod period) {
    if (_period == period) return;
    _period = period;
    refresh();
    notifyListeners();
  }

  /// Memuat ulang saat ada laporan yang dibuat, diubah, dihapus, atau di-upvote.
  void _onReportsChanged() {
    if (_revision == _reports.contentRevision) return;
    _revision = _reports.contentRevision;
    refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    refreshCommand.dispose();
    _profiles.removeListener(notifyListeners);
    _reports.removeListener(_onReportsChanged);
    super.dispose();
  }

  // ── Hitungan sementara ───────────────────────────────────────────────────

  PersonalStatsData _estimateFrom(List<ReportModel> reports, DateTime now) {
    final inPeriod = reports
        .where((r) => _isInPeriod(r, _period, now))
        .toList();
    int upvotesOf(List<ReportModel> items) =>
        items.fold(0, (sum, r) => sum + r.upvoteCount);
    final infoCount = inPeriod
        .where((r) => ReportCategories.isImportantInfo(r.badgeLabel))
        .length;
    final trend = _buildTrend(
      period: _period,
      filteredReports: inPeriod,
      now: now,
    );
    ReportModel? top;
    for (final report in inPeriod) {
      if (top == null || report.upvoteCount > top.upvoteCount) top = report;
    }

    return PersonalStatsData(
      period: _period.apiKey,
      allTimeReports: reports.length,
      allTimeUpvotes: upvotesOf(reports),
      totalReports: inPeriod.length,
      reportsThisMonth: reports
          .where((r) => _isInPeriod(r, StatsPeriod.bulanIni, now))
          .length,
      totalUpvotesReceived: upvotesOf(inPeriod),
      kondisiKampusCount: inPeriod.length - infoCount,
      informasiPentingCount: infoCount,
      trendUnit: trend.unit,
      trendLabels: trend.labels,
      trendValues: trend.values,
      topReport: top,
    );
  }

  /// Minggu dan bulan memakai kalender berjalan. Laporan tanpa tanggal selalu
  /// diikutsertakan.
  bool _isInPeriod(ReportModel r, StatsPeriod period, DateTime now) {
    if (r.createdAt == null) return true;
    final d = r.createdAt!;
    switch (period) {
      case StatsPeriod.semuaWaktu:
        return true;
      case StatsPeriod.bulanIni:
        return d.year == now.year && d.month == now.month;
      case StatsPeriod.mingguIni:
        final today = DateTime(now.year, now.month, now.day);
        final startOfWeek = today.subtract(Duration(days: now.weekday - 1));
        final endOfWeek = startOfWeek.add(const Duration(days: 7));
        final reportDate = DateTime(d.year, d.month, d.day);
        return !reportDate.isBefore(startOfWeek) &&
            reportDate.isBefore(endOfWeek);
    }
  }

  static const List<String> _dayLabels = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  static const List<String> _monthLabels = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  /// Menyusun titik grafik upvote: per hari, per tanggal, atau per bulan (2-12).
  _Trend _buildTrend({
    required StatsPeriod period,
    required List<ReportModel> filteredReports,
    required DateTime now,
  }) {
    // 'YYYY-MM-DD' -> total upvote laporan yang dibuat pada tanggal itu
    final Map<String, int> dailyUpvotes = {};
    for (final r in filteredReports) {
      final d = r.createdAt ?? now;
      final key =
          '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';
      dailyUpvotes[key] = (dailyUpvotes[key] ?? 0) + r.upvoteCount;
    }

    final today = DateTime(now.year, now.month, now.day);

    switch (period) {
      case StatsPeriod.mingguIni:
        // Rentang Senin (hari 1) s/d Minggu (hari 7) minggu kalender berjalan
        final startOfWeek = today.subtract(Duration(days: now.weekday - 1));
        final values = List<int>.filled(7, 0);
        for (var i = 0; i < 7; i++) {
          final targetDate = startOfWeek.add(Duration(days: i));
          final key =
              '${targetDate.year.toString().padLeft(4, '0')}-'
              '${targetDate.month.toString().padLeft(2, '0')}-'
              '${targetDate.day.toString().padLeft(2, '0')}';
          values[i] = dailyUpvotes[key] ?? 0;
        }
        return (
          unit: 'Hari',
          labels: List<String>.from(_dayLabels),
          values: values,
        );

      case StatsPeriod.bulanIni:
        // Bulan kalender berjalan per tanggal (1 s/d 28/29/30/31 sesuai bulan berjalan)
        final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
        final values = List<int>.filled(daysInMonth, 0);

        for (var day = 1; day <= daysInMonth; day++) {
          final key =
              '${now.year.toString().padLeft(4, '0')}-'
              '${now.month.toString().padLeft(2, '0')}-'
              '${day.toString().padLeft(2, '0')}';
          values[day - 1] = dailyUpvotes[key] ?? 0;
        }

        return (
          unit: 'Tanggal',
          labels: List<String>.generate(daysInMonth, (i) => '${i + 1}'),
          values: values,
        );

      case StatsPeriod.semuaWaktu:
        final endMonth = DateTime(now.year, now.month);
        var startMonth = endMonth;
        for (final r in filteredReports) {
          final d = r.createdAt ?? now;
          final m = DateTime(d.year, d.month);
          if (m.isBefore(startMonth)) startMonth = m;
        }
        var count =
            (endMonth.year - startMonth.year) * 12 +
            endMonth.month -
            startMonth.month +
            1;
        if (count > 12) {
          count = 12;
          startMonth = DateTime(endMonth.year, endMonth.month - 11);
        }
        if (count < 2) {
          count = 2;
          startMonth = DateTime(endMonth.year, endMonth.month - 1);
        }

        final values = List<int>.filled(count, 0);
        dailyUpvotes.forEach((dateKey, upvoteCount) {
          final parts = dateKey.split('-');
          if (parts.length == 3) {
            final y = int.tryParse(parts[0]) ?? now.year;
            final m = int.tryParse(parts[1]) ?? now.month;
            final idx = (y - startMonth.year) * 12 + m - startMonth.month;
            if (idx >= 0 && idx < count) {
              values[idx] += upvoteCount;
            }
          }
        });

        return (
          unit: 'Bulan',
          labels: List<String>.generate(count, (i) {
            final m = DateTime(startMonth.year, startMonth.month + i);
            return _monthLabels[m.month - 1];
          }),
          values: values,
        );
    }
  }
}
