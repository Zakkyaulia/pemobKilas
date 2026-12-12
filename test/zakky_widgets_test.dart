import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:pemob_kilas/screens/home/models/report_model.dart';
import 'package:pemob_kilas/screens/profile/data/campus_users_data.dart';
import 'package:pemob_kilas/screens/profile/data/user_profile_repository.dart';
import 'package:pemob_kilas/screens/profile/personal_stats_dashboard_screen.dart';
import 'package:pemob_kilas/screens/profile/public_profile_screen.dart';
import 'package:pemob_kilas/screens/profile/view_models/personal_stats_view_model.dart';
import 'package:pemob_kilas/screens/profile/view_models/public_profile_view_model.dart';
import 'package:pemob_kilas/screens/profile/view_models/qr_scan_view_model.dart';
import 'package:pemob_kilas/screens/profile/widgets/qr_profile_sheet.dart';
import 'package:pemob_kilas/services/report_api_service.dart' show ReportPage;
import 'package:pemob_kilas/theme/app_theme.dart';
import 'package:pemob_kilas/theme/home_colors.dart';
import 'package:pemob_kilas/utils/command.dart';
import 'package:pemob_kilas/utils/result.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: AppTheme.light.copyWith(
    extensions: <ThemeExtension<dynamic>>[StatusColors.light],
  ),
  home: child,
);

ReportModel _sampleReport({
  String id = 'rep-1',
  String title = 'Lampu koridor gedung FTI mati',
  String category = 'Kondisi Kampus',
  int upvotes = 9,
}) => ReportModel.fromMap({
  'id': id,
  'user_id': 'u-zakky',
  'author_name': 'Zakky Pratama',
  'author_username': 'zakky',
  'category': category,
  'title': title,
  'description': 'Lampu koridor lantai 2 padam sejak malam.',
  'location_name': 'Gedung FTI Unand',
  'upvote_count': upvotes,
  'created_at': '2026-04-10T09:00:00.000Z',
});

