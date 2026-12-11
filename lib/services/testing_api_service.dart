import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import 'auth_session_service.dart';

/// Kesalahan dari endpoint Menu Testing, berisi pesan siap tampil.
class TestingApiException implements Exception {
  const TestingApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Laporan milik pengguna yang bisa dipakai untuk uji milestone upvote.
class TestReportOption {
  const TestReportOption({
    required this.id,
    required this.title,
    required this.upvoteCount,
  });

  final String id;
  final String title;
  final int upvoteCount;

  factory TestReportOption.fromJson(Map<String, dynamic> json) =>
      TestReportOption(
        id: json['id'].toString(),
        title: (json['title'] ?? '').toString(),
        upvoteCount: (json['upvote_count'] as num?)?.toInt() ?? 0,
      );
}

/// Status Menu Testing dari backend (GET /api/testing/notifications).
class NotificationTestStatus {
  const NotificationTestStatus({
    required this.enabled,
    required this.pushEnabled,
    required this.deviceCount,
    required this.milestones,
    required this.reports,
  });

  /// `ENABLE_TEST_NOTIFICATIONS=true` di backend.
  final bool enabled;

  /// Backend punya kredensial FCM sehingga push benar-benar dikirim.
  final bool pushEnabled;

  /// Jumlah perangkat akun ini yang terdaftar untuk push.
  final int deviceCount;

  final List<int> milestones;
  final List<TestReportOption> reports;

  factory NotificationTestStatus.fromJson(Map<String, dynamic> json) =>
      NotificationTestStatus(
        enabled: json['enabled'] == true,
        pushEnabled: json['push_enabled'] == true,
        deviceCount: (json['device_count'] as num?)?.toInt() ?? 0,
        milestones: ((json['milestones'] as List?) ?? const [25, 50, 100])
            .map((e) => (e as num).toInt())
            .toList(),
        reports: ((json['reports'] as List?) ?? const [])
            .map((e) => TestReportOption.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

/// Hasil pengiriman notifikasi uji.
class NotificationTestResult {
  const NotificationTestResult({
    required this.title,
    required this.delaySeconds,
    required this.scheduled,
    required this.pushEnabled,
    this.pushSkippedReason,
  });

  final String title;
  final int delaySeconds;
  final bool scheduled;
  final bool pushEnabled;

  /// Alasan push tidak terkirim (mis. `no_device`), bila dikirim langsung.
  final String? pushSkippedReason;
}

/// Klien HTTP untuk Menu Testing (`/api/testing`).
abstract final class TestingApiService {
  static const String pengingatHarian = 'pengingat_harian';
  static const String upvoteMilestone = 'upvote_milestone';

  static Uri _uri() =>
      Uri.parse('${AppConfig.baseUrl}/api/testing/notifications');

  static Future<Map<String, String>> _headers() async {
    final token = await AuthSessionService.getToken();
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static Map<String, dynamic> _decode(http.Response response) {
    Map<String, dynamic> body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      body = const {};
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return (body['data'] as Map<String, dynamic>?) ?? const {};
    }

    final error = body['error'] as Map<String, dynamic>?;
    final details = error?['details'];
    final detailMessage = details is List && details.isNotEmpty
        ? (details.first as Map<String, dynamic>)['message']?.toString()
        : null;
    throw TestingApiException(
      detailMessage ??
          error?['message']?.toString() ??
          'Terjadi kesalahan (kode ${response.statusCode}).',
    );
  }

  /// Mengambil status menu testing dan daftar laporan milik pengguna.
  static Future<NotificationTestStatus> getStatus() async {
    try {
      final response = await http
          .get(_uri(), headers: await _headers())
          .timeout(AppConfig.requestTimeout);
      return NotificationTestStatus.fromJson(_decode(response));
    } on TestingApiException {
      rethrow;
    } catch (_) {
      throw const TestingApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.',
      );
    }
  }

  /// Meminta backend mengirim notifikasi uji ke akun ini.
  static Future<NotificationTestResult> send({
    required String type,
    String? reportId,
    int? milestone,
    int delaySeconds = 0,
  }) async {
    try {
      final response = await http
          .post(
            _uri(),
            headers: await _headers(),
            body: jsonEncode({
              'type': type,
              'report_id': ?reportId,
              'milestone': ?milestone,
              'delay_seconds': delaySeconds,
            }),
          )
          .timeout(AppConfig.requestTimeout);
      final data = _decode(response);
      final push = data['push'] as Map<String, dynamic>?;
      return NotificationTestResult(
        title: (data['title'] ?? '').toString(),
        delaySeconds: (data['delay_seconds'] as num?)?.toInt() ?? delaySeconds,
        scheduled: data['scheduled'] == true,
        pushEnabled: data['push_enabled'] == true,
        pushSkippedReason: push?['skipped']?.toString(),
      );
    } on TestingApiException {
      rethrow;
    } catch (_) {
      throw const TestingApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.',
      );
    }
  }
}
