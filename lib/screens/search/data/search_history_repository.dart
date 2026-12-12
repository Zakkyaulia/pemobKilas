import 'package:flutter/foundation.dart';

import '../../../database/search_history_dao.dart';

/// Riwayat pencarian laporan dan pengguna di HP ini (FR-B3 & FR-B4).
///
/// Penyimpanannya dikerjakan [SearchHistoryDao]; kelas ini memegang daftar
/// terbarunya untuk ditampilkan.
class SearchHistoryRepository extends ChangeNotifier {
  SearchHistoryRepository({SearchHistoryDao? dao})
    : _dao = dao ?? SearchHistoryDao();

  final SearchHistoryDao _dao;
  final Map<SearchHistoryType, List<SearchHistoryEntry>> _entries = {};
  bool _disposed = false;

  /// Kata yang pernah dicari, terbaru di atas.
  List<SearchHistoryEntry> entries(SearchHistoryType type) =>
      _entries[type] ?? const [];

  Future<void> load(SearchHistoryType type) async {
    final entries = await _dao.recent(type);
    if (_disposed) return;
    _entries[type] = entries;
    notifyListeners();
  }

  Future<void> add(SearchHistoryType type, String keyword) async {
    await _dao.add(type, keyword);
    await load(type);
  }

  Future<void> remove(SearchHistoryType type, SearchHistoryEntry entry) async {
    await _dao.remove(entry.id);
    await load(type);
  }

  Future<void> clear(SearchHistoryType type) async {
    await _dao.clear(type);
    await load(type);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
