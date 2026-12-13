import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pemob_kilas/screens/home/models/report_model.dart';
import 'package:pemob_kilas/utils/report_share_helper.dart';

ReportModel _sampleReport({
  String id = 'rep-123',
  String? title = 'AC Ruang Kuliah GKB C 204 bocor',
  String badgeLabel = ReportCategories.kondisiKampus,
  String? locationName = 'Gedung GKB C UNAND',
}) {
  return ReportModel(
    id: id,
    cardType: CardType.report,
    authorName: 'Ghezy',
    avatarBgColor: const Color(0xFFE2E8F0),
    avatarFgColor: const Color(0xFF006A61),
    metaIcon: Icons.location_on,
    metaIconColor: const Color(0xFF006A61),
    metaText: '${locationName ?? 'Kampus UNAND'} • Baru saja',
    locationName: locationName,
    badgeLabel: badgeLabel,
    badgeVariant: BadgeVariant.dot,
    badgeDotColor: const Color(0xFFF59E0B),
    badgeBgColor: const Color(0xFFFEF3C7),
    badgeTextColor: const Color(0xFF92400E),
    title: title,
    description: 'Air menetes di bangku tengah.',
    upvoteCount: 10,
  );
}

void main() {
  tearDown(() {
    ReportShareHelper.setShareExecutorForTesting(null);
  });

  group('ReportShareHelper', () {
    test('buildReportUrl menghasilkan tautan https://kilas-api.onrender.com/p/<id>', () {
      expect(
        ReportShareHelper.buildReportUrl('  abc-42  '),
        'https://kilas-api.onrender.com/p/abc-42',
      );
    });

    test('buildShareText menyertakan kategori, judul, lokasi, dan tautan', () {
      final text = ReportShareHelper.buildShareText(_sampleReport());
      expect(text, contains('[Kondisi Kampus] AC Ruang Kuliah GKB C 204 bocor'));
      expect(text, contains('Lokasi: Gedung GKB C UNAND'));
      expect(text, contains('https://kilas-api.onrender.com/p/rep-123'));
    });

    testWidgets('showShareSheet memanggil share executor saat pilih Bagikan', (
      tester,
    ) async {
      String? sharedText;
      String? sharedSubject;
      ReportShareHelper.setShareExecutorForTesting(({
        required String text,
        String? subject,
        Rect? sharePositionOrigin,
      }) async {
        sharedText = text;
        sharedSubject = subject;
      });

      final report = _sampleReport();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () =>
                    ReportShareHelper.showShareSheet(context, report),
                child: const Text('Buka Share'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Buka Share'));
      await tester.pumpAndSettle();

      expect(find.text('Bagikan Laporan'), findsOneWidget);
      expect(find.text('https://kilas-api.onrender.com/p/rep-123'), findsOneWidget);

      await tester.tap(find.text('Bagikan ke Aplikasi Lain'));
      await tester.pumpAndSettle();

      expect(sharedSubject, 'AC Ruang Kuliah GKB C 204 bocor');
      expect(sharedText, contains('https://kilas-api.onrender.com/p/rep-123'));
    });

    testWidgets('Bagikan tetap jalan dari daftar sliver (Beranda)', (
      tester,
    ) async {
      String? sharedText;
      ReportShareHelper.setShareExecutorForTesting(({
        required String text,
        String? subject,
        Rect? sharePositionOrigin,
      }) async {
        sharedText = text;
      });

      // Context milik sliver: render object-nya bukan RenderBox.
      late BuildContext sliverContext;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                Builder(
                  builder: (context) {
                    sliverContext = context;
                    return SliverList.list(children: const [Text('Laporan')]);
                  },
                ),
              ],
            ),
          ),
        ),
      );

      await ReportShareHelper.shareViaSystemSheet(
        sliverContext,
        _sampleReport(),
      );
      expect(sharedText, contains('/p/rep-123'));
    });
  });
}
