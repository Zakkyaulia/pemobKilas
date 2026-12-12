import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pemob_kilas/screens/home/data/report_repository.dart';
import 'package:pemob_kilas/screens/home/models/report_model.dart';
import 'package:pemob_kilas/screens/profile/data/campus_users_data.dart';
import 'package:pemob_kilas/screens/profile/view_models/public_profile_view_model.dart';
import 'package:pemob_kilas/screens/profile/data/user_profile_repository.dart';
import 'package:pemob_kilas/services/report_api_service.dart';
import 'package:pemob_kilas/services/user_api_service.dart';
import 'package:pemob_kilas/utils/profile_link.dart';
import 'package:pemob_kilas/widgets/map/report_geo_data.dart';
import 'package:pemob_kilas/widgets/map/map_view.dart';

class _OfflineTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(TileProvider.transparentImage);
}

ReportModel report(String id) => ReportModel.fromMap({
  'id': id,
  'user_id': 'owner-id',
  'author_name': 'Nama Sama',
  'author_username': 'owner',
  'category': 'kondisi_kampus',
  'title': 'Laporan $id',
  'description': 'Keterangan',
  'media': [],
});
ReportPage page(String id, {bool more = true}) =>
    ReportPage(items: [report(id)], hasMore: more, total: 41);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Halaman lama tidak masuk setelah filter baru berhasil', () async {
    final pending = <Completer<ReportPage>>[];
    final requests = <(String?, int)>[];
    final repo = ReportRepository.forTesting(
      loadPage: ({category, q, sort, from, required page, required limit}) {
        requests.add((category, page));
        final response = Completer<ReportPage>();
        pending.add(response);
        return response.future;
      },
    );
    final initial = repo.refresh();
    pending[0].complete(page('lama-1'));
    await initial;
    final oldPage = repo.loadMore();
    final fresh = repo.refresh(
      filter: const ReportFilter(category: 'informasi_penting'),
    );
    pending[2].complete(page('baru-1'));
    await fresh;
    pending[1].complete(page('lama-2'));
    await oldPage;
    expect(repo.reports.map((r) => r.id), ['baru-1']);
    final next = repo.loadMore();
    expect(requests.last, ('informasi_penting', 2));
    pending[3].complete(page('baru-2', more: false));
    await next;
    expect(repo.reports.map((r) => r.id), ['baru-1', 'baru-2']);
    expect(repo.hasMore, false);
    repo.dispose();
  });

  test(
    'Filter gagal tidak mengganti filter aktif dan halaman berikutnya',
    () async {
      var fail = false;
      final categories = <String?>[];
      final repo = ReportRepository.forTesting(
        loadPage:
            ({category, q, sort, from, required page, required limit}) async {
              categories.add(category);
              if (fail) throw const ReportException('offline');
              return ReportPage(
                items: [report('halaman-$page')],
                hasMore: true,
              );
            },
      );
      await repo.refresh(
        filter: const ReportFilter(category: 'kondisi_kampus'),
      );
      fail = true;
      await expectLater(
        repo.refresh(filter: const ReportFilter(category: 'informasi_penting')),
        throwsA(isA<ReportException>()),
      );
      expect(repo.activeFilter.category, 'kondisi_kampus');
      expect(repo.reports.single.id, 'halaman-1');
      fail = false;
      await repo.loadMore();
      expect(categories.last, 'kondisi_kampus');
      expect(repo.reports.last.id, 'halaman-2');
      repo.dispose();
    },
  );

  test(
    'Respons refresh lama tidak menimpa hasil dan loading refresh terbaru',
    () async {
      final requests = <Completer<ReportPage>>[];
      final repo = ReportRepository.forTesting(
        loadPage: ({category, q, sort, from, required page, required limit}) {
          final c = Completer<ReportPage>();
          requests.add(c);
          return c.future;
        },
      );
      final first = repo.refresh();
      final latest = repo.refresh(filter: const ReportFilter(query: 'baru'));
      requests[0].completeError(const ReportException('respons lama gagal'));
      expect(await first, false);
      expect(repo.isLoading, true);
      requests[1].complete(page('hasil-baru'));
      expect(await latest, true);
      expect(repo.isLoading, false);
      expect(repo.activeFilter.query, 'baru');
      repo.dispose();
    },
  );

  test(
    'Profil memakai ID dan total backend, independen dari feed dan nama',
    () async {
      final feed = ReportRepository.instance;
      feed.addReport(report('laporan-pengguna-lain'));
      final user = CampusUserItem.fromJson({
        'user_id': 'owner-id',
        'nama': 'Nama Sama',
        'username': '@Owner',
        'report_count': 41,
        'total_upvotes': 150,
      });
      final requests = <(String, int)>[];
      final repo = PublicProfileViewModel(
        username: '@owner',
        loadUser: (_) async => user,
        loadReports: ({required userId, required page, required limit}) async {
          requests.add((userId, page));
          return ReportPage(
            items: [report('milik-owner-$page')],
            hasMore: page == 1,
          );
        },
      );
      await repo.refresh();
      await repo.loadMore();
      expect(repo.profile!.reportCount, 41);
      expect(repo.profile!.totalUpvotes, 150);
      expect(repo.profile!.username, 'owner');
      expect(requests, [('owner-id', 1), ('owner-id', 2)]);
      expect(repo.reports.map((r) => r.id), ['milik-owner-1', 'milik-owner-2']);
      expect(feed.reports.any((r) => r.id == 'laporan-pengguna-lain'), true);
      repo.dispose();
      feed.deleteById('laporan-pengguna-lain');
    },
  );

  test(
    'Profil tetap menampilkan identitas dan total ketika daftar laporan gagal',
    () async {
      var offline = true;
      final repo = PublicProfileViewModel(
        username: 'owner',
        loadUser: (_) async => CampusUserItem.fromJson({
          'user_id': 'owner-id',
          'username': 'owner',
          'report_count': 41,
        }),
        loadReports: ({required userId, required page, required limit}) async {
          if (offline) throw const ReportException('offline');
          return page == 1
              ? ReportPage(items: [report('pulih')], hasMore: false)
              : throw StateError('Wrong page');
        },
      );
      await repo.refresh();
      expect(repo.profile!.reportCount, 41);
      expect(repo.reportsRefreshFailed, true);
      expect(repo.reportsError, isNotNull);
      offline = false;
      await repo.refresh();
      expect(repo.reports.single.id, 'pulih');
      expect(repo.reportsError, isNull);
      repo.dispose();
    },
  );

  test(
    'Pencarian membedakan kosong, offline, server gagal, dan hasil asli',
    () async {
      expect(
        await UserApiService.searchUsers(
          'absen',
          client: MockClient((_) async => http.Response('{"data":[]}', 200)),
        ),
        isEmpty,
      );
      await expectLater(
        UserApiService.searchUsers(
          'owner',
          client: MockClient(
            (_) async => throw http.ClientException('offline'),
          ),
        ),
        throwsA(isA<UserApiException>()),
      );
      await expectLater(
        UserApiService.searchUsers(
          'owner',
          client: MockClient((_) async => http.Response('{}', 500)),
        ),
        throwsA(isA<UserApiException>()),
      );
      final results = await UserApiService.searchUsers(
        '@Owner',
        client: MockClient((request) async {
          expect(request.url.queryParameters['q'], '@Owner');
          return http.Response(
            jsonEncode({
              'data': [
                {
                  'user_id': 'owner-id',
                  'username': 'owner',
                  'nama': 'Nama Asli',
                  'report_count': 41,
                },
              ],
            }),
            200,
          );
        }),
      );
      expect(results.single.name, 'Nama Asli');
      expect(results.single.reportCount, 41);
    },
  );

  test('QR menerima format sendiri dan menolak domain/path/data palsu', () {
    for (final valid in [
      'https://kilas.app/u/zakky',
      'https://kilas.app:443/u/zakky',
      '@Zakky',
      'zakky',
      'kilas://u/zakky',
    ]) {
      expect(ProfileLink.usernameFrom(valid), 'zakky', reason: valid);
    }
    for (final invalid in [
      'https://evil.test/u/zakky',
      'https://kilas.app.evil.test/u/zakky',
      'http://kilas.app/u/zakky',
      'https://kilas.app/u/zakky/extra',
      'https://kilas.app/u/a%2Fb',
      'https://kilas.app/u/zakky?redirect=evil',
      'https://evil.test@kilas.app/u/zakky',
      'https://kilas.app:444/u/zakky',
      '',
      'ab',
    ]) {
      expect(ProfileLink.usernameFrom(invalid), isNull, reason: invalid);
    }
    expect(ProfileLink.forUsername('@Zakky'), 'https://kilas.app/u/zakky');
  });

  test('Titik peta memakai koordinat API dan menolak koordinat tidak sah', () {
    final point = ReportGeoData.fromMap({
      'id': 'uuid',
      'title': 'Laporan asli',
      'category': 'informasi_penting',
      'latitude': '-0.9142',
      'longitude': '100.4608',
    });
    expect(point.id, 'uuid');
    expect(point.position.latitude, -0.9142);
    expect(point.category, 'Informasi Penting');
    expect(
      () => ReportGeoData.fromMap({'latitude': 200, 'longitude': 100}),
      throwsFormatException,
    );
  });

  testWidgets(
    'Peta memfilter marker per kategori, menjaga pilihan, dan pulih dari offline',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var offline = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MapView(
              tileProvider: _OfflineTiles(),
              loadReports: () async {
                if (offline) throw const ReportException('offline');
                return [
                  ReportGeoData.fromMap({
                    'id': 'real-1',
                    'title': 'Jalan rusak',
                    'category': 'kondisi_kampus',
                    'latitude': -0.9142,
                    'longitude': 100.4608,
                  }),
                  ReportGeoData.fromMap({
                    'id': 'real-2',
                    'title': 'Informasi kampus',
                    'category': 'informasi_penting',
                    'latitude': -0.9144,
                    'longitude': 100.4610,
                  }),
                ];
              },
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Laporan peta belum dapat dimuat.'), findsOneWidget);
      offline = false;
      await tester.tap(find.text('Coba lagi'));
      await tester.pump();
      await tester.pump();
      expect(find.text('2 laporan ditampilkan'), findsOneWidget);
      tester
          .widget<FlutterMap>(find.byType(FlutterMap))
          .mapController!
          .move(const LatLng(-0.9142, 100.4608), 17);
      await tester.pump();
      await tester.tap(find.widgetWithText(FilterChip, 'Informasi Penting'));
      await tester.pump();
      expect(find.text('1 laporan ditampilkan'), findsOneWidget);
      final markerLayer = tester.widget<MarkerLayer>(
        find.byType(MarkerLayer).first,
      );
      expect(markerLayer.markers.length, 1);
      await tester.tap(find.widgetWithText(FilterChip, 'Kondisi Kampus'));
      await tester.pump();
      expect(
        tester
            .widget<FilterChip>(
              find.widgetWithText(FilterChip, 'Kondisi Kampus'),
            )
            .selected,
        true,
      );
      offline = true;
      await tester.tap(find.byTooltip('Muat ulang laporan peta'));
      await tester.pump();
      await tester.pump();
      expect(
        find.text('Pembaruan gagal. Titik terakhir masih ditampilkan.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<MarkerLayer>(find.byType(MarkerLayer).first)
            .markers
            .length,
        1,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'Statistik pribadi (FR-B6) selaras dengan metrik profil publik dan memetakan tren serta laporan terpopuler',
    () {
      final stats = PersonalStatsData.fromMap({
        'period': 'minggu',
        'all_time_reports': 12,
        'all_time_upvotes': 48,
        'total_reports': 3,
        'reports_this_month': 5,
        'total_upvotes_received': 14,
        'by_category': {
          'kondisi_kampus': 2,
          'informasi_penting': 1,
        },
        'trend': {
          'unit': 'Hari',
          'labels': ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'],
          'values': [2, 0, 5, 3, 4, 0, 0],
        },
        'top_report': {
          'id': 'top-1',
          'user_id': 'owner-id',
          'author_name': 'Zakky',
          'author_username': 'zakky',
          'category': 'kondisi_kampus',
          'title': 'Jalan Lingkar Rusak',
          'description': 'Perlu perbaikan',
          'upvote_count': 9,
          'media': [],
        },
      });
      final publicProfile = CampusUserItem.fromJson({
        'user_id': 'owner-id',
        'username': 'zakky',
        'nama': 'Zakky',
        'report_count': 12,
        'total_upvotes': 48,
      });

      expect(stats.allTimeReports, publicProfile.reportCount);
      expect(stats.allTimeUpvotes, publicProfile.totalUpvotes);
      expect(stats.totalReports, 3);
      expect(stats.reportsThisMonth, 5);
      expect(stats.totalUpvotesReceived, 14);
      expect(stats.kondisiKampusCount, 2);
      expect(stats.informasiPentingCount, 1);
      expect(stats.trendUnit, 'Hari');
      expect(stats.trendLabels.length, 7);
      expect(stats.trendValues.reduce((a, b) => a + b), 14);
      expect(stats.topReport?.id, 'top-1');
      expect(stats.topReport?.upvoteCount, 9);
    },
  );
}
