import 'package:flutter/material.dart';

import '../screens/home/data/report_repository.dart';
import '../screens/home/models/report_model.dart';
import '../screens/home/report_detail_screen.dart';
import '../screens/main_screen.dart';
import '../screens/report/create_report_screen.dart';
import '../screens/report/draft_screen.dart';
import '../services/report_api_service.dart';

/// Konfigurasi rute navigasi aplikasi KILAS untuk deep-link & notifikasi in-app.
class AppRoutes {
  AppRoutes._();

  static const String home = '/home';
  static const String detail = '/detail';

  /// Layar buat laporan; tujuan notifikasi pengingat harian (FR-B7).
  static const String createReport = '/report/create';

  /// Layar draft laporan; tujuan notifikasi pengingat draft lokal (FR-C6).
  static const String drafts = '/drafts';

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case home:
        return MaterialPageRoute<void>(
          builder: (_) => const MainScreen(),
          settings: settings,
        );

      case createReport:
        return MaterialPageRoute<void>(
          builder: (_) => const CreateReportScreen(),
          settings: settings,
        );

      case drafts:
        return MaterialPageRoute<void>(
          builder: (_) => const DraftScreen(),
          settings: settings,
        );

      case detail:
        final args = settings.arguments;
        if (args is ReportModel) {
          return MaterialPageRoute<void>(
            builder: (_) => ReportDetailScreen(report: args),
            settings: settings,
          );
        }
        if (args is String && args.isNotEmpty) {
          return MaterialPageRoute<void>(
            builder: (_) => _ReportDetailByIdScreen(reportId: args),
            settings: settings,
          );
        }
        return null;

      default:
        return null;
    }
  }

  static Route<dynamic> onUnknownRoute(RouteSettings settings) {
    return MaterialPageRoute<void>(
      builder: (_) => _NotFoundScreen(routeName: settings.name),
      settings: settings,
    );
  }
}

/// Layar perantara untuk membuka [ReportDetailScreen] dari ID laporan
/// yang dibawa oleh item notifikasi atau riwayat aktivitas.
class _ReportDetailByIdScreen extends StatefulWidget {
  const _ReportDetailByIdScreen({required this.reportId});

  final String reportId;

  @override
  State<_ReportDetailByIdScreen> createState() =>
      _ReportDetailByIdScreenState();
}

class _ReportDetailByIdScreenState extends State<_ReportDetailByIdScreen> {
  ReportModel? _report;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  Future<void> _loadReport() async {
    final local = ReportRepository.instance.findById(widget.reportId);
    if (local != null) {
      if (!mounted) return;
      setState(() {
        _report = local;
        _isLoading = false;
      });
      return;
    }

    try {
      final remote = await ReportApiService.getReportById(widget.reportId);
      if (!mounted) return;
      setState(() {
        _report = remote;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _report = null;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Memuat Laporan')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_report == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Laporan Tidak Ditemukan')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.article_outlined, size: 56, color: Colors.grey),
                const SizedBox(height: 12),
                const Text(
                  'Laporan ini sudah tidak tersedia atau telah dihapus.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ReportDetailScreen(report: _report!);
  }
}

/// Halaman cadangan untuk route yang tidak dikenal.
class _NotFoundScreen extends StatelessWidget {
  const _NotFoundScreen({this.routeName});

  final String? routeName;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Halaman Tidak Ditemukan')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.search_off, size: 72),
              const SizedBox(height: 12),
              Text('Route "$routeName" tidak terdaftar.'),
            ],
          ),
        ),
      ),
    );
  }
}
