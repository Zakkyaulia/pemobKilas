import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:sqflite/sqflite.dart';

import '../services/auth_session_service.dart';
import 'app_database.dart';

/// Jenis pencarian; riwayatnya ditampilkan terpisah.
enum SearchHistoryType { laporan, pengguna }

/// Satu kata kunci pada riwayat pencarian.
class SearchHistoryEntry {
  const SearchHistoryEntry({required this.id, required this.keyword});

  final int id;
  final String keyword;
}

/// Akses tabel `search_history`: riwayat pencarian di HP ini (FR-B3 & FR-B4).
///
/// Dipisah per akun dan per [SearchHistoryType], dan hanya menyimpan
/// [maxEntries] kata terbaru. Tidak dikirim ke server. Kegagalan SQLite tidak
/// boleh mengganggu pencarian, sehingga semua error hanya dicatat.
class SearchHistoryDao {
  SearchHistoryDao({AppDatabase? database, Future<String> Function()? userId})
    : _database = database ?? AppDatabase.instance,
      _userId = userId ?? AuthSessionService.getSavedUserId;

  static const int maxEntries = 10;

  final AppDatabase _database;
  final Future<String> Function() _userId;

  /// Riwayat akun yang sedang login, terbaru di atas.
  Future<List<SearchHistoryEntry>> recent(SearchHistoryType type) async {
    return await _run((db, userId) async {
          final rows = await db.query(
            'search_history',
            columns: ['id', 'keyword'],
            where: 'user_id = ? AND type = ?',
            whereArgs: [userId, type.name],
            orderBy: 'searched_at DESC, id DESC',
            limit: maxEntries,
          );
          return [
            for (final row in rows)
              SearchHistoryEntry(
                id: row['id'] as int,
                keyword: row['keyword'] as String,
              ),
          ];
        }) ??
        const [];
  }

  /// Mencatat [keyword]. Kata yang sudah ada (tanpa membedakan huruf besar dan
  /// kecil) hanya diperbarui waktunya sehingga naik ke urutan teratas.
  Future<void> add(
    SearchHistoryType type,
    String keyword, {
    DateTime? searchedAt,
  }) async {
    final clean = keyword.trim();
    if (clean.isEmpty) return;
    final time = (searchedAt ?? DateTime.now()).millisecondsSinceEpoch;

    await _run(
      (db, userId) => db.transaction((txn) async {
        final updated = await txn.update(
          'search_history',
          {'keyword': clean, 'searched_at': time},
          where: 'user_id = ? AND type = ? AND keyword = ?',
          whereArgs: [userId, type.name, clean],
        );
        if (updated > 0) return;

        await txn.insert('search_history', {
          'user_id': userId,
          'type': type.name,
          'keyword': clean,
          'searched_at': time,
        });
        await txn.delete(
          'search_history',
          where:
              'user_id = ? AND type = ? AND id NOT IN ('
              'SELECT id FROM search_history WHERE user_id = ? AND type = ? '
              'ORDER BY searched_at DESC, id DESC LIMIT ?)',
          whereArgs: [userId, type.name, userId, type.name, maxEntries],
        );
      }),
    );
  }

  /// Menghapus satu kata dari riwayat.
  Future<void> remove(int id) => _run(
    (db, userId) => db.delete(
      'search_history',
      where: 'id = ? AND user_id = ?',
      whereArgs: [id, userId],
    ),
  );

  /// Menghapus seluruh riwayat [type] milik akun ini.
  Future<void> clear(SearchHistoryType type) => _run(
    (db, userId) => db.delete(
      'search_history',
      where: 'user_id = ? AND type = ?',
      whereArgs: [userId, type.name],
    ),
  );

  Future<T?> _run<T>(Future<T> Function(Database db, String userId) job) async {
    try {
      final userId = await _userId();
      if (userId.isEmpty) return null;
      final db = await _database.open();
      return db == null ? null : await job(db, userId);
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Riwayat pencarian tidak tersedia',
          name: 'kilas.db.search_history',
          error: e,
        );
      }
      return null;
    }
  }
}
