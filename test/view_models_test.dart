import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:pemob_kilas/database/app_database.dart';
import 'package:pemob_kilas/database/search_history_dao.dart';
import 'package:pemob_kilas/screens/home/data/report_repository.dart';
import 'package:pemob_kilas/screens/home/models/report_model.dart';
import 'package:pemob_kilas/screens/map/view_models/map_view_model.dart';
import 'package:pemob_kilas/screens/profile/data/campus_user_repository.dart';
import 'package:pemob_kilas/screens/profile/data/campus_users_data.dart';
import 'package:pemob_kilas/screens/profile/data/user_profile_repository.dart';
import 'package:pemob_kilas/screens/profile/models/user_profile_model.dart';
import 'package:pemob_kilas/screens/profile/view_models/personal_stats_view_model.dart';
import 'package:pemob_kilas/screens/profile/view_models/qr_scan_view_model.dart';
import 'package:pemob_kilas/screens/search/data/search_history_repository.dart';
import 'package:pemob_kilas/screens/search/search_filter_screen.dart';
import 'package:pemob_kilas/screens/search/view_models/report_filter_view_model.dart';
import 'package:pemob_kilas/screens/search/view_models/user_search_view_model.dart';
import 'package:pemob_kilas/services/report_api_service.dart';
import 'package:pemob_kilas/services/user_api_service.dart';
import 'package:pemob_kilas/widgets/map/report_geo_data.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

ReportModel report(String id, {int upvotes = 0, DateTime? createdAt}) =>
    ReportModel.fromMap({
      'id': id,
      'user_id': 'saya',
      'author_name': 'Nama',
      'author_username': 'saya',
      'category': id.startsWith('info')
          ? 'informasi_penting'
          : 'kondisi_kampus',
      'title': 'Laporan $id',
      'description': 'Keterangan',
      'created_at': (createdAt ?? DateTime.now()).toIso8601String(),
      'upvote_count': upvotes,
      'media': [],
    });

CampusUserItem user(String username) =>
    CampusUserItem.fromJson({'user_id': username, 'username': username});

/// Feed tiruan yang mencatat permintaan upvote.
class FakeReports extends Fake
    with ChangeNotifier
    implements ReportRepository {
  final List<(String, bool, int)> upvotes = [];
  Object? failure;
  ReportFilter? lastFilter;

  @override
  List<ReportModel> reports = [];
  @override
  int? totalCount;
  @override
  int contentRevision = 0;
  @override
  int get length => reports.length;

  @override
  Future<bool> refresh({ReportFilter? filter}) async {
    lastFilter = filter;
    if (failure != null) throw failure!;
    return true;
  }

  @override
  Future<bool> syncUpvote(String id, bool isUpvoted, int count) async {
    upvotes.add((id, isUpvoted, count));
    return true;
  }
}

class FakeProfiles extends Fake
    with ChangeNotifier
    implements UserProfileRepository {
  final Map<String, PersonalStatsData> byPeriod = {};
  final List<String> requested = [];
  final List<String?> loggedReports = [];
  Completer<void>? gate;

  @override
  UserProfileModel profile = const UserProfileModel(
    userId: 'saya',
    email: '',
    username: '@saya',
    nama: 'Saya',
    bio: '',
  );
  @override
  List<ReportModel> myReports = [];
  @override
  bool hasLoadedStats = false;
  @override
  bool isLoadingStats = false;
  @override
  String? statsError;

  @override
  PersonalStatsData? statsForPeriod(String period) => byPeriod[period];

  @override
  Future<PersonalStatsData?> fetchMyStats({String period = 'semua'}) async {
    requested.add(period);
    await gate?.future;
    return byPeriod[period];
  }

  @override
  void addActivity({
    required ActivityActionType actionType,
    required String title,
    required String description,
    String? reportId,
  }) => loggedReports.add(reportId);
}

class FakeUsers extends Fake implements CampusUserRepository {
  FakeUsers({this.onSearch, this.onLookup});

  final Future<List<CampusUserItem>> Function(String)? onSearch;
  final UserLookupResult Function(String)? onLookup;

  @override
  Future<List<CampusUserItem>> search(String query) => onSearch!(query);
  @override
  Future<UserLookupResult> lookup(String username) async =>
      onLookup!(username);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  sqfliteFfiInit();

  late AppDatabase database;
  late SearchHistoryRepository history;

