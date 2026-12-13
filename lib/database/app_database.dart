import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Database lokal SQLite di HP (`kilas_lokal.db`), terpisah dari MySQL server.
///
/// Isinya hanya salinan untuk mode offline dan data milik perangkat:
/// - `feed_cache`     : halaman pertama Timeline Global (FR-B1)
/// - `search_history` : riwayat pencarian laporan & pengguna (FR-B3, FR-B4)
/// - `drafts`         : draf laporan offline per akun (FR-C2, FR-C3, FR-C4)
/// - `bookmark_cache` : koleksi bookmark offline per akun (FR-A6, FR-A7)
///
/// Menambah tabel baru: naikkan [_version], buat tabelnya di [_createTables]
/// (instalasi baru) dan di `onUpgrade` (aplikasi yang sudah terpasang).
class AppDatabase {
  AppDatabase._({this._factory, this._path});

  /// Database uji, mis. `databaseFactoryFfi` dengan `inMemoryDatabasePath`.
  @visibleForTesting
  factory AppDatabase.forTesting({
    required DatabaseFactory factory,
    required String path,
  }) => AppDatabase._(factory: factory, path: path);

  static final AppDatabase instance = AppDatabase._();

  static const String _fileName = 'kilas_lokal.db';
  static const int _version = 3;

  final DatabaseFactory? _factory;
  final String? _path;
  Future<Database>? _opening;

  /// sqflite tidak tersedia di web dan desktop Windows/Linux. Di sana fitur
  /// yang memakai SQLite dilewati dan aplikasi tetap berjalan.
  bool get isSupported =>
      _factory != null ||
      (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.macOS));

  /// Database yang siap dipakai, atau null jika platform tidak mendukung.
  Future<Database?> open() async {
    if (!isSupported) return null;
    final opening = _opening ??= _open();
    try {
      return await opening;
    } catch (_) {
      // Beri kesempatan mencoba lagi pada pemanggilan berikutnya.
      _opening = null;
      rethrow;
    }
  }

  Future<Database> _open() async {
    final factory = _factory ?? databaseFactory;
    final path = _path ?? p.join(await factory.getDatabasesPath(), _fileName);
    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _version,
        onCreate: (db, _) => _createTables(db),
        onUpgrade: (db, oldVersion, _) => _upgradeTables(db, oldVersion),
      ),
    );
  }

  Future<void> close() async {
    final opening = _opening;
    _opening = null;
    await (await opening)?.close();
  }

  static Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE feed_cache (
        user_id    TEXT NOT NULL,
        report_id  TEXT NOT NULL,
        json       TEXT NOT NULL,
        sort_order INTEGER NOT NULL,
        cached_at  TEXT NOT NULL,
        PRIMARY KEY (user_id, report_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE search_history (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id     TEXT NOT NULL,
        type        TEXT NOT NULL,
        keyword     TEXT NOT NULL COLLATE NOCASE,
        searched_at INTEGER NOT NULL,
        UNIQUE (user_id, type, keyword)
      )
    ''');
    await _createDraftsTable(db);
    await _createBookmarkCacheTable(db);
  }

  static Future<void> _upgradeTables(Database db, int oldVersion) async {
    if (oldVersion < 2) {
      await _createDraftsTable(db);
    }
    if (oldVersion < 3) {
      await _createBookmarkCacheTable(db);
    }
  }

  static Future<void> _createBookmarkCacheTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bookmark_cache (
        user_id    TEXT NOT NULL,
        report_id  TEXT NOT NULL,
        json       TEXT NOT NULL,
        sort_order INTEGER NOT NULL,
        saved_at   TEXT NOT NULL,
        PRIMARY KEY (user_id, report_id)
      )
    ''');
  }

  static Future<void> _createDraftsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS drafts (
        id                TEXT PRIMARY KEY,
        user_id           TEXT NOT NULL,
        title             TEXT,
        description       TEXT,
        selected_category TEXT NOT NULL,
        media_paths       TEXT NOT NULL,
        media_types       TEXT NOT NULL,
        location_name     TEXT,
        coordinates       TEXT,
        latitude          REAL,
        longitude         REAL,
        status            TEXT NOT NULL,
        error_message     TEXT,
        retry_count       INTEGER NOT NULL DEFAULT 0,
        created_at        TEXT NOT NULL,
        updated_at        TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_drafts_user_updated
      ON drafts (user_id, updated_at DESC)
    ''');
  }
}
