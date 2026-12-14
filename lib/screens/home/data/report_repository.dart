import 'package:flutter/foundation.dart';

import '../../../database/bookmark_cache_dao.dart';
import '../../../database/feed_cache_dao.dart';
import '../../../services/report_api_service.dart';
import '../../../widgets/map/report_geo_data.dart';
import '../models/report_model.dart';

class ReportFilter {
  const ReportFilter({this.category, this.query, this.sort, this.from});

  final String? category;

  final String? query;

  final String? sort;

  final DateTime? from;

  static const none = ReportFilter();

  bool get isActive =>
      category != null ||
      (query != null && query!.isNotEmpty) ||
      (sort != null && sort != 'terbaru') ||
      from != null;
}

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

  final FeedCacheDao? _cache;

  final BookmarkCacheDao? _bookmarkCache;
  int _generation = 0;
  int _contentRevision = 0;
  int get contentRevision => _contentRevision;

  static final ReportRepository _instance = ReportRepository._(
    cache: FeedCacheDao(),
    bookmarkCache: BookmarkCacheDao(),
  );

  static ReportRepository get instance => _instance;

  static const int pageSize = 20;

  List<ReportModel> _reports = [];
  List<ReportModel> _bookmarks = [];
  bool _hasLoadedBookmarks = false;

  int _page = 0;
  bool _hasMore = true;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasLoadedOnce = false;
  String? _loadMoreError;

  ReportFilter _filter = ReportFilter.none;
  int? _totalCount;

  DateTime? _cachedAt;
  DateTime? _lastSyncedAt;
  bool _lastRefreshFailed = false;
  List<ReportModel> _savedReports = const [];
  Future<void> _cacheQueue = Future.value();
  int _cacheSession = 0;

  List<ReportModel> get reports => List.unmodifiable(_reports);

  List<ReportModel> get bookmarks {
    if (_hasLoadedBookmarks) {
      return List.unmodifiable(_bookmarks);
    }
    return List.unmodifiable(_reports.where((r) => r.isBookmarked));
  }

  bool get isLoading => _isLoading;

  bool get isLoadingMore => _isLoadingMore;

  bool get hasMore => _hasMore;

  bool get hasLoadedOnce => _hasLoadedOnce;

  bool get isFromCache => _cachedAt != null;

  DateTime? get cachedAt => _cachedAt;

  bool get isShowingStaleCache => isFromCache && _lastRefreshFailed;

  String? get loadMoreError => _loadMoreError;

  ReportFilter get activeFilter => _filter;

  int? get totalCount => _totalCount;

  int get length => _reports.length;

  ReportModel operator [](int index) => _reports[index];

  void updateAt(int index, ReportModel report) {
    if (index < 0 || index >= _reports.length) return;
    _reports[index] = report;
    notifyListeners();
  }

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

  void addReport(ReportModel report) {
    _reports.insert(0, report);
    _contentRevision += 1;
    notifyListeners();
  }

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

  int indexById(String id) => _reports.indexWhere((r) => r.id == id);

  ReportModel? findById(String id) {
    final idx = indexById(id);
    return idx != -1 ? _reports[idx] : null;
  }

  Future<void> loadCached() async {
    if (_cache == null || _hasLoadedOnce || _reports.isNotEmpty) return;
    final session = _cacheSession;
    final cached = await _cache.load();
    if (cached == null || cached.reports.isEmpty) return;

    if (_hasLoadedOnce || _reports.isNotEmpty || session != _cacheSession) {
      return;
    }
    _reports = List.of(cached.reports);
    _cachedAt = cached.cachedAt;
    notifyListeners();
  }

  void _saveToCache() {
    final syncedAt = _lastSyncedAt;
    if (!_hasLoadedOnce || syncedAt == null || _filter.isActive) return;
    final firstPage = _reports.take(pageSize).toList();
    if (listEquals(firstPage, _savedReports)) return;
    _savedReports = firstPage;
    _cacheQueue = _cacheQueue.then((_) => _cache!.replace(firstPage, syncedAt));
  }

  @visibleForTesting
  Future<void> get pendingCacheWrites => _cacheQueue;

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

  Future<List<ReportGeoData>> fetchMapReports() =>
      ReportApiService.getMapReports();

  Future<ReportModel> fetchById(String id) =>
      ReportApiService.getReportById(id);

  Future<ReportPage> fetchByUser({
    required String userId,
    required int page,
    required int limit,
  }) => ReportApiService.getReports(userId: userId, page: page, limit: limit);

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

    _reports.insert(0, report);
    _contentRevision += 1;
    notifyListeners();
    return report;
  }

  Future<ReportModel> editReport({
    required String reportId,
    String? title,
    String? description,
    String? category,
  }) async {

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

  Future<void> removeReport(String reportId) async {
    await ReportApiService.deleteReport(reportId);
    deleteById(reportId);
  }

  Future<bool> syncUpvote(String id, bool isUpvoted, int count) async {

    final idx = indexById(id);
    if (idx != -1) {
      updateAt(
        idx,
        _reports[idx].copyWith(isUpvoted: isUpvoted, upvoteCount: count),
      );
    }

    try {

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

  Future<bool> syncBookmark(String id, bool isBookmarked) async {
    final idx = indexById(id);
    final existingBookmarkIdx = _bookmarks.indexWhere((r) => r.id == id);
    final previousBookmarkedReport =
        existingBookmarkIdx != -1 ? _bookmarks[existingBookmarkIdx] : null;
    final sourceReport = idx != -1 ? _reports[idx] : previousBookmarkedReport;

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

  Future<List<ReportModel>> fetchBookmarks() async {
    try {
      final remoteBookmarks = await ReportApiService.getBookmarks();
      final remoteIds = remoteBookmarks.map((b) => b.id).toSet();
      _bookmarks = remoteBookmarks
          .map((b) => b.copyWith(isBookmarked: true))
          .toList();
      _hasLoadedBookmarks = true;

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
