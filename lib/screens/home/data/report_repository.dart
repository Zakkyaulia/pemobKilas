import 'package:flutter/foundation.dart';

import '../../../database/bookmark_cache_dao.dart';
import '../../../database/feed_cache_dao.dart';
import '../../../services/report_api_service.dart';
import '../../../widgets/map/report_geo_data.dart';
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
  ReportRepository._({
    ReportPageLoader? loadPage,
    this._cache,
    this._bookmarkCache,
  }) : _loadPage = loadPage ?? ReportApiService.getReports {
    if (_cache != null) addListener(_saveToCache);
  }

  @visibleForTesting
  factory ReportRepository.forTesting({
    required ReportPageLoader loadPage,
    FeedCacheDao? cache,
    BookmarkCacheDao? bookmarkCache,
  }) => ReportRepository._(
    loadPage: loadPage,
    cache: cache,
    bookmarkCache: bookmarkCache,
  );

  final ReportPageLoader _loadPage;

  /// Salinan halaman pertama Timeline di SQLite (null = tanpa cache).
  final FeedCacheDao? _cache;

  /// Salinan koleksi Bookmark akun aktif di SQLite (null = tanpa cache).
  final BookmarkCacheDao? _bookmarkCache;
  int _generation = 0;
  int _contentRevision = 0;
  int get contentRevision => _contentRevision;

  static final ReportRepository _instance = ReportRepository._(
    cache: FeedCacheDao(),
    bookmarkCache: BookmarkCacheDao(),
  );

  /// Access the shared repository instance.
  static ReportRepository get instance => _instance;

  /// Jumlah laporan per pengambilan (infinite scroll).
  static const int pageSize = 20;

  List<ReportModel> _reports = [];
  List<ReportModel> _bookmarks = [];
  bool _hasLoadedBookmarks = false;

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

  // ── State cache Timeline (mode offline) ──
  DateTime? _cachedAt;
  DateTime? _lastSyncedAt;
  bool _lastRefreshFailed = false;
  List<ReportModel> _savedReports = const [];
  Future<void> _cacheQueue = Future.value();
  int _cacheSession = 0;

  /// Unmodifiable view of the current reports.
  List<ReportModel> get reports => List.unmodifiable(_reports);

  /// Koleksi laporan yang dibookmark pengguna (FR-A7), didukung cache SQLite.
  List<ReportModel> get bookmarks {
    if (_hasLoadedBookmarks) {
      return List.unmodifiable(_bookmarks);
    }
    return List.unmodifiable(_reports.where((r) => r.isBookmarked));
  }

  /// Sedang memuat halaman pertama (buka Home / pull-to-refresh).
  bool get isLoading => _isLoading;

  /// Sedang memuat halaman berikutnya (scroll mentok bawah).
  bool get isLoadingMore => _isLoadingMore;

  /// Masih ada laporan lama yang belum dimuat.
  bool get hasMore => _hasMore;

  /// Halaman pertama sudah pernah berhasil dimuat dari server.
  bool get hasLoadedOnce => _hasLoadedOnce;

  /// Laporan yang tampil berasal dari SQLite, belum dari server.
  bool get isFromCache => _cachedAt != null;

  /// Kapan data cache yang sedang tampil diambil dari server.
  DateTime? get cachedAt => _cachedAt;

  /// Tampilkan keterangan "data terakhir": server gagal dihubungi dan yang
  /// terlihat hanya salinan dari cache.
  bool get isShowingStaleCache => isFromCache && _lastRefreshFailed;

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
    var changed = false;
    final index = _reports.indexWhere((r) => r.id == id);
    if (index != -1) {
      _reports[index] = report;
      changed = true;
    }
    final bookmarkIndex = _bookmarks.indexWhere((r) => r.id == id);
    if (bookmarkIndex != -1) {
      if (report.isBookmarked) {
        _bookmarks[bookmarkIndex] = report;
      } else {
        _bookmarks.removeAt(bookmarkIndex);
      }
      changed = true;
    }
    if (changed) notifyListeners();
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
    _bookmarks.removeWhere((r) => r.id == id);
    final bookmarkCache = _bookmarkCache;
    if (bookmarkCache != null) {
      _cacheQueue = _cacheQueue.then((_) => bookmarkCache.remove(id));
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

  /// FR-B1: menampilkan Timeline terakhir dari SQLite selagi menunggu server.
  /// Tidak melakukan apa pun jika feed sudah terisi.
  Future<void> loadCached() async {
    if (_cache == null || _hasLoadedOnce || _reports.isNotEmpty) return;
    final session = _cacheSession;
    final cached = await _cache.load();
    if (cached == null || cached.reports.isEmpty) return;
    // Data server sudah tiba lebih dulu, atau pengguna sudah logout.
    if (_hasLoadedOnce || _reports.isNotEmpty || session != _cacheSession) {
      return;
    }
    _reports = List.of(cached.reports);
    _cachedAt = cached.cachedAt;
    notifyListeners();
  }

  /// Menyimpan halaman pertama Timeline setiap kali isinya berubah (hasil
  /// refresh, upvote, bookmark, edit, hapus). Hasil filter dan data yang masih
  /// berasal dari cache tidak disimpan.
  void _saveToCache() {
    final syncedAt = _lastSyncedAt;
    if (!_hasLoadedOnce || syncedAt == null || _filter.isActive) return;
    final firstPage = _reports.take(pageSize).toList();
    if (listEquals(firstPage, _savedReports)) return;
    _savedReports = firstPage;
    _cacheQueue = _cacheQueue.then((_) => _cache!.replace(firstPage, syncedAt));
  }

  /// Menunggu penulisan cache yang sedang berjalan.
  @visibleForTesting
  Future<void> get pendingCacheWrites => _cacheQueue;

  /// FR-A7: menampilkan koleksi Bookmark terakhir dari SQLite selagi menunggu
  /// server atau saat perangkat offline.
  Future<void> loadCachedBookmarks() async {
    if (_bookmarkCache == null || _hasLoadedBookmarks) return;
    final session = _cacheSession;
    final cached = await _bookmarkCache.load();
    if (cached.isEmpty || _hasLoadedBookmarks || session != _cacheSession) {
      return;
    }
    _bookmarks = List.of(cached);
    _hasLoadedBookmarks = true;
    notifyListeners();
  }

  /// Mengosongkan Timeline dan cache-nya saat logout, agar akun berikutnya
  /// tidak melihat status upvote/bookmark milik akun sebelumnya.
  Future<void> resetOnLogout() {
    _generation += 1;
    _cacheSession += 1;
    _reports = [];
    _bookmarks = [];
    _hasLoadedBookmarks = false;
    _page = 0;
    _hasMore = true;
    _isLoading = false;
    _isLoadingMore = false;
    _hasLoadedOnce = false;
    _loadMoreError = null;
    _filter = ReportFilter.none;
    _totalCount = null;
    _cachedAt = null;
    _lastSyncedAt = null;
    _lastRefreshFailed = false;
    _savedReports = const [];
    final cache = _cache;
    if (cache != null) _cacheQueue = _cacheQueue.then((_) => cache.clear());
    final bookmarkCache = _bookmarkCache;
    if (bookmarkCache != null) {
      _cacheQueue = _cacheQueue.then((_) => bookmarkCache.clear());
    }
    notifyListeners();
    return _cacheQueue;
  }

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
      _cachedAt = null;
      _lastSyncedAt = DateTime.now();
      _lastRefreshFailed = false;
      return true;
    } catch (_) {
      if (generation != _generation) return false;
      _lastRefreshFailed = true;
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

  // ── Pengambilan di luar feed (tidak mengubah daftar Timeline) ─────────────

  /// FR-B2: seluruh titik laporan untuk Peta, tidak dibatasi filter feed.
  Future<List<ReportGeoData>> fetchMapReports() =>
      ReportApiService.getMapReports();

  /// Satu laporan lengkap dari server.
  Future<ReportModel> fetchById(String id) =>
      ReportApiService.getReportById(id);

  /// FR-B4: laporan milik satu pengguna untuk Profil Publik.
  Future<ReportPage> fetchByUser({
    required String userId,
    required int page,
    required int limit,
  }) => ReportApiService.getReports(userId: userId, page: page, limit: limit);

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

  /// FR-A6: Sinkronisasi status Bookmark ke backend (dengan optimistic UI update
  /// dan sinkronisasi cache SQLite `bookmark_cache`).
  Future<bool> syncBookmark(String id, bool isBookmarked) async {
    final idx = indexById(id);
    final existingBookmarkIdx = _bookmarks.indexWhere((r) => r.id == id);
    final previousBookmarkedReport =
        existingBookmarkIdx != -1 ? _bookmarks[existingBookmarkIdx] : null;
    final sourceReport = idx != -1 ? _reports[idx] : previousBookmarkedReport;

    // 1. Optimistic update pada feed & daftar bookmark lokal
    if (idx != -1) {
      _reports[idx] = _reports[idx].copyWith(isBookmarked: isBookmarked);
    }
    if (isBookmarked && sourceReport != null) {
      _bookmarks.removeWhere((r) => r.id == id);
      _bookmarks.insert(0, sourceReport.copyWith(isBookmarked: true));
      _hasLoadedBookmarks = true;
    } else if (!isBookmarked) {
      _bookmarks.removeWhere((r) => r.id == id);
    }
    notifyListeners();

    try {
      // 2. Kirim toggle ke backend
      final res = await ReportApiService.toggleBookmark(id);
      final currentIndex = indexById(id);
      final latestReport =
          currentIndex != -1 ? _reports[currentIndex] : sourceReport;

      if (currentIndex != -1) {
        _reports[currentIndex] = _reports[currentIndex].copyWith(
          isBookmarked: res,
        );
      }
      if (res && latestReport != null) {
        final bookmarkedCopy = latestReport.copyWith(isBookmarked: true);
        _bookmarks.removeWhere((r) => r.id == id);
        _bookmarks.insert(0, bookmarkedCopy);
        _hasLoadedBookmarks = true;
        final bookmarkCache = _bookmarkCache;
        if (bookmarkCache != null) {
          _cacheQueue = _cacheQueue.then(
            (_) => bookmarkCache.upsert(bookmarkedCopy),
          );
        }
      } else if (!res) {
        _bookmarks.removeWhere((r) => r.id == id);
        final bookmarkCache = _bookmarkCache;
        if (bookmarkCache != null) {
          _cacheQueue = _cacheQueue.then((_) => bookmarkCache.remove(id));
        }
      }
      notifyListeners();
      return true;
    } catch (_) {
      // Rollback state lokal jika request API gagal
      final currentIndex = indexById(id);
      if (currentIndex != -1) {
        _reports[currentIndex] = _reports[currentIndex].copyWith(
          isBookmarked: !isBookmarked,
        );
      }
      if (!isBookmarked && previousBookmarkedReport != null) {
        _bookmarks.removeWhere((r) => r.id == id);
        _bookmarks.insert(0, previousBookmarkedReport);
      } else if (isBookmarked) {
        _bookmarks.removeWhere((r) => r.id == id);
      }
      notifyListeners();
      return false;
    }
  }

  /// FR-A7: Mengambil koleksi bookmark dari backend untuk grid profil, lalu
  /// menyimpannya ke SQLite (`bookmark_cache`) agar tetap tersedia saat offline.
  Future<List<ReportModel>> fetchBookmarks() async {
    try {
      final remoteBookmarks = await ReportApiService.getBookmarks();
      final remoteIds = remoteBookmarks.map((b) => b.id).toSet();
      _bookmarks = remoteBookmarks
          .map((b) => b.copyWith(isBookmarked: true))
          .toList();
      _hasLoadedBookmarks = true;

      // Sinkronkan status isBookmarked pada feed lokal
      for (var i = 0; i < _reports.length; i++) {
        final inRemote = remoteIds.contains(_reports[i].id);
        if (_reports[i].isBookmarked != inRemote) {
          _reports[i] = _reports[i].copyWith(isBookmarked: inRemote);
        }
      }

      final bookmarkCache = _bookmarkCache;
      if (bookmarkCache != null) {
        final savedAt = DateTime.now();
        _cacheQueue = _cacheQueue.then(
          (_) => bookmarkCache.replace(_bookmarks, savedAt),
        );
      }
      notifyListeners();
      return List.unmodifiable(_bookmarks);
    } catch (_) {
      // Offline fallback: muat salinan terakhir dari SQLite jika belum di memori
      if (!_hasLoadedBookmarks && _bookmarkCache != null) {
        final cached = await _bookmarkCache.load();
        if (cached.isNotEmpty) {
          _bookmarks = List.of(cached);
          _hasLoadedBookmarks = true;
          notifyListeners();
          return List.unmodifiable(_bookmarks);
        }
      }
      if (_hasLoadedBookmarks) {
        return List.unmodifiable(_bookmarks);
      }
      return _reports.where((r) => r.isBookmarked).toList();
    }
  }
}
