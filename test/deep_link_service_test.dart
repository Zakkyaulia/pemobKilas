import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pemob_kilas/services/deep_link_service.dart';

const _id = 'e646d96c-df80-4b3d-96f8-98321decac5e';

void main() {
  test('parseReportId hanya menerima tautan laporan KILAS', () {
    String? parse(String value) => DeepLinkService.parseReportId(Uri.parse(value));

    expect(parse('https://kilas-api.onrender.com/p/$_id'), _id);
    expect(parse('https://kilas-api.onrender.com/p/$_id?fbclid=x'), _id);
    expect(parse('kilas://p/$_id'), _id);

    for (final bad in [
      '/',
      'http://kilas-api.onrender.com/p/$_id',
      'https://kilas-api.onrender.com.evil.test/p/$_id',
      'https://kilas-api.onrender.com/p/abc',
      'https://kilas-api.onrender.com/p/$_id/extra',
      'https://kilas-api.onrender.com/api/$_id',
      'kilas://u/zakky',
    ]) {
      expect(parse(bad), isNull, reason: bad);
    }
  });

  testWidgets('tautan ditahan sampai MainScreen siap lalu dibuka sekali', (
    tester,
  ) async {
    final key = GlobalKey<NavigatorState>();
    final opened = <Object?>[];
    final service = DeepLinkService(key);

    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        home: const SizedBox(),
        onGenerateRoute: (settings) {
          opened.add(settings.arguments);
          return MaterialPageRoute<void>(builder: (_) => const SizedBox());
        },
      ),
    );

    Future<bool> open(String link) => service.didPushRouteInformation(
      RouteInformation(uri: Uri.parse(link)),
    );

    expect(await open('https://kilas-api.onrender.com/p/$_id'), isTrue);
    expect(opened, isEmpty);

    service.onMainScreenReady();
    expect(opened, [_id]);

    // MainScreen baru muncul sebelum yang lama dibuang: tetap siap.
    service
      ..onMainScreenReady()
      ..onMainScreenDisposed();
    expect(opened, [_id]);
    expect(await open('kilas://p/$_id'), isTrue);
    expect(opened, [_id, _id]);

    expect(await open('https://example.com/p/$_id'), isFalse);
    await tester.pumpAndSettle();
  });
}
