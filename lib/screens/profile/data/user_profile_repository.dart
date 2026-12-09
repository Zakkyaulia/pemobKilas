import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../config/app_config.dart';
import '../../../services/auth_session_service.dart';
import '../../../services/user_api_service.dart';
import '../../home/models/report_model.dart';
import '../../notification/data/notification_repository.dart';
import '../../report/data/draft_repository.dart';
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
    final rawLabels =
        trend['labels'] is List ? trend['labels'] as List : const [];
    final rawValues =
        trend['values'] is List ? trend['values'] as List : const [];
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
      totalUpvotesReceived:
          (map['total_upvotes_received'] as num?)?.toInt() ?? 0,
      kondisiKampusCount: (byCategory['kondisi_kampus'] as num?)?.toInt() ?? 0,
      informasiPentingCount:
          (byCategory['informasi_penting'] as num?)?.toInt() ?? 0,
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
    _profile = _defaultProfile();
    _activities = [];
    initFromSession();
  }

  static UserProfileModel _defaultProfile() => const UserProfileModel(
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

  bool _isLoadingActivities = false;
  String? _activitiesError;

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
  bool get isLoadingActivities => _isLoadingActivities;
  String? get activitiesError => _activitiesError;

  PersonalStatsData? statsForPeriod(String period) => _statsByPeriod[period];

  /// Mengatur data profil pengguna (misalnya setelah login / register).
  void setProfile(UserProfileModel model) {
    final userChanged = _profile.userId != model.userId;
    _profile = model;
    DraftRepository.instance.setCurrentUser(model.userId);
    if (userChanged) {
      _myReports = [];
      _activities = [];
      _statsByPeriod.clear();
      _totalReportsCount = 0;
      _totalUpvotesCount = 0;
      _reportsThisMonthCount = 0;
      _hasLoadedStats = false;
      _statsError = null;
      _activitiesError = null;
    }
    if (model.userId.isNotEmpty) {
      fetchMyStats();
      fetchMyActivities();
      NotificationRepository.instance.fetchNotificationsFromBackend();
    }
    notifyListeners();
  }

  /// Memulihkan profil pengguna dari penyimpanan sesi lokal dan memvalidasi ke backend.
  Future<void> initFromSession() async {
    final savedData = await AuthSessionService.getSavedUser();
    if (savedData != null) {
      _profile = UserProfileModel.fromMap(savedData);
      DraftRepository.instance.setCurrentUser(_profile.userId);
      notifyListeners();
    }
    await fetchProfileFromBackend();
    await Future.wait([
      fetchMyStats(),
      fetchMyActivities(),
    ]);
  }

  /// Memuat riwayat aktivitas pribadi dari backend `GET /api/users/me/activities` (FR-C5).
  Future<void> fetchMyActivities({
    String? type,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final token = await AuthSessionService.getToken();
    if (token == null || token.isEmpty) return;

    _isLoadingActivities = true;
    _activitiesError = null;
    notifyListeners();

    String? formatDate(DateTime? dt) {
      if (dt == null) return null;
      final y = dt.year.toString().padLeft(4, '0');
      final m = dt.month.toString().padLeft(2, '0');
      final d = dt.day.toString().padLeft(2, '0');
      return '$y-$m-$d';
    }

    try {
      final remote = await UserApiService.getMyActivities(
        type: type,
        startDate: formatDate(startDate),
        endDate: formatDate(endDate),
      );
      _activities = remote;
      _isLoadingActivities = false;
      _activitiesError = null;
      notifyListeners();
    } catch (e) {
      _isLoadingActivities = false;
      _activitiesError = e.toString();
      notifyListeners();
    }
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
          DraftRepository.instance.setCurrentUser(_profile.userId);
          if (userChanged) {
            _myReports = [];
            _activities = [];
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

  /// Mengaktifkan / mematikan saklar pengingat harian & menyimpannya ke backend (FR-C1).
  Future<bool> togglePengingatHarian(bool value) async {
    final previous = _profile.pengingatAktif;
    _profile = _profile.copyWith(pengingatAktif: value);
    notifyListeners();

    final ok = await UserApiService.updateDailyReminderPreference(value);
    if (!ok) {
      _profile = _profile.copyWith(pengingatAktif: previous);
      notifyListeners();
      return false;
    }

    await AuthSessionService.saveSession(
      identifier: _profile.email,
      userData: _profile.toJson(),
    );
    return true;
  }

  /// Menambahkan riwayat aktivitas sementara secara lokal agar UI langsung responsif.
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

  /// Menghapus seluruh riwayat aktivitas pribadi di backend & lokal (FR-C5).
  Future<bool> clearActivities() async {
    final backup = List<ActivityLogItem>.from(_activities);
    _activities.clear();
    notifyListeners();

    try {
      await UserApiService.clearMyActivities();
      return true;
    } catch (_) {
      _activities = backup;
      notifyListeners();
      return false;
    }
  }

  /// Menghapus satu item riwayat aktivitas pribadi di backend & lokal (FR-C5).
  Future<bool> removeActivity(String id) async {
    final idx = _activities.indexWhere((item) => item.id == id);
    if (idx == -1) return false;
    final removed = _activities.removeAt(idx);
    notifyListeners();

    if (id.startsWith('act-')) {
      return true;
    }

    try {
      await UserApiService.deleteMyActivity(id);
      return true;
    } catch (_) {
      _activities.insert(idx.clamp(0, _activities.length), removed);
      notifyListeners();
      return false;
    }
  }

  /// Membersihkan seluruh state pengguna saat logout.
  void resetOnLogout() {
    _profile = _defaultProfile();
    _activities = [];
    _myReports = [];
    _statsByPeriod.clear();
    _totalReportsCount = 0;
    _totalUpvotesCount = 0;
    _reportsThisMonthCount = 0;
    _hasLoadedStats = false;
    _statsError = null;
    _activitiesError = null;
    DraftRepository.instance.setCurrentUser('');
    NotificationRepository.instance.reset();
    notifyListeners();
  }

  Future<UserProfileModel> fetchProfile() async => _profile;

  Future<bool> syncProfile(UserProfileModel updated) async {
    setProfile(updated);
    return true;
  }
}
