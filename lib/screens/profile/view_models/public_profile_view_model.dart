import 'package:flutter/foundation.dart';

import '../../../services/report_api_service.dart' show ReportPage;
import '../../../services/user_api_service.dart' show UserApiException;
import '../../home/data/report_repository.dart';
import '../../home/models/report_model.dart';
import '../data/campus_user_repository.dart';
import '../data/campus_users_data.dart';

typedef PublicReportsLoader = Future<ReportPage> Function({
  required String userId,
  required int page,
  required int limit,
});

/// State Profil Publik (FR-B4): identitas, total, dan laporan berpaginasi.
///
/// Paginasinya sendiri, tidak membaca atau mengganti feed Timeline.
class PublicProfileViewModel extends ChangeNotifier {
  PublicProfileViewModel({
    required this.username,
    Future<CampusUserItem> Function(String)? loadUser,
    PublicReportsLoader? loadReports,
  }) : _loadUser = loadUser ?? CampusUserRepository.instance.fetch,
       _loadReports = loadReports ?? ReportRepository.instance.fetchByUser {
    _revision = _feed.contentRevision;
    _feed.addListener(_onContentChanged);
  }

  final ReportRepository _feed = ReportRepository.instance;
  late int _revision;

  final String username;
  final Future<CampusUserItem> Function(String) _loadUser;
  final PublicReportsLoader _loadReports;
  CampusUserItem? profile;
  List<ReportModel> _reports = [];
  List<ReportModel> get reports => List.unmodifiable(_reports);
  bool loading = false;
  bool loadingMore = false;
  bool hasMore = false;
  String? error;
  String? reportsError;
  bool reportsRefreshFailed = false;
  int _page = 0;
  int _generation = 0;

  /// Memuat ulang saat ada laporan yang dibuat, diubah, dihapus, atau di-upvote.
  void _onContentChanged() {
    if (_revision == _feed.contentRevision) return;
    _revision = _feed.contentRevision;
    refresh();
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    loading = true;
    loadingMore = false;
    error = null;
    reportsError = null;
    reportsRefreshFailed = false;
    notifyListeners();
    try {
      final user = await _loadUser(username);
      if (generation != _generation) return;
      if (user.userId.isEmpty) {
        throw const UserApiException('Identitas profil belum dapat dibaca.');
      }
      if (profile != null && profile!.userId != user.userId) {
        _reports = [];
        _page = 0;
        hasMore = false;
      }
      profile = user;
      notifyListeners();
      try {
        final page = await _loadReports(
          userId: user.userId,
          page: 1,
          limit: 20,
        );
        if (generation != _generation) return;
        _reports = List.of(page.items);
        _page = 1;
        hasMore = page.hasMore;
      } catch (_) {
        if (generation == _generation) {
          reportsRefreshFailed = true;
          reportsError = 'Daftar laporan belum dapat dimuat. Coba lagi.';
        }
      }
    } catch (e) {
      if (generation == _generation) error = e.toString();
    } finally {
      if (generation == _generation) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    if (loading || loadingMore || !hasMore || profile == null) return;
    final generation = _generation;
    final nextPage = _page + 1;
    loadingMore = true;
    reportsError = null;
    notifyListeners();
    try {
      final page = await _loadReports(
        userId: profile!.userId,
        page: nextPage,
        limit: 20,
      );
      if (generation != _generation) return;
      final ids = _reports.map((r) => r.id).toSet();
      _reports.addAll(page.items.where((r) => ids.add(r.id)));
      _page = nextPage;
      hasMore = page.hasMore;
    } catch (_) {
      if (generation == _generation) {
        reportsError = 'Laporan berikutnya belum dapat dimuat.';
      }
    } finally {
      if (generation == _generation) {
        loadingMore = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    ++_generation;
    _feed.removeListener(_onContentChanged);
    super.dispose();
  }
}
