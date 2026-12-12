import 'package:flutter/foundation.dart';

import '../../../database/search_history_dao.dart';
import '../../home/data/report_repository.dart';
import '../../home/models/report_model.dart';
import '../../profile/data/user_profile_repository.dart';
import '../../profile/models/user_profile_model.dart';
import '../data/search_history_repository.dart';
import '../models/search_filter_models.dart';

/// Hasil menekan "Terapkan filter".
enum FilterApplyStatus {
  applied,

  /// Belum ada kategori yang dipilih; tidak ada permintaan yang dikirim.
  noCategory,

  /// Server gagal dihubungi; filter sebelumnya tetap dipakai.
  failed,

  /// Tergantikan oleh permintaan feed yang lebih baru.
  superseded,
}

/// State tab "Laporan Kampus" pada layar Cari & Filter (FR-B3).
///
/// Pilihan pengguna disimpan sebagai draft dan baru berlaku setelah [apply].
/// Hasilnya dibaca dari [ReportRepository], feed yang sama dengan Beranda.
class ReportFilterViewModel extends ChangeNotifier {
  ReportFilterViewModel({
    required this._history,
    SearchFilterResult? initial,
    ReportRepository? reports,
    this._profiles,
  }) : _reports = reports ?? ReportRepository.instance,
       _categories = {
         ...initial?.categories ?? SearchFilterResult.defaultCategories,
       },
       _sortMode = initial?.sortMode ?? SortMode.terbaru,
       _timeRange = initial?.timeRange ?? TimeRange.semua {
    _readResults();
    _reports.addListener(_onReportsChanged);
    _history.addListener(notifyListeners);
    _history.load(SearchHistoryType.laporan);
  }

  final SearchHistoryRepository _history;
  final ReportRepository _reports;
  final UserProfileRepository? _profiles;
  bool _disposed = false;

  final Set<ReportCategory> _categories;
  SortMode _sortMode;
  TimeRange _timeRange;
  bool _isApplying = false;
  List<SearchResultItem> _results = const [];
  SearchFilterResult? _appliedResult;

  SortMode get sortMode => _sortMode;
  TimeRange get timeRange => _timeRange;
  bool get isApplying => _isApplying;

  /// Laporan pada feed yang sedang aktif (sudah difilter server).
  List<SearchResultItem> get results => _results;

  /// Jumlah seluruh laporan yang cocok menurut server.
  int get totalCount => _reports.totalCount ?? _results.length;

  /// Filter terakhir yang berhasil diterapkan di layar ini; null jika belum
  /// ada, sehingga Beranda tidak menampilkan pesan "Filter diterapkan".
  SearchFilterResult? get appliedResult => _appliedResult;

  List<SearchHistoryEntry> get history =>
      _history.entries(SearchHistoryType.laporan);

  bool isSelected(ReportCategory category) => _categories.contains(category);

  int countOf(ReportCategory category) =>
      _results.where((item) => item.category == category).length;

  // ── Draft ──────────────────────────────────────────────────────────────

  void toggleCategory(ReportCategory category) {
    if (!_categories.remove(category)) _categories.add(category);
    notifyListeners();
  }

  void selectSort(SortMode mode) {
    _sortMode = mode;
    notifyListeners();
  }

  void selectTimeRange(TimeRange range) {
    _timeRange = range;
    notifyListeners();
  }

  /// Mengembalikan draft ke bawaan. Hasil yang tampil tidak berubah sampai
  /// filter diterapkan lagi.
  void reset() {
    _categories
      ..clear()
      ..addAll(SearchFilterResult.defaultCategories);
    _sortMode = SortMode.terbaru;
    _timeRange = TimeRange.semua;
    notifyListeners();
  }

  // ── Penerapan ──────────────────────────────────────────────────────────

  /// Mengirim draft dan [query] ke server. Feed Beranda ikut terfilter.
  Future<FilterApplyStatus> apply(String query) async {
    if (_categories.isEmpty) return FilterApplyStatus.noCategory;

    SearchFilterResult snapshot(int count) => SearchFilterResult(
      query: query.trim(),
      categories: Set.of(_categories),
      sortMode: _sortMode,
      timeRange: _timeRange,
      resultCount: count,
    );
    final draft = snapshot(0);

    _isApplying = true;
    notifyListeners();
    var status = FilterApplyStatus.failed;
    try {
      final applied = await _reports.refresh(filter: draft.toReportFilter());
      status = applied
          ? FilterApplyStatus.applied
          : FilterApplyStatus.superseded;
    } catch (_) {
      // Status tetap `failed`; layar yang menampilkan pesannya.
    }
    if (_disposed) return status;

    _isApplying = false;
    if (status == FilterApplyStatus.applied) {
      _appliedResult = draft.withCount(_reports.totalCount ?? _reports.length);
      _readResults();
      _history.add(SearchHistoryType.laporan, draft.query);
    }
    notifyListeners();
    return status;
  }

  // ── Hasil ──────────────────────────────────────────────────────────────

  /// Mengirim upvote dari kartu hasil ke server, sama seperti di Beranda.
  Future<bool> upvote(SearchResultItem item, bool isUpvoted, int count) {
    if (isUpvoted) {
      (_profiles ?? UserProfileRepository.instance).addActivity(
        actionType: ActivityActionType.upvote,
        title: 'Memberikan Upvote',
        description:
            'Upvote pada laporan '
            '"${item.title.isEmpty ? 'Laporan Kampus' : item.title}"',
        reportId: item.id,
      );
    }
    return _reports.syncUpvote(item.id, isUpvoted, count);
  }

  /// Menyalin perubahan dari layar detail ke feed.
  void updateReport(ReportModel report) =>
      _reports.updateById(report.id, report);

  Future<void> removeHistory(SearchHistoryEntry entry) =>
      _history.remove(SearchHistoryType.laporan, entry);

  Future<void> clearHistory() => _history.clear(SearchHistoryType.laporan);

  void _onReportsChanged() {
    _readResults();
    notifyListeners();
  }

  void _readResults() {
    final now = DateTime.now();
    _results = [
      for (final report in _reports.reports)
        SearchResultItem.fromReport(report, now),
    ];
  }

  @override
  void dispose() {
    _disposed = true;
    _reports.removeListener(_onReportsChanged);
    _history.removeListener(notifyListeners);
    super.dispose();
  }
}
