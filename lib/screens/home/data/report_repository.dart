import 'package:flutter/foundation.dart';

import '../../../services/report_api_service.dart';
import '../models/report_model.dart';

/// Filter feed laporan yang dikirim ke `GET /api/reports`.
/// Dipakai bersama oleh Beranda dan layar Cari & Filter.
class ReportFilter {
  const ReportFilter({this.category, this.query, this.sort, this.from});

  /// `kondisi_kampus` / `informasi_penting`; null = semua kategori.
  final String? category;

  /// Kata kunci (judul, keterangan, nama lokasi).
  final String? query;

  /// `terbaru` (default) / `terpopuler`.
  final String? sort;

  /// Batas awal rentang waktu; null = semua waktu.
  final DateTime? from;

  /// Tanpa filter: semua laporan, terbaru di atas.
  static const none = ReportFilter();

  bool get isActive =>
      category != null ||
      (query != null && query!.isNotEmpty) ||
      (sort != null && sort != 'terbaru') ||
      from != null;
}

/// Singleton repository that holds the live list of reports.
///
/// Home dan pencarian laporan berbagi feed ini. Peta dan profil publik
/// mengambil data sendiri agar tidak dibatasi filter/paginasi feed.
typedef ReportPageLoader = Future<ReportPage> Function({
  String? category,
  String? q,
  String? sort,
  DateTime? from,
  required int page,
  required int limit,
});

class ReportRepository extends ChangeNotifier {
  ReportRepository._({ReportPageLoader? loadPage})
    : _loadPage = loadPage ?? ReportApiService.getReports;

  @visibleForTesting
  factory ReportRepository.forTesting({required ReportPageLoader loadPage}) =>
      ReportRepository._(loadPage: loadPage);

  final ReportPageLoader _loadPage;
  int _generation = 0;
  int _contentRevision = 0;
  int get contentRevision => _contentRevision;

  static final ReportRepository _instance = ReportRepository._();

  /// Access the shared repository instance.
  static ReportRepository get instance => _instance;

  /// Jumlah laporan per pengambilan (infinite scroll).
  static const int pageSize = 20;

  List<ReportModel> _reports = [];

  // ── State paginasi feed ──
  int _page = 0;
  bool _hasMore = true;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasLoadedOnce = false;
  String? _loadMoreError;

  // Filter yang sedang dipakai; halaman berikutnya memakai filter yang sama.
  ReportFilter _filter = ReportFilter.none;
  int? _totalCount;

  /// Unmodifiable view of the current reports.
  List<ReportModel> get reports => List.unmodifiable(_reports);

  /// Sedang memuat halaman pertama (buka Home / pull-to-refresh).
  bool get isLoading => _isLoading;

  /// Sedang memuat halaman berikutnya (scroll mentok bawah).
  bool get isLoadingMore => _isLoadingMore;

  /// Masih ada laporan lama yang belum dimuat.
  bool get hasMore => _hasMore;

  /// Halaman pertama sudah pernah berhasil dimuat dari server.
  bool get hasLoadedOnce => _hasLoadedOnce;

  /// Pesan error terakhir saat memuat halaman berikutnya (null jika tidak ada).
  String? get loadMoreError => _loadMoreError;

  /// Filter yang sedang aktif pada feed.
  ReportFilter get activeFilter => _filter;

  /// Jumlah seluruh laporan yang cocok dengan filter aktif (dari server).
  int? get totalCount => _totalCount;

  /// Number of reports.
  int get length => _reports.length;

  /// Get a report by its list index.
  ReportModel operator [](int index) => _reports[index];

  /// Update a report at [index] and notify listeners.
  void updateAt(int index, ReportModel report) {
    if (index < 0 || index >= _reports.length) return;
    _reports[index] = report;
    notifyListeners();
  }

  /// Update a report by its [id] and notify listeners.
  void updateById(String id, ReportModel report) {
    final index = _reports.indexWhere((r) => r.id == id);
    if (index != -1) {
      _reports[index] = report;
      notifyListeners();
    }
  }

  /// Tambahkan laporan baru di urutan teratas (paling baru).
  void addReport(ReportModel report) {
    _reports.insert(0, report);
    _contentRevision += 1;
    notifyListeners();
  }

  /// Hapus laporan secara lokal berdasarkan [id] dan beritahu seluruh listener.
  void deleteById(String id) {
    final index = _reports.indexWhere((r) => r.id == id);
    if (index != -1) {
      _reports.removeAt(index);
    }
    _contentRevision += 1;
    notifyListeners();
  }

  /// Find the index of a report by its [id]. Returns -1 if not found.
  int indexById(String id) => _reports.indexWhere((r) => r.id == id);

  /// Mencari satu laporan berdasarkan [id], atau `null` jika tidak ada di cache lokal.
  ReportModel? findById(String id) {
    final idx = indexById(id);
    return idx != -1 ? _reports[idx] : null;
  }

  // ── Integrasi REST API Backend KILAS ───────────────────────────────────────

