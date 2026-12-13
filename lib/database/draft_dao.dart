import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:sqflite/sqflite.dart';

import '../screens/report/models/draft_model.dart';
import 'app_database.dart';

/// Akses tabel SQLite `drafts` di `kilas_lokal.db` untuk fitur Draft Laporan
/// offline (FR-C2, FR-C3, FR-C4).
class DraftDao {
  DraftDao({AppDatabase? database})
    : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  bool get isSupported => _database.isSupported;

  /// Mengambil seluruh draft dari SQLite, terbaru di atas.
  Future<List<DraftModel>> loadAll() async {
    try {
      final db = await _database.open();
      if (db == null) return const [];
      final rows = await db.query('drafts', orderBy: 'updated_at DESC');
      return [for (final row in rows) DraftModel.fromSqlMap(row)];
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Gagal membaca tabel drafts',
          name: 'kilas.db.drafts',
          error: e,
        );
      }
      return const [];
    }
  }

  /// Menyimpan atau memperbarui satu draft ke SQLite.
  Future<void> upsert(DraftModel draft) async {
    try {
      final db = await _database.open();
      await db?.insert(
        'drafts',
        draft.toSqlMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Gagal menyimpan draft ke SQLite',
          name: 'kilas.db.drafts',
          error: e,
        );
      }
    }
  }

  /// Memperbarui status unggah draft di SQLite.
  Future<void> updateStatus(
    String id,
    DraftStatus status, {
    String? errorMessage,
    required int retryCount,
  }) async {
    try {
      final db = await _database.open();
      await db?.update(
        'drafts',
        {
          'status': status.name,
          'error_message': status == DraftStatus.gagal ? errorMessage : null,
          'retry_count': retryCount,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Gagal memperbarui status draft di SQLite',
          name: 'kilas.db.drafts',
          error: e,
        );
      }
    }
  }

  /// Mengembalikan draft yang tertahan di status `mengunggah` (misal akibat
  /// aplikasi tertutup paksa) menjadi `menunggu`.
  Future<void> resetStuckUploading() async {
    try {
      final db = await _database.open();
      await db?.update(
        'drafts',
        {'status': DraftStatus.menunggu.name},
        where: 'status = ?',
        whereArgs: [DraftStatus.mengunggah.name],
      );
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Gagal mereset status mengunggah di SQLite',
          name: 'kilas.db.drafts',
          error: e,
        );
      }
    }
  }

  /// Menghapus satu draft dari SQLite berdasarkan [id].
  Future<void> deleteById(String id) async {
    try {
      final db = await _database.open();
      await db?.delete('drafts', where: 'id = ?', whereArgs: [id]);
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Gagal menghapus draft dari SQLite',
          name: 'kilas.db.drafts',
          error: e,
        );
      }
    }
  }

  /// Menghapus beberapa draft sekaligus dalam satu transaksi SQLite.
  Future<void> deleteByIds(List<String> ids) async {
    if (ids.isEmpty) return;
    try {
      final db = await _database.open();
      await db?.transaction((txn) async {
        final batch = txn.batch();
        for (final id in ids) {
          batch.delete('drafts', where: 'id = ?', whereArgs: [id]);
        }
        await batch.commit(noResult: true);
      });
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Gagal menghapus beberapa draft dari SQLite',
          name: 'kilas.db.drafts',
          error: e,
        );
      }
    }
  }
}
