import 'package:flutter/widgets.dart';

import '../config/app_config.dart';
import '../routes/app_routes.dart';

/// Membuka laporan dari tautan yang dibagikan (FR-A4).
///
/// Tautan yang dikenali: `https://<server KILAS>/p/<id>` dan `kilas://p/<id>`.
/// Bila aplikasi belum siap (splash atau belum login), tautan disimpan dan
/// dibuka setelah MainScreen tampil.
class DeepLinkService with WidgetsBindingObserver {
  DeepLinkService(this.navigatorKey);

  final GlobalKey<NavigatorState> navigatorKey;

  static final RegExp _uuid = RegExp(
    r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  /// Jumlah MainScreen yang aktif. Saat pergantian layar, MainScreen baru dapat
  /// muncul sebelum yang lama dibuang, jadi penanda bool tidak cukup.
  int _mainScreens = 0;
  String? _pendingReportId;

  /// Dipanggil sebelum `runApp` agar tautan diterima lebih dulu daripada
  /// penanganan rute bawaan [WidgetsApp].
  void init() {
    final binding = WidgetsBinding.instance..addObserver(this);
    final initial = Uri.tryParse(binding.platformDispatcher.defaultRouteName);
    if (initial != null) _pendingReportId = parseReportId(initial);
  }

  /// ID laporan dari [uri], atau null bila bukan tautan laporan KILAS.
  static String? parseReportId(Uri uri) {
    final String id;
    if (uri.scheme == 'kilas' && uri.host == 'p') {
      if (uri.pathSegments.length != 1) return null;
      id = uri.pathSegments.single;
    } else if (uri.scheme == 'https' &&
        uri.host == Uri.parse(AppConfig.shareBaseUrl).host) {
      if (uri.pathSegments.length != 2 || uri.pathSegments.first != 'p') {
        return null;
      }
      id = uri.pathSegments.last;
    } else {
      return null;
    }
    return _uuid.hasMatch(id) ? id.toLowerCase() : null;
  }

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async {
    final id = parseReportId(routeInformation.uri);
    if (id == null) return false;
    _pendingReportId = id;
    _openPending();
    return true;
  }

  void onMainScreenReady() {
    _mainScreens++;
    _openPending();
  }

  void onMainScreenDisposed() => _mainScreens--;

  void _openPending() {
    final id = _pendingReportId;
    final navigator = navigatorKey.currentState;
    if (id == null || navigator == null || _mainScreens == 0) return;
    _pendingReportId = null;
    navigator.pushNamed(AppRoutes.detail, arguments: id);
  }
}
