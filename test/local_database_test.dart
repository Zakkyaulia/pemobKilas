import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pemob_kilas/database/app_database.dart';
import 'package:pemob_kilas/database/feed_cache_dao.dart';
import 'package:pemob_kilas/database/search_history_dao.dart';
import 'package:pemob_kilas/screens/home/data/report_repository.dart';
import 'package:pemob_kilas/screens/home/models/report_model.dart';
import 'package:pemob_kilas/services/report_api_service.dart';
import 'package:pemob_kilas/utils/time_utils.dart';
import 'package:pemob_kilas/widgets/search/search_history_section.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

ReportModel report(String id, {bool upvoted = false}) => ReportModel.fromMap({
  'id': id,
  'user_id': 'owner-id',
  'author_name': 'Nama',
  'author_username': 'owner',
  'category': 'informasi_penting',
  'title': 'Laporan $id',
  'description': 'Keterangan $id',
  'created_at': '2026-12-10T03:00:00.000Z',
  'upvote_count': 7,
  'is_upvoted': upvoted,
  'media': [
    {'url': 'http://server/$id.jpg', 'type': 'image', 'sort_order': 0},
  ],
});

void main() {
  sqfliteFfiInit();

  late AppDatabase database;
  var userId = 'user-a';

  setUp(() {
    userId = 'user-a';
    database = AppDatabase.forTesting(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
  });
  tearDown(() => database.close());

  group('Cache Timeline (FR-B1)', () {
    FeedCacheDao dao() =>
        FeedCacheDao(database: database, userId: () async => userId);

    /// Server tiruan; [respond] boleh melempar untuk meniru offline.
    ReportRepository repo(FutureOr<ReportPage> Function(String? category) respond) =>
        ReportRepository.forTesting(
          cache: dao(),
          loadPage:
              ({category, q, sort, from, required page, required limit}) async =>
                  respond(category),
        );

    test('Data terakhir tampil saat offline, urutan dan isinya utuh', () async {
      final online = repo(
        (_) => ReportPage(
          items: [report('2', upvoted: true), report('1')],
          hasMore: true,
        ),
      );
      await online.refresh();
      await online.pendingCacheWrites;

      final offline = repo((_) => throw const ReportException('offline'));
      await offline.loadCached();
      expect(offline.reports.map((r) => r.id), ['2', '1']);
      expect(offline.isShowingStaleCache, false);
      await expectLater(offline.refresh(), throwsA(isA<ReportException>()));

      expect(offline.isShowingStaleCache, true);
      expect(offline.cachedAt, isNotNull);
      final first = offline.reports.first;
      expect(first.isUpvoted, true);
      expect(first.upvoteCount, 7);
      expect(first.badgeLabel, report('2').badgeLabel);
      expect(first.media, ['http://server/2.jpg']);
      expect(first.createdAt, DateTime.utc(2026, 12, 10, 3));
      // Halaman berikutnya tidak diminta selama masih memakai cache.
      await offline.loadMore();
      expect(offline.length, 2);
    });

    test('Data server menggantikan cache', () async {
      await dao().replace([report('lama')], DateTime.now());
      final feed = repo((_) => ReportPage(items: [report('baru')], hasMore: false));
      await feed.loadCached();
      await feed.refresh();
      await feed.pendingCacheWrites;
      expect(feed.isFromCache, false);
      expect((await dao().load())!.reports.map((r) => r.id), ['baru']);
    });

    test('Hasil filter tidak menimpa cache', () async {
      final feed = repo(
        (category) => ReportPage(
          items: [report(category == null ? 'semua' : 'terfilter')],
          hasMore: false,
        ),
      );
      await feed.refresh();
      await feed.refresh(filter: const ReportFilter(category: 'kondisi_kampus'));
      await feed.pendingCacheWrites;
      expect((await dao().load())!.reports.map((r) => r.id), ['semua']);
    });

    test('Perubahan status dan laporan terhapus ikut tersimpan, maks. 20', () async {
      final feed = repo(
        (_) => ReportPage(
          items: [for (var i = 0; i < 25; i++) report('$i')],
          hasMore: true,
        ),
      );
      await feed.refresh();
      feed.updateById('1', report('1', upvoted: true));
      feed.deleteById('0');
      await feed.pendingCacheWrites;
      final cached = (await dao().load())!.reports;
      expect(cached.length, ReportRepository.pageSize);
      expect(cached.first.id, '1');
      expect(cached.first.isUpvoted, true);
    });

    test('Dipisah per akun dan dihapus saat logout', () async {
      final feed = repo((_) => ReportPage(items: [report('1')], hasMore: false));
      await feed.refresh();
      await feed.pendingCacheWrites;

      userId = 'user-b';
      expect(await dao().load(), isNull);

      await feed.resetOnLogout();
      userId = 'user-a';
      expect(feed.length, 0);
      expect(await dao().load(), isNull);
    });

    test('SQLite rusak tidak mengganggu Timeline', () async {
      final feed = ReportRepository.forTesting(
        cache: FeedCacheDao(
          database: database,
          userId: () async => throw StateError('rusak'),
        ),
        loadPage:
            ({category, q, sort, from, required page, required limit}) async =>
                ReportPage(items: [report('1')], hasMore: false),
      );
      await feed.loadCached();
      expect(await feed.refresh(), true);
      await feed.pendingCacheWrites;
      expect(feed.length, 1);
    });
  });

  group('Riwayat pencarian (FR-B3 & FR-B4)', () {
    const laporan = SearchHistoryType.laporan;
    const pengguna = SearchHistoryType.pengguna;
    SearchHistoryDao dao() =>
        SearchHistoryDao(database: database, userId: () async => userId);
    Future<List<String>> words(SearchHistoryType type) async =>
        (await dao().recent(type)).map((e) => e.keyword).toList();
    DateTime at(int minute) => DateTime(2026, 12, 12, 10, minute);

    test('Kata yang sama naik ke atas tanpa dobel; kata kosong diabaikan', () async {
      await dao().add(laporan, 'lampu', searchedAt: at(1));
      await dao().add(laporan, 'parkir', searchedAt: at(2));
      await dao().add(laporan, ' Lampu ', searchedAt: at(3));
      await dao().add(laporan, '   ');
      expect(await words(laporan), ['Lampu', 'parkir']);
    });

    test('Hanya 10 kata terbaru yang disimpan', () async {
      for (var i = 0; i < 12; i++) {
        await dao().add(laporan, 'kata $i', searchedAt: at(i));
      }
      final result = await words(laporan);
      expect(result.length, 10);
      expect(result.first, 'kata 11');
      expect(result.last, 'kata 2');
    });

    test('Laporan, pengguna, dan akun dipisah; hapus satu dan semua', () async {
      await dao().add(laporan, 'lampu', searchedAt: at(1));
      await dao().add(laporan, 'parkir', searchedAt: at(2));
      await dao().add(pengguna, 'ghezz', searchedAt: at(3));
      userId = 'user-b';
      expect(await words(laporan), isEmpty);
      await dao().clear(laporan);
      userId = 'user-a';

      await dao().remove((await dao().recent(laporan)).first.id);
      expect(await words(laporan), ['lampu']);
      await dao().clear(laporan);
      expect(await words(laporan), isEmpty);
      expect(await words(pengguna), ['ghezz']);
    });

    testWidgets('Ketuk untuk mencari lagi, × untuk menghapus', (tester) async {
      final log = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SearchHistorySection(
              entries: [
                const SearchHistoryEntry(id: 1, keyword: 'lampu'),
                SearchHistoryEntry(id: 2, keyword: 'panjang ' * 30),
              ],
              onSelected: (e) => log.add('cari ${e.id}'),
              onRemoved: (e) => log.add('hapus ${e.id}'),
              onCleared: () => log.add('hapus semua'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('lampu'));
      await tester.tap(find.byIcon(Icons.close_rounded).first);
      await tester.tap(find.text('Hapus semua'));
      expect(log, ['cari 1', 'hapus 1', 'hapus semua']);
      expect(tester.takeException(), isNull);
    });
  });

  test('Keterangan waktu data terakhir', () {
    final now = DateTime(2026, 12, 12, 20);
    expect(
      TimeUtils.formatDayAndTime(DateTime(2026, 12, 12, 9, 5), now: now),
      'hari ini pukul 09.05',
    );
    expect(
      TimeUtils.formatDayAndTime(DateTime(2026, 12, 11, 14, 20), now: now),
      '11 Des pukul 14.20',
    );
  });
}