/// Fake ViewModel murni tanpa jaringan untuk menguji UI Dashboard Kontribusi (FR-B6).
class _FakePersonalStatsViewModel extends ChangeNotifier
    implements PersonalStatsViewModel {
  _FakePersonalStatsViewModel({this.stats, this.error});

  @override
  StatsPeriod period = StatsPeriod.semuaWaktu;

  @override
  final String username = 'zakky';

  @override
  bool isLoading = false;

  @override
  String? error;

  @override
  PersonalStatsData? stats;

  @override
  bool get isStale => stats != null && error != null;

  int refreshCalls = 0;

  @override
  late final Command0<PersonalStatsData?> refreshCommand =
      Command0<PersonalStatsData?>(() async {
        await refresh();
        return Result.ok(stats);
      });

  @override
  Future<void> refresh() async {
    refreshCalls++;
  }

  @override
  void dispose() {
    refreshCommand.dispose();
    super.dispose();
  }

  @override
  void selectPeriod(StatsPeriod next) {
    if (period == next) return;
    period = next;
    notifyListeners();
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('PersonalStatsDashboardScreen widget (FR-B6)', () {
    testWidgets('menampilkan metrik statistik, kategori, dan laporan terpopuler',
        (tester) async {
      final top = _sampleReport(
        title: 'Air keran mushalla FTI tidak mengalir',
        upvotes: 14,
      );
      final vm = _FakePersonalStatsViewModel(
        stats: PersonalStatsData(
          period: 'semua',
          allTimeReports: 5,
          allTimeUpvotes: 27,
          totalReports: 5,
          reportsThisMonth: 2,
          totalUpvotesReceived: 27,
          kondisiKampusCount: 3,
          informasiPentingCount: 2,
          trendUnit: 'Bulan',
          trendLabels: const ['Jan', 'Feb', 'Mar', 'Apr'],
          trendValues: const [3, 5, 7, 12],
          topReport: top,
        ),
      );
      addTearDown(vm.dispose);

      await tester.pumpWidget(
        _wrap(PersonalStatsDashboardScreen(viewModel: vm)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kontribusi Saya'), findsOneWidget);
      expect(find.text('5'), findsWidgets);
      expect(find.text('27'), findsWidgets);
      expect(find.text('Kondisi Kampus'), findsWidgets);
      expect(find.text('Informasi Penting'), findsWidgets);
      expect(find.text('Air keran mushalla FTI tidak mengalir'), findsOneWidget);
    });

    testWidgets('menampilkan state error dan tombol Coba Lagi saat gagal muat',
        (tester) async {
      final vm = _FakePersonalStatsViewModel(
        stats: null,
        error: 'Tidak dapat terhubung ke server.',
      );
      addTearDown(vm.dispose);

      await tester.pumpWidget(
        _wrap(PersonalStatsDashboardScreen(viewModel: vm)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tidak dapat terhubung ke server.'), findsOneWidget);
      expect(find.text('Coba lagi'), findsOneWidget);

      await tester.tap(find.text('Coba lagi'));
      await tester.pump();
      expect(vm.refreshCalls, 1);
    });

    testWidgets('menampilkan empty state untuk pengguna baru (0 laporan)', (
      tester,
    ) async {
      final vm = _FakePersonalStatsViewModel(
        stats: const PersonalStatsData(
          period: 'semua',
          allTimeReports: 0,
          allTimeUpvotes: 0,
          totalReports: 0,
          reportsThisMonth: 0,
          totalUpvotesReceived: 0,
          kondisiKampusCount: 0,
          informasiPentingCount: 0,
          trendUnit: 'Bulan',
          trendLabels: [],
          trendValues: [],
          topReport: null,
        ),
      );
      addTearDown(vm.dispose);

      await tester.pumpWidget(
        _wrap(PersonalStatsDashboardScreen(viewModel: vm)),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Belum ada laporan. Buat laporan pertamamu.'),
        findsOneWidget,
      );
    });
  });

  group('PublicProfileScreen widget (FR-B4 & FR-B5)', () {
    testWidgets(
      'menampilkan identitas publik, statistik, laporan, dan menyembunyikan data privat',
      (tester) async {
        final user = CampusUserItem.fromJson({
          'user_id': 'u-zakky',
          'nama': 'Zakky Pratama',
          'username': 'zakky',
          'jurusan': 'Sistem Informasi',
          'fakultas': 'Teknologi Informasi',
          'bio': 'Aktif melaporkan kondisi fasilitas kampus.',
          'total_reports': 4,
          'total_upvotes': 19,
        });
        final report = _sampleReport(title: 'Proyektor ruang B201 buram');

        final vm = PublicProfileViewModel(
          username: 'zakky',
          loadUser: (_) async => user,
          loadReports: ({
            required String userId,
            required int page,
            required int limit,
          }) async => ReportPage(items: [report], hasMore: false, total: 1),
        );
        addTearDown(vm.dispose);

        await vm.refresh();

        await tester.pumpWidget(
          _wrap(
            PublicProfileScreen(
              name: user.name,
              username: user.username,
              viewModel: vm,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Zakky Pratama'), findsWidgets);
        expect(find.text('@zakky'), findsWidgets);
        expect(find.textContaining('Sistem Informasi'), findsWidgets);
        expect(find.text('Proyektor ruang B201 buram'), findsOneWidget);
        // Privasi: tab Bookmark dan QR Profil tidak boleh muncul di profil orang lain.
        expect(find.text('Bookmark'), findsNothing);
        expect(find.text('QR Profil Mahasiswa'), findsNothing);
      },
    );
  });

  group('QrProfileSheet widget (FR-B5)', () {
    testWidgets(
      'menampilkan tab QR Saya & Pindai QR serta feedback validasi QR tidak valid',
      (tester) async {
        final scanVm = QrScanViewModel(readImage: (_) async => const []);
        addTearDown(scanVm.dispose);

        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: QrProfileSheet(
                scanViewModel: scanVm,
                skipInitialFetch: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('QR Profil Mahasiswa'), findsOneWidget);
        expect(find.text('QR Saya'), findsOneWidget);
        expect(find.text('Pindai QR'), findsOneWidget);

        // Pindah ke tab Pindai QR dan uji hasil validasi QR non-KILAS.
        await tester.tap(find.text('Pindai QR'));
        await tester.pumpAndSettle();

        await scanVm.scanText('https://example.com/bukan-kilas');
        await tester.pumpAndSettle();

        expect(find.text('Bukan QR Profil KILAS'), findsOneWidget);
      },
    );
  });
}
