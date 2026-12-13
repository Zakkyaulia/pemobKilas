import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:sqflite/sqflite.dart';

import '../screens/home/models/report_model.dart';
import '../services/auth_session_service.dart';
import 'app_database.dart';

/// Akses tabel SQLite `bookmark_cache`: salinan koleksi Bookmark milik akun
/// aktif agar tetap tampil di grid Profil saat perangkat offline (FR-A6, FR-A7).
///
/// Dipisah per `user_id` dan bersifat pelengkap: kegagalan SQLite hanya dicatat
/// pada debug mode tanpa mengganggu alur aplikasi.
class BookmarkCacheDao {
  BookmarkCacheDao({AppDatabase? database, Future<String> Function()? userId})
    : _database = database ?? AppDatabase.instance,
      _userId = userId ?? AuthSessionService.getSavedUserId;

  final AppDatabase _database;
  final Future<String> Function() _userId;

  /// Memuat seluruh koleksi bookmark tersimpan milik akun aktif (terbaru di atas).
  Future<List<ReportModel>> load() async {
    try {
      final userId = await _userId();
      if (userId.isEmpty) return const [];
      final db = await _database.open();
      final rows = await db?.query(
        'bookmark_cache',
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'sort_order ASC',
      );
      if (rows == null || rows.isEmpty) return const [];
      return [
        for (final row in rows)
          ReportModel.fromMap(
            jsonDecode(row['json'] as String) as Map<String, dynamic>,
          ).copyWith(isBookmarked: true),
      ];
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Cache Bookmark gagal dibaca',
          name: 'kilas.db.bookmark_cache',
          error: e,
        );
      }
      return const [];
    }
  }

  /// Mengganti seluruh cache bookmark akun aktif dengan daftar terbaru dari server.
  Future<void> replace(List<ReportModel> bookmarks, DateTime savedAt) async {
    try {
      final userId = await _userId();
      if (userId.isEmpty) return;
      final db = await _database.open();
      await db?.transaction((txn) async {
        await txn.delete(
          'bookmark_cache',
          where: 'user_id = ?',
          whereArgs: [userId],
        );
        final batch = txn.batch();
        for (final (index, report) in bookmarks.indexed) {
          batch.insert('bookmark_cache', {
            'user_id': userId,
            'report_id': report.id,
            'json': jsonEncode(report.copyWith(isBookmarked: true).toMap()),
            'sort_order': index,
            'saved_at': savedAt.toUtc().toIso8601String(),
          });
        }
        await batch.commit(noResult: true);
      });
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Cache Bookmark gagal disimpan',
          name: 'kilas.db.bookmark_cache',
          error: e,
        );
      }
    }
  }

  /// Menyimpan atau memperbarui satu laporan ke cache bookmark akun aktif.
  Future<void> upsert(ReportModel report, {DateTime? savedAt}) async {
    try {
      final userId = await _userId();
      if (userId.isEmpty) return;
      final db = await _database.open();
      await db?.insert(
        'bookmark_cache',
        {
          'user_id': userId,
          'report_id': report.id,
          'json': jsonEncode(report.copyWith(isBookmarked: true).toMap()),
          'sort_order': -DateTime.now().millisecondsSinceEpoch,
          'saved_at': (savedAt ?? DateTime.now()).toUtc().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Gagal menyimpan satu item ke cache Bookmark',
          name: 'kilas.db.bookmark_cache',
          error: e,
        );
      }
    }
  }

  /// Menghapus satu laporan dari cache bookmark akun aktif.
  Future<void> remove(String reportId) async {
    try {
      final userId = await _userId();
      if (userId.isEmpty) return;
      final db = await _database.open();
      await db?.delete(
        'bookmark_cache',
        where: 'user_id = ? AND report_id = ?',
        whereArgs: [userId, reportId],
      );
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Gagal menghapus satu item dari cache Bookmark',
          name: 'kilas.db.bookmark_cache',
          error: e,
        );
      }
    }
  }

  /// Menghapus seluruh cache bookmark milik akun aktif.
  Future<void> clear() async {
    try {
      final userId = await _userId();
      if (userId.isEmpty) return;
      final db = await _database.open();
      await db?.delete(
        'bookmark_cache',
        where: 'user_id = ?',
        whereArgs: [userId],
      );
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Cache Bookmark gagal dibersihkan',
          name: 'kilas.db.bookmark_cache',
          error: e,
        );
      }
    }
  }
}
