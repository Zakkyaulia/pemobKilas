import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../database/search_history_dao.dart';
import '../../profile/data/campus_user_repository.dart';
import '../../profile/data/campus_users_data.dart';
import '../data/search_history_repository.dart';

/// State tab "Mahasiswa / Akun" pada layar Cari & Filter (FR-B4).
class UserSearchViewModel extends ChangeNotifier {
  UserSearchViewModel({
    required this._history,
    this._users = CampusUserRepository.instance,
  }) {
    _history.addListener(notifyListeners);
    _history.load(SearchHistoryType.pengguna);
  }

  /// Jeda setelah ketikan terakhir sebelum permintaan dikirim.
  static const Duration debounce = Duration(milliseconds: 350);

  final SearchHistoryRepository _history;
  final CampusUserRepository _users;
  Timer? _timer;
  int _generation = 0;

  String _query = '';
  List<CampusUserItem> _results = const [];
  bool _isSearching = false;
  String? _error;

  /// Kata kunci tanpa awalan "@".
  String get query => _query;
  List<CampusUserItem> get results => _results;
  bool get isSearching => _isSearching;
  String? get error => _error;
  List<SearchHistoryEntry> get history =>
      _history.entries(SearchHistoryType.pengguna);

  /// Mencari akun setelah [debounce]. Hasil pencarian yang sudah tergantikan
  /// oleh kata kunci baru diabaikan.
  void search(String rawQuery) {
    _timer?.cancel();
    final generation = ++_generation;
    _query = rawQuery.trim().replaceFirst(RegExp(r'^@'), '').trim();
    _results = const [];
    _error = null;
    _isSearching = _query.isNotEmpty;
    notifyListeners();
    if (_query.isEmpty) return;

    _timer = Timer(debounce, () async {
      List<CampusUserItem> results = const [];
      String? error;
      try {
        results = await _users.search(_query);
      } catch (e) {
        error = e.toString();
      }
      if (generation != _generation) return;
      _results = results;
      _error = error;
      _isSearching = false;
      notifyListeners();
    });
  }

  /// Menyimpan [keyword] ke riwayat; bawaannya kata kunci yang sedang dicari.
  Future<void> recordHistory([String? keyword]) =>
      _history.add(SearchHistoryType.pengguna, keyword ?? _query);

  Future<void> removeHistory(SearchHistoryEntry entry) =>
      _history.remove(SearchHistoryType.pengguna, entry);

  Future<void> clearHistory() => _history.clear(SearchHistoryType.pengguna);

  @override
  void dispose() {
    _generation++;
    _timer?.cancel();
    _history.removeListener(notifyListeners);
    super.dispose();
  }
}