  /// Memuat ulang feed dari halaman 1 (buka Home, pull-to-refresh, atau filter
  /// berubah). Tanpa [filter], filter yang sedang aktif tetap dipakai.
  ///
  /// Melempar [ReportException] jika gagal; daftar lama tetap dipertahankan.
  Future<bool> refresh({ReportFilter? filter}) async {
    final generation = ++_generation;
    final nextFilter = filter ?? _filter;
    _isLoading = true;
    _isLoadingMore = false;
    _loadMoreError = null;
    notifyListeners();
    try {
      final result = await _loadPage(
        category: nextFilter.category,
        q: nextFilter.query,
        sort: nextFilter.sort,
        from: nextFilter.from,
        page: 1,
        limit: pageSize,
      );
      if (generation != _generation) return false;
      // Filter baru menjadi aktif hanya setelah permintaan berhasil.
      _filter = nextFilter;
      _reports = List<ReportModel>.from(result.items);
      _totalCount = result.total;
      _page = 1;
      _hasMore = result.hasMore;
      _hasLoadedOnce = true;
      return true;
    } catch (_) {
      if (generation != _generation) return false;
      rethrow;
    } finally {
      if (generation == _generation) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    if (_isLoading || _isLoadingMore || !_hasMore || !_hasLoadedOnce) return;
    final generation = _generation;
    final filter = _filter;
    final nextPage = _page + 1;
    _isLoadingMore = true;
    _loadMoreError = null;
    notifyListeners();
    try {
      final result = await _loadPage(
        category: filter.category,
        q: filter.query,
        sort: filter.sort,
        from: filter.from,
        page: nextPage,
        limit: pageSize,
      );
      if (generation != _generation) return;
      final existingIds = _reports.map((r) => r.id).toSet();
      _reports.addAll(result.items.where((r) => existingIds.add(r.id)));
      _page = nextPage;
      _totalCount = result.total;
      _hasMore = result.hasMore;
    } catch (e) {
      if (generation == _generation) _loadMoreError = e.toString();
    } finally {
      if (generation == _generation) {
        _isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  /// FR-A1: Mengirim dan mengunggah laporan baru ke backend.
  Future<ReportModel> submitNewReport({
    required String title,
    required String description,
    required String category,
    required double latitude,
    required double longitude,
    String? locationName,
    required List<String> mediaPaths,
  }) async {
    final report = await ReportApiService.createReport(
      title: title,
      description: description,
      category: category,
      latitude: latitude,
      longitude: longitude,
      locationName: locationName,
      mediaPaths: mediaPaths,
    );

    // Sisipkan langsung ke daftar lokal paling atas
    _reports.insert(0, report);
    _contentRevision += 1;
    notifyListeners();
    return report;
  }

  /// FR-A2: Mengedit laporan sendiri di backend.
  Future<ReportModel> editReport({
    required String reportId,
    String? title,
    String? description,
    String? category,
  }) async {
    // Media tidak dapat diubah saat edit (hanya teks & kategori).
    final updated = await ReportApiService.updateReport(
      reportId: reportId,
      title: title,
      description: description,
      category: category,
    );

    _contentRevision += 1;
    updateById(reportId, updated);
    notifyListeners();
    return updated;
  }

  /// FR-A3: Menghapus laporan sendiri dari backend.
  Future<void> removeReport(String reportId) async {
    await ReportApiService.deleteReport(reportId);
    deleteById(reportId);
  }

  /// FR-A5 & FR-A8: Sinkronisasi status Upvote ke backend (dengan optimistic UI update).
  Future<bool> syncUpvote(String id, bool isUpvoted, int count) async {
    // 1. Optimistic update (UI responsif seketika)
    final idx = indexById(id);
    if (idx != -1) {
      updateAt(
        idx,
        _reports[idx].copyWith(isUpvoted: isUpvoted, upvoteCount: count),
      );
    }

    try {
      // 2. Kirim toggle ke backend
      final res = await ReportApiService.toggleUpvote(id);
      _contentRevision += 1;
      final currentIndex = indexById(id);
      if (currentIndex != -1) {
        updateAt(
          currentIndex,
          _reports[currentIndex].copyWith(
            isUpvoted: res.isUpvoted,
            upvoteCount: res.upvoteCount,
          ),
        );
      } else {
        notifyListeners();
      }
      return true;
    } catch (_) {
      // Jika request API gagal, rollback ke nilai sebelumnya
      final currentIndex = indexById(id);
      if (currentIndex != -1) {
        updateAt(
          currentIndex,
          _reports[currentIndex].copyWith(
            isUpvoted: !isUpvoted,
            upvoteCount: count + (isUpvoted ? -1 : 1),
          ),
        );
      }
      return false;
    }
  }

  /// FR-A6: Sinkronisasi status Bookmark ke backend (dengan optimistic UI update).
  Future<bool> syncBookmark(String id, bool isBookmarked) async {
    final idx = indexById(id);
    if (idx != -1) {
      updateAt(idx, _reports[idx].copyWith(isBookmarked: isBookmarked));
    }

    try {
      final res = await ReportApiService.toggleBookmark(id);
      final currentIndex = indexById(id);
      if (currentIndex != -1) {
        updateAt(
          currentIndex,
          _reports[currentIndex].copyWith(isBookmarked: res),
        );
      }
      return true;
    } catch (_) {
      final currentIndex = indexById(id);
      if (currentIndex != -1) {
        updateAt(
          currentIndex,
          _reports[currentIndex].copyWith(isBookmarked: !isBookmarked),
        );
      }
      return false;
    }
  }

  /// FR-A7: Mengambil koleksi bookmark dari backend untuk grid profil.
  Future<List<ReportModel>> fetchBookmarks() async {
    try {
      final remoteBookmarks = await ReportApiService.getBookmarks();
      // Tandai juga laporan terkait di feed lokal sebagai isBookmarked: true
      for (final b in remoteBookmarks) {
        final idx = indexById(b.id);
        if (idx != -1) {
          _reports[idx] = _reports[idx].copyWith(isBookmarked: true);
        }
      }
      notifyListeners();
      return remoteBookmarks;
    } catch (_) {
      // Fallback: kembalikan laporan lokal yang memiliki flag isBookmarked
      return _reports.where((r) => r.isBookmarked).toList();
    }
  }
}
