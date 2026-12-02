import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../config/app_config.dart';
import '../../../services/auth_session_service.dart';
import '../../home/models/report_model.dart';
import '../models/user_profile_model.dart';

/// Model data statistik kontribusi pribadi dari endpoint `GET /api/users/me/stats` (FR-17 & FR-B6).
class PersonalStatsData {
  final String period;
  final int allTimeReports;
  final int allTimeUpvotes;
  final int totalReports;
  final int reportsThisMonth;
  final int totalUpvotesReceived;
  final int kondisiKampusCount;
  final int informasiPentingCount;
  final String trendUnit;
  final List<String> trendLabels;
  final List<int> trendValues;
  final ReportModel? topReport;

  const PersonalStatsData({
    required this.period,
    required this.allTimeReports,
    required this.allTimeUpvotes,
    required this.totalReports,
    required this.reportsThisMonth,
    required this.totalUpvotesReceived,
    required this.kondisiKampusCount,
    required this.informasiPentingCount,
    required this.trendUnit,
    required this.trendLabels,
    required this.trendValues,
    this.topReport,
  });

  factory PersonalStatsData.fromMap(Map<String, dynamic> map) {
    final byCategory = map['by_category'] is Map<String, dynamic>
        ? map['by_category'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final trend = map['trend'] is Map<String, dynamic>
        ? map['trend'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final rawLabels = trend['labels'] is List ? trend['labels'] as List : const [];
    final rawValues = trend['values'] is List ? trend['values'] as List : const [];
    final rawTopReport = map['top_report'];

    return PersonalStatsData(
      period: map['period'] as String? ?? 'semua',
      allTimeReports: (map['all_time_reports'] as num?)?.toInt() ??
          (map['total_reports'] as num?)?.toInt() ??
          0,
      allTimeUpvotes: (map['all_time_upvotes'] as num?)?.toInt() ??
          (map['total_upvotes_received'] as num?)?.toInt() ??
          0,
      totalReports: (map['total_reports'] as num?)?.toInt() ?? 0,
      reportsThisMonth: (map['reports_this_month'] as num?)?.toInt() ?? 0,
      totalUpvotesReceived: (map['total_upvotes_received'] as num?)?.toInt() ?? 0,
      kondisiKampusCount: (byCategory['kondisi_kampus'] as num?)?.toInt() ?? 0,
      informasiPentingCount: (byCategory['informasi_penting'] as num?)?.toInt() ?? 0,
      trendUnit: trend['unit'] as String? ?? 'Bulan',
      trendLabels: rawLabels.map((e) => e.toString()).toList(),
      trendValues: rawValues.map((e) => (e as num?)?.toInt() ?? 0).toList(),
      topReport: rawTopReport is Map<String, dynamic>
          ? ReportModel.fromMap(rawTopReport)
          : null,
    );
  }
}

/// Singleton repository untuk mengelola state profil pengguna dan log aktivitas pribadi.
class UserProfileRepository extends ChangeNotifier {
  UserProfileRepository._() {
    _profile = const UserProfileModel(
      userId: '',
      email: '',
      username: '',
      nama: 'Pengguna KILAS',
      bio: 'Mahasiswa aktif Universitas Andalas.',
      fotoProfil: null,
      pengingatAktif: true,
      fakultas: null,
      jurusan: null,
    );

    _activities = [
      ActivityLogItem(
        id: 'act-1',
        actionType: ActivityActionType.buatLaporan,
        title: 'Menerbitkan Laporan',
        description: 'AC Ruang Kuliah GKB C 204 bocor & tidak dingin',
        timestamp: DateTime.now().subtract(const Duration(minutes: 15)),
        reportId: 'post-1',
      ),
      ActivityLogItem(
        id: 'act-2',
        actionType: ActivityActionType.upvote,
        title: 'Memberikan Upvote',
        description: 'Upvote pada laporan Bundaran PKM UNAND',
        timestamp: DateTime.now().subtract(const Duration(hours: 2)),
        reportId: 'post-2',
      ),
      ActivityLogItem(
        id: 'act-3',
        actionType: ActivityActionType.bookmark,
        title: 'Menyimpan ke Bookmark',
        description: 'Menyimpan laporan Jadwal Pemadaman Listrik Gedung FTI',
        timestamp: DateTime.now().subtract(const Duration(hours: 5)),
        reportId: 'post-6',
      ),
      ActivityLogItem(
        id: 'act-4',
        actionType: ActivityActionType.ubahLaporan,
        title: 'Memperbarui Laporan',
        description: 'Menambahkan keterangan detail pada laporan fasilitas parkir',
        timestamp: DateTime.now().subtract(const Duration(days: 1)),
        reportId: 'post-1',
      ),
      ActivityLogItem(
        id: 'act-5',
        actionType: ActivityActionType.upvote,
        title: 'Memberikan Upvote',
        description: 'Upvote pada laporan Pipa Air Toilet Bocor Gedung C',
        timestamp: DateTime.now().subtract(const Duration(days: 2)),
        reportId: 'post-4',
      ),
    ];

    // Inisialisasi otomatis jika ada sesi aktif
    initFromSession();
  }

  static final UserProfileRepository _instance = UserProfileRepository._();
  static UserProfileRepository get instance => _instance;

  late UserProfileModel _profile;
  late List<ActivityLogItem> _activities;
  List<ReportModel> _myReports = [];
  final Map<String, PersonalStatsData> _statsByPeriod = {};
  int _totalReportsCount = 0;
  int _totalUpvotesCount = 0;
  int _reportsThisMonthCount = 0;
  bool _hasLoadedStats = false;
  bool _isLoadingStats = false;
  String? _statsError;

  UserProfileModel get profile => _profile;
  UserProfileModel get currentUser => _profile;
  List<ActivityLogItem> get activities => List.unmodifiable(_activities);
  List<ReportModel> get myReports => List.unmodifiable(_myReports);
  int get totalReportsCount => _totalReportsCount;
  int get totalUpvotesCount => _totalUpvotesCount;
  int get reportsThisMonthCount => _reportsThisMonthCount;
  bool get hasLoadedStats => _hasLoadedStats;
  bool get isLoadingStats => _isLoadingStats;
  String? get statsError => _statsError;

  PersonalStatsData? statsForPeriod(String period) => _statsByPeriod[period];

  /// Mengatur data profil pengguna (misalnya setelah login / register).
  void setProfile(UserProfileModel model) {
    final userChanged = _profile.userId != model.userId;
    _profile = model;
    if (userChanged) {
      _myReports = [];
      _statsByPeriod.clear();
      _totalReportsCount = 0;
      _totalUpvotesCount = 0;
      _reportsThisMonthCount = 0;
      _hasLoadedStats = false;
      _statsError = null;
    }
    if (model.userId.isNotEmpty) {
      fetchMyStats();
    }
    notifyListeners();
  }

  /// Memulihkan profil pengguna dari penyimpanan sesi lokal dan memvalidasi ke backend.
  Future<void> initFromSession() async {
    final savedData = await AuthSessionService.getSavedUser();
    if (savedData != null) {
      _profile = UserProfileModel.fromMap(savedData);
      notifyListeners();
    }
    await fetchProfileFromBackend();
    await fetchMyStats();
  }

  /// Memuat statistik kontribusi pribadi dan daftar laporan terbitan pengguna
  /// langsung dari backend `GET /api/users/me/stats?period=` (FR-17 & FR-B6).
  Future<PersonalStatsData?> fetchMyStats({String period = 'semua'}) async {
    final token = await AuthSessionService.getToken();
    if (token == null || token.isEmpty) return null;

    _isLoadingStats = true;
    _statsError = null;
    notifyListeners();

    try {
      final uri = Uri.parse('${AppConfig.baseUrl}/api/users/me/stats')
          .replace(queryParameters: {'period': period});
      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(AppConfig.requestTimeout);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final data = body['data'];
        if (data is Map<String, dynamic>) {
          final stats = PersonalStatsData.fromMap(data);
          _statsByPeriod[period] = stats;
          _totalReportsCount = stats.allTimeReports;
          _totalUpvotesCount = stats.allTimeUpvotes;
          _reportsThisMonthCount = stats.reportsThisMonth;
          _hasLoadedStats = true;

          final rawReports = data['reports'];
          if (rawReports is List) {
            _myReports = rawReports
                .whereType<Map<String, dynamic>>()
                .map(ReportModel.fromMap)
                .toList();
          }

          _isLoadingStats = false;
          notifyListeners();
          return stats;
        }
      }

      _isLoadingStats = false;
      _statsError = 'Gagal memuat statistik kontribusi.';
      notifyListeners();
      return _statsByPeriod[period];
    } catch (_) {
      _isLoadingStats = false;
      _statsError = 'Tidak dapat terhubung ke server.';
      notifyListeners();
      return _statsByPeriod[period];
    }
  }

  /// Memuat profil pengguna saat ini dari backend /api/auth/me jika ada token aktif.
  Future<void> fetchProfileFromBackend() async {
    try {
      final token = await AuthSessionService.getToken();
      if (token == null || token.isEmpty) return;

      final uri = Uri.parse('${AppConfig.baseUrl}/api/auth/me');
      final response = await http.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(AppConfig.requestTimeout);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final data = body['data'];
        if (data is Map<String, dynamic>) {
          final userJson = data['user'] is Map<String, dynamic>
              ? data['user'] as Map<String, dynamic>
              : data;
          final nextProfile = UserProfileModel.fromMap(userJson);
          final userChanged = _profile.userId != nextProfile.userId;
          _profile = nextProfile;
          if (userChanged) {
            _myReports = [];
            _statsByPeriod.clear();
            _totalReportsCount = 0;
            _totalUpvotesCount = 0;
            _reportsThisMonthCount = 0;
            _hasLoadedStats = false;
            _statsError = null;
          }
          await AuthSessionService.saveSession(
            identifier: _profile.email,
            userData: userJson,
          );
          notifyListeners();
        }
      }
    } catch (_) {
      // Abaikan jika offline / koneksi timeout
    }
  }