  setUp(() {
    database = AppDatabase.forTesting(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    history = SearchHistoryRepository(
      dao: SearchHistoryDao(database: database, userId: () async => 'saya'),
    );
  });
  tearDown(() => database.close());

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 30));

  group('Filter laporan (FR-B3)', () {
    test('Draft baru berlaku setelah diterapkan dan masuk riwayat', () async {
      final reports = FakeReports()
        ..reports = [report('1'), report('info-2')]
        ..totalCount = 7;
      final vm = ReportFilterViewModel(
        history: history,
        reports: reports,
        profiles: FakeProfiles(),
      );
      expect(vm.countOf(ReportCategory.kondisiKampus), 1);
      vm
        ..toggleCategory(ReportCategory.kondisiKampus)
        ..selectSort(SortMode.upvoteTerbanyak);
      expect(reports.lastFilter, isNull);
      expect(vm.appliedResult, isNull);

      expect(await vm.apply(' lampu '), FilterApplyStatus.applied);
      expect(reports.lastFilter!.category, 'informasi_penting');
      expect(reports.lastFilter!.sort, 'terpopuler');
      expect(reports.lastFilter!.query, 'lampu');
      expect(vm.appliedResult!.resultCount, 7);
      await settle();
      expect(vm.history.single.keyword, 'lampu');

      vm.reset();
      expect(vm.isSelected(ReportCategory.kondisiKampus), true);
      expect(vm.appliedResult!.sortMode, SortMode.upvoteTerbanyak);
      vm.dispose();
    });

    test('Tanpa kategori ditolak; gagal tidak mengubah apa pun', () async {
      final reports = FakeReports()..failure = const ReportException('offline');
      final vm = ReportFilterViewModel(
        history: history,
        reports: reports,
        profiles: FakeProfiles(),
      );
      expect(await vm.apply('lampu'), FilterApplyStatus.failed);
      expect(vm.isApplying, false);
      expect(vm.appliedResult, isNull);

      reports.lastFilter = null;
      ReportCategory.values.forEach(vm.toggleCategory);
      expect(await vm.apply('lampu'), FilterApplyStatus.noCategory);
      expect(reports.lastFilter, isNull);
      await settle();
      expect(vm.history, isEmpty);
      vm.dispose();
    });

    test('Upvote dari hasil pencarian dikirim ke server', () async {
      final reports = FakeReports()..reports = [report('1')];
      final profiles = FakeProfiles();
      final vm = ReportFilterViewModel(
        history: history,
        reports: reports,
        profiles: profiles,
      );
      await vm.upvote(vm.results.single, true, 1);
      await vm.upvote(vm.results.single, false, 0);
      expect(reports.upvotes, [('1', true, 1), ('1', false, 0)]);
      expect(profiles.loggedReports, ['1']);
      vm.dispose();
    });
  });

  group('Cari pengguna (FR-B4)', () {
    test('Hanya kata terakhir yang dicari; hasil lama diabaikan', () async {
      final calls = <String>[];
      final slow = Completer<List<CampusUserItem>>();
      final vm = UserSearchViewModel(
        history: history,
        users: FakeUsers(
          onSearch: (query) {
            calls.add(query);
            return query == 'lama' ? slow.future : Future.value([user(query)]);
          },
        ),
      );
      const wait = Duration(milliseconds: 400);
      vm
        ..search('la')
        ..search('lama');
      await Future<void>.delayed(wait);
      vm.search(' @baru ');
      await Future<void>.delayed(wait);
      slow.complete([user('lama')]);
      await settle();
      expect(calls, ['lama', 'baru']);
      expect(vm.results.single.username, 'baru');
      expect(vm.isSearching, false);

      vm.search('');
      expect(vm.results, isEmpty);
      expect(vm.isSearching, false);
      vm.dispose();
    });

    test('Kegagalan ditampilkan, bukan dianggap tidak ada hasil', () async {
      final vm = UserSearchViewModel(
        history: history,
        users: FakeUsers(
          onSearch: (_) async => throw const UserApiException('offline'),
        ),
      )..search('ahmad');
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(vm.error, 'offline');
      expect(vm.isSearching, false);
      vm.dispose();
    });
  });

  group('QR Profil (FR-B5)', () {
    test('Setiap hasil dibedakan; username selalu diperiksa ke server', () async {
      final looked = <String>[];
      var codes = <String?>[];
      final vm = QrScanViewModel(
        users: FakeUsers(
          onLookup: (name) {
            looked.add(name);
            return switch (name) {
              'zakky' => UserLookupSuccess(user('zakky')),
              'offline' => const UserLookupNetworkError('offline'),
              _ => UserLookupNotFound(name),
            };
          },
        ),
        readImage: (path) async =>
            path == 'rusak' ? throw StateError('rusak') : codes,
      );

      Future<QrScanStatus> text(String raw) async =>
          (await vm.scanText(raw)).status;
      expect(await text('https://evil.test/u/zakky'), QrScanStatus.notKilasQr);
      expect(looked, isEmpty);
      expect(await text('https://kilas.app/u/zakky'), QrScanStatus.found);
      expect(vm.result!.user!.username, 'zakky');
      expect(await text('tidakada'), QrScanStatus.userNotFound);
      expect(vm.result!.user, isNull);
      expect(await text('offline'), QrScanStatus.offline);

      Future<QrScanStatus> image(List<String?> found) async {
        codes = found;
        return (await vm.scanImage('gambar')).status;
      }

      expect(await image([]), QrScanStatus.noQrInImage);
      expect(await image([null]), QrScanStatus.emptyQr);
      expect(
        await image(['https://evil.test', 'https://kilas.app/u/zakky']),
        QrScanStatus.found,
      );
      expect(
        (await vm.scanImage('rusak')).status,
        QrScanStatus.unreadableImage,
      );
      expect(vm.isProcessing, false);
      vm.clearResult();
      expect(vm.result, isNull);
      vm.dispose();
    });
  });

  group('Statistik (FR-B6)', () {
    test('Tidak menebak angka dari feed Timeline', () async {
      final profiles = FakeProfiles()..gate = Completer();
      final reports = FakeReports()..reports = [report('1', upvotes: 99)];
      final vm = PersonalStatsViewModel(profiles: profiles, reports: reports);
      expect(vm.isLoading, true);
      expect(vm.stats, isNull);
      profiles
        ..statsError = 'Tidak dapat terhubung ke server.'
        ..gate!.complete();
      await settle();
      expect(vm.isLoading, false);
      expect(vm.stats, isNull);
      expect(vm.error, isNotNull);
      vm.dispose();
    });

    test('Periode yang gagal dimuat dihitung dari laporan sendiri', () async {
      final profiles = FakeProfiles()
        ..hasLoadedStats = true
        ..statsError = 'offline'
        ..myReports = [
          report('1', upvotes: 3),
          report('info-2', upvotes: 5),
          report('3', upvotes: 9, createdAt: DateTime(2020, 1, 5)),
        ];
      final reports = FakeReports();
      final vm = PersonalStatsViewModel(profiles: profiles, reports: reports)
        ..selectPeriod(StatsPeriod.bulanIni);
      await settle();
      final stats = vm.stats!;
      expect(profiles.requested, ['semua', 'bulan']);
      expect(vm.isStale, true);
      expect(stats.allTimeReports, 3);
      expect(stats.totalReports, 2);
      expect(stats.totalUpvotesReceived, 8);
      expect(stats.kondisiKampusCount, 1);
      expect(stats.informasiPentingCount, 1);
      expect(stats.topReport!.id, 'info-2');
      expect(stats.trendValues.reduce((a, b) => a + b), 8);

      reports
        ..contentRevision = 1
        ..notifyListeners();
      expect(profiles.requested, ['semua', 'bulan', 'bulan']);
      vm.dispose();
    });
  });

  group('Peta (FR-B2)', () {
    ReportGeoData point(String id, double lat, {bool info = false}) =>
        ReportGeoData(
          id: id,
          title: id,
          category: info ? 'Informasi Penting' : 'Kondisi Kampus',
          position: LatLng(lat, 100.46),
        );

    test('Filter, kumpulan titik, dan titik terdekat', () async {
      final vm = MapViewModel(
        reports: FakeReports(),
        loadReports: () async => [
          point('b', -0.9140),
          point('a', -0.9141),
          point('jauh', -0.9200, info: true),
        ],
      );
      await settle();
      expect(vm.visibleReports.length, 3);

      vm.select(vm.visibleReports.first);
      expect((vm.clusterSize, vm.clusterIndex), (2, 1));
      vm.moveInCluster(1);
      expect(vm.selected!.id, 'a');

      expect(vm.nearestTo(const LatLng(-0.9205, 100.46))!.id, 'jauh');
      expect(vm.nearestTo(const LatLng(-0.9300, 100.46)), isNull);

      expect(vm.toggleCategory('Informasi Penting'), true);
      expect(vm.selected, isNull);
      expect(vm.visibleReports.length, 2);
      expect(vm.toggleCategory('Kondisi Kampus'), false);
      vm.dispose();
    });
  });

  testWidgets('Layar Cari & Filter: pindah tab, validasi, dan reset', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: SearchFilterScreen(
          initialFilter: SearchFilterResult(
            query: 'lampu',
            categories: {ReportCategory.kondisiKampus},
            sortMode: SortMode.terbaru,
            timeRange: TimeRange.semua,
            resultCount: 0,
          ),
        ),
      ),
    );
    expect(find.text('lampu'), findsOneWidget);
    await tester.tap(find.text('Kondisi Kampus'));
    await tester.pump();
    await tester.tap(find.text('Terapkan filter'));
    await tester.pump();
    expect(
      find.text('Pilih minimal satu kategori untuk menerapkan filter'),
      findsOneWidget,
    );
    await tester.tap(find.text('Reset'));
    await tester.pump();
    expect(find.text('lampu'), findsNothing);

    // Awalan "@" berpindah otomatis ke pencarian akun.
    await tester.enterText(find.byType(TextField), '@za');
    await tester.pump();
    expect(find.text('Mencari akun mahasiswa...'), findsOneWidget);
    expect(find.text('Terapkan filter'), findsNothing);
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(find.text('Cari Mahasiswa Kampus'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });
}
