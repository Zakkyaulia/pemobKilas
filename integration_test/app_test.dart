import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:integration_test/integration_test.dart';

import 'package:pemob_kilas/screens/auth/login_screen.dart';
import 'package:pemob_kilas/screens/home/models/report_model.dart';
import 'package:pemob_kilas/screens/profile/data/campus_users_data.dart';
import 'package:pemob_kilas/screens/profile/public_profile_screen.dart';
import 'package:pemob_kilas/screens/profile/view_models/public_profile_view_model.dart';
import 'package:pemob_kilas/screens/profile/view_models/qr_scan_view_model.dart';
import 'package:pemob_kilas/screens/profile/widgets/qr_profile_sheet.dart';
import 'package:pemob_kilas/services/report_api_service.dart' show ReportPage;
import 'package:pemob_kilas/theme/app_theme.dart';
import 'package:pemob_kilas/theme/home_colors.dart';

/// End-to-end integration test untuk alur utama aplikasi KILAS (FR-B4 & FR-B5).
///
/// Jalankan pada perangkat/emulator Android dengan:
/// `flutter test integration_test/app_test.dart`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  ThemeData lightTheme() => AppTheme.light.copyWith(
    extensions: <ThemeExtension<dynamic>>[StatusColors.light],
  );

  testWidgets('Alur validasi LoginScreen berjalan end-to-end', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: lightTheme(), home: const LoginScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.text('KILAS'), findsOneWidget);
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('Email tidak boleh kosong'), findsOneWidget);
  });

  testWidgets('Alur QR Profil -> validasi QR -> Profil Publik berjalan mulus', (
    tester,
  ) async {
    final scanVm = QrScanViewModel(readImage: (_) async => const []);
    addTearDown(scanVm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme(),
        home: Scaffold(
          body: QrProfileSheet(scanViewModel: scanVm, skipInitialFetch: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pindai QR'));
    await tester.pumpAndSettle();

    await scanVm.scanText('https://google.com');
    await tester.pumpAndSettle();
    expect(find.text('Bukan QR Profil KILAS'), findsOneWidget);

    final user = CampusUserItem.fromJson({
      'user_id': 'u-e2e',
      'nama': 'Nadia Putri',
      'username': 'nadiaputri',
      'jurusan': 'Teknik Komputer',
      'fakultas': 'Teknologi Informasi',
      'bio': 'Mahasiswa Unand',
      'total_reports': 2,
      'total_upvotes': 8,
    });
    final profileVm = PublicProfileViewModel(
      username: user.username,
      loadUser: (_) async => user,
      loadReports: ({
        required String userId,
        required int page,
        required int limit,
      }) async => ReportPage(
        items: [
          ReportModel.fromMap({
            'id': 'rep-e2e',
            'user_id': user.userId,
            'author_name': user.name,
            'author_username': user.username,
            'category': 'Kondisi Kampus',
            'title': 'Parkiran motor penuh di dekat perpustakaan',
            'description': 'Mohon penertiban parkir.',
            'location_name': 'Perpustakaan Unand',
            'upvote_count': 5,
            'created_at': '2026-04-11T08:00:00.000Z',
          }),
        ],
        hasMore: false,
        total: 1,
      ),
    );
    addTearDown(profileVm.dispose);
    await profileVm.refresh();

    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme(),
        home: PublicProfileScreen(
          name: user.name,
          username: user.username,
          viewModel: profileVm,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nadia Putri'), findsWidgets);
    expect(find.text('@nadiaputri'), findsWidgets);
    expect(
      find.text('Parkiran motor penuh di dekat perpustakaan'),
      findsOneWidget,
    );
  });
}
