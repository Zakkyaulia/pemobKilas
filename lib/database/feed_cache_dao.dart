import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show kDebugMode;

import '../screens/home/models/report_model.dart';
import '../services/auth_session_service.dart';
import 'app_database.dart';

/// Isi cache Timeline beserta waktu data itu diambil dari server.
class CachedFeed {
  const CachedFeed({required this.reports, required this.cachedAt});

  final List<ReportModel> reports;
  final DateTime cachedAt;
}

/// Akses tabel `feed_cache`: salinan halaman pertama Timeline Global (FR-B1).
///
/// Dipisah per akun karena status upvote dan bookmark berbeda tiap pengguna.
/// Cache bersifat pelengkap: kegagalan SQLite tidak boleh mengganggu Timeline,
/// sehingga semua error hanya dicatat.
class FeedCacheDao {
  FeedCacheDao({AppDatabase? database, Future<String> Function()? userId})
    : _database = database ?? AppDatabase.instance,
      _userId = userId ?? AuthSessionService.getSavedUserId;

  final AppDatabase _database;
  final Future<String> Function() _userId;

  /// Cache milik akun yang sedang login, atau null jika belum ada.
  Future<CachedFeed?> load() async {
    try {
      final userId = await _userId();
      if (userId.isEmpty) return null;
      final db = await _database.open();
      final rows = await db?.query(
        'feed_cache',
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'sort_order ASC',
      );
      if (rows == null || rows.isEmpty) return null;
      return CachedFeed(
        reports: [
          for (final row in rows)
            ReportModel.fromMap(
              jsonDecode(row['json'] as String) as Map<String, dynamic>,
            ),
        ],
        cachedAt: DateTime.parse(rows.first['cached_at'] as String).toLocal(),
      );
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Cache Timeline gagal dibaca',
          name: 'kilas.db.feed_cache',
          error: e,
        );
      }
      return null;
    }
  }

  /// Mengganti seluruh cache akun ini dengan [reports] (urutan dipertahankan).
  Future<void> replace(List<ReportModel> reports, DateTime cachedAt) async {
    try {
      final userId = await _userId();
      if (userId.isEmpty) return;
      final db = await _database.open();
      await db?.transaction((txn) async {
        await txn.delete(
          'feed_cache',
          where: 'user_id = ?',
          whereArgs: [userId],
        );
        final batch = txn.batch();
        for (final (index, report) in reports.indexed) {
          batch.insert('feed_cache', {
            'user_id': userId,
            'report_id': report.id,
            'json': jsonEncode(report.toMap()),
            'sort_order': index,
            'cached_at': cachedAt.toUtc().toIso8601String(),
          });
        }
        await batch.commit(noResult: true);
      });
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Cache Timeline gagal disimpan',
          name: 'kilas.db.feed_cache',
          error: e,
        );
      }
    }
  }

  /// Menghapus cache semua akun di HP ini (dipanggil saat logout).
  Future<void> clear() async {
    try {
      final db = await _database.open();
      await db?.delete('feed_cache');
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Cache Timeline gagal dihapus',
          name: 'kilas.db.feed_cache',
          error: e,
        );
      }
    }
  }
}
