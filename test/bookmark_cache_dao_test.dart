import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pemob_kilas/database/app_database.dart';
import 'package:pemob_kilas/database/bookmark_cache_dao.dart';
import 'package:pemob_kilas/screens/home/models/report_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

ReportModel _makeReport(String id, String title) {
  return ReportModel(
    id: id,
    cardType: CardType.report,
    authorName: 'Ghezy',
    avatarBgColor: const Color(0xFFE2E8F0),
    avatarFgColor: const Color(0xFF006A61),
    metaIcon: Icons.location_on,
    metaIconColor: const Color(0xFF006A61),
    metaText: 'Gedung GKB C • Baru saja',
    locationName: 'Gedung GKB C',
    badgeLabel: ReportCategories.kondisiKampus,
    badgeVariant: BadgeVariant.dot,
    badgeDotColor: const Color(0xFFF59E0B),
    badgeBgColor: const Color(0xFFFEF3C7),
    badgeTextColor: const Color(0xFF92400E),
    title: title,
    description: 'Keterangan laporan $id',
    upvoteCount: 5,
    isBookmarked: true,
  );
}

void main() {
  sqfliteFfiInit();

  late AppDatabase db;
  late String currentUserId;
  late BookmarkCacheDao dao;

  setUp(() {
    currentUserId = 'user-1';
    db = AppDatabase.forTesting(
      factory: databaseFactoryFfi,
      path: inMemoryDatabasePath,
    );
    dao = BookmarkCacheDao(database: db, userId: () async => currentUserId);
  });

  tearDown(() async {
    await db.close();
  });

  group('BookmarkCacheDao (SQLite)', () {
    test('replace dan load menyimpan urutan bookmark per user', () async {
      final list = [_makeReport('r-1', 'Laporan 1'), _makeReport('r-2', 'Laporan 2')];
      await dao.replace(list, DateTime.now());

      final loaded = await dao.load();
      expect(loaded.map((r) => r.id).toList(), ['r-1', 'r-2']);
      expect(loaded.every((r) => r.isBookmarked), isTrue);

      // Isolasi antar akun: user-2 tidak melihat cache milik user-1.
      currentUserId = 'user-2';
      expect(await dao.load(), isEmpty);
    });

    test('upsert dan remove memperbarui cache bookmark', () async {
      await dao.upsert(_makeReport('r-10', 'AC Bocor'));
      expect((await dao.load()).map((r) => r.id), contains('r-10'));

      await dao.remove('r-10');
      expect(await dao.load(), isEmpty);
    });

    test('clear menghapus cache user aktif saja', () async {
      await dao.replace([_makeReport('r-1', 'Satu')], DateTime.now());
      currentUserId = 'user-2';
      await dao.replace([_makeReport('r-2', 'Dua')], DateTime.now());

      currentUserId = 'user-1';
      await dao.clear();
      expect(await dao.load(), isEmpty);

      currentUserId = 'user-2';
      expect((await dao.load()).map((r) => r.id).toList(), ['r-2']);
    });
  });
}