  /// Mengubah data profil pengguna (FR-03).
  void updateProfile({
    String? nama,
    String? username,
    String? bio,
    String? fakultas,
    String? jurusan,
    String? fotoProfil,
  }) {
    _profile = _profile.copyWith(
      nama: nama,
      username: username,
      bio: bio,
      fakultas: fakultas,
      jurusan: jurusan,
      fotoProfil: fotoProfil,
    );
    notifyListeners();
  }

  /// Mengaktifkan / mematikan saklar pengingat harian (FR-18 / FR-B7).
  void togglePengingatHarian(bool value) {
    _profile = _profile.copyWith(pengingatAktif: value);
    notifyListeners();
  }

  /// Menambahkan riwayat aktivitas baru (FR-24 & FR-C6).
  void addActivity({
    required ActivityActionType actionType,
    required String title,
    required String description,
    String? reportId,
  }) {
    _activities.insert(
      0,
      ActivityLogItem(
        id: 'act-${DateTime.now().millisecondsSinceEpoch}',
        actionType: actionType,
        title: title,
        description: description,
        timestamp: DateTime.now(),
        reportId: reportId,
      ),
    );
    notifyListeners();
  }

  /// Menghapus seluruh riwayat aktivitas pribadi (FR-C6).
  void clearActivities() {
    _activities.clear();
    notifyListeners();
  }

  /// Menghapus satu item riwayat aktivitas pribadi (FR-C6).
  void removeActivity(String id) {
    _activities.removeWhere((item) => item.id == id);
    notifyListeners();
  }

  /// Mengambil data profil pengguna secara asinkron dari API backend.
  Future<UserProfileModel> fetchProfile() async {
    // Slot untuk memanggil endpoint: GET /api/user/profile
    return _profile;
  }

  /// Sinkronisasi pembaharuan profil ke backend server.
  Future<bool> syncProfile(UserProfileModel updated) async {
    setProfile(updated);
    // Slot untuk memanggil endpoint: PUT /api/user/profile
    return true;
  }
}
