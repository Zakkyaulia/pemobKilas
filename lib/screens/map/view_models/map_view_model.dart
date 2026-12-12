import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../services/location_service.dart';
import '../../../widgets/map/report_geo_data.dart';
import '../../home/data/report_repository.dart';
import '../../home/models/report_model.dart';

const double _kClusterThresholdDeg = 0.0005;
double _distanceDeg(LatLng a, LatLng b) =>
    sqrt(pow(a.latitude - b.latitude, 2) + pow(a.longitude - b.longitude, 2));
List<ReportGeoData> _findCluster(
  ReportGeoData center,
  List<ReportGeoData> all,
) => all
    .where(
      (r) => _distanceDeg(r.position, center.position) <= _kClusterThresholdDeg,
    )
    .toList();

/// State Peta Hotspot (FR-B2): titik laporan, filter kategori, dan pratinjau.
/// Kamera peta tetap dipegang tampilannya.
class MapViewModel extends ChangeNotifier {
  MapViewModel({
    Future<List<ReportGeoData>> Function()? loadReports,
    ReportRepository? reports,
  }) : _repo = reports ?? ReportRepository.instance {
    _loadReports = loadReports ?? _repo.fetchMapReports;
    _revision = _repo.contentRevision;
    _repo.addListener(_onReportsChanged);
    refresh();
  }

  static const List<String> categories = [
    'Kondisi Kampus',
    'Informasi Penting',
  ];

  /// Jarak ketukan terjauh (derajat) yang masih dianggap mengenai hotspot.
  static const double _tapReachDeg = 0.0022;

  final ReportRepository _repo;
  late final Future<List<ReportGeoData>> Function() _loadReports;
  late int _revision;
  int _request = 0;
  bool _disposed = false;

  final Set<String> _selectedCategories = {...categories};
  List<ReportGeoData> _allReports = const [];
  List<ReportGeoData> _visibleReports = const [];
  List<ReportGeoData> _cluster = const [];
  int _clusterIndex = 0;
  ReportGeoData? _selected;
  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _hasError = false;
  bool _isLocating = false;
  bool _isOpening = false;
  LatLng? _myPosition;

  /// Titik yang lolos filter kategori. Objek daftarnya hanya berganti saat
  /// isinya berubah, sehingga aman dipakai sebagai penanda hitung ulang zona.
  List<ReportGeoData> get visibleReports => _visibleReports;

  /// Laporan yang pratinjaunya sedang dibuka.
  ReportGeoData? get selected => _selected;

  /// Laporan di sekitar [selected], termasuk dirinya sendiri.
  int get clusterSize => _cluster.length;
  int get clusterIndex => _clusterIndex;

  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  bool get hasError => _hasError;
  bool get isLocating => _isLocating;
  bool get isOpening => _isOpening;
  LatLng? get myPosition => _myPosition;

  bool isCategorySelected(String category) =>
      _selectedCategories.contains(category);

  /// Memuat ulang seluruh titik. Titik lama dipertahankan jika gagal.
  Future<void> refresh() async {
    final request = ++_request;
    _isLoading = true;
    _hasError = false;
    notifyListeners();
    try {
      final reports = await _loadReports();
      if (request != _request) return;
      _allReports = reports;
      _hasLoaded = true;
      _applyCategories();
    } catch (_) {
      if (request == _request) _hasError = true;
    } finally {
      if (request == _request) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  /// Menyalakan atau mematikan [category]. Mengembalikan false jika ditolak
  /// karena minimal satu kategori harus tetap aktif.
  bool toggleCategory(String category) {
    if (_selectedCategories.length == 1 && isCategorySelected(category)) {
      return false;
    }
    if (!_selectedCategories.remove(category)) {
      _selectedCategories.add(category);
    }
    _applyCategories();
    notifyListeners();
    return true;
  }

  // ── Pratinjau ───────────────────────────────────────────────────────────

  void select(ReportGeoData report) {
    _cluster = _findCluster(report, _visibleReports)
      ..sort((a, b) => a.id.compareTo(b.id));
    _clusterIndex = _cluster.indexWhere((r) => r.id == report.id);
    _selected = report;
    notifyListeners();
  }

  /// Berpindah ke laporan sebelum (-1) atau sesudah (1) dalam satu kumpulan.
  void moveInCluster(int delta) {
    _clusterIndex = (_clusterIndex + delta) % _cluster.length;
    _selected = _cluster[_clusterIndex];
    notifyListeners();
  }

  void clearSelection() {
    _selected = null;
    _cluster = const [];
    notifyListeners();
  }

  /// Laporan terdekat dari [point] yang masih dalam jangkauan ketukan.
  ReportGeoData? nearestTo(LatLng point) {
    ReportGeoData? nearest;
    var shortest = double.infinity;
    for (final report in _visibleReports) {
      final distance = _distanceDeg(point, report.position);
      if (distance < shortest) {
        shortest = distance;
        nearest = report;
      }
    }
    return shortest <= _tapReachDeg ? nearest : null;
  }

  /// Mengambil laporan lengkap dari [selected]. Melempar jika gagal; null jika
  /// tidak ada yang dipilih atau masih ada yang sedang dibuka.
  Future<ReportModel?> loadSelectedReport() async {
    final id = _selected?.id;
    if (id == null || _isOpening) return null;
    _isOpening = true;
    notifyListeners();
    try {
      return await _repo.fetchById(id);
    } finally {
      _isOpening = false;
      if (!_disposed) notifyListeners();
    }
  }

  // ── Lokasiku ────────────────────────────────────────────────────────────

  /// Mengunci GPS lalu menandai posisi pengguna. Mengembalikan null jika posisi
  /// ditolak [isAllowed] (di luar peta kampus). Melempar jika GPS gagal.
  Future<LatLng?> locate({required bool Function(LatLng) isAllowed}) async {
    _isLocating = true;
    notifyListeners();
    try {
      final position = await LocationService.instance.lockCurrentPosition();
      final point = LatLng(position.latitude, position.longitude);
      if (!isAllowed(point)) return null;
      _myPosition = point;
      return point;
    } finally {
      _isLocating = false;
      if (!_disposed) notifyListeners();
    }
  }

  void _onReportsChanged() {
    if (_revision == _repo.contentRevision) return;
    _revision = _repo.contentRevision;
    refresh();
  }

  void _applyCategories() {
    _visibleReports = _allReports
        .where((r) => isCategorySelected(r.category))
        .toList();
    _selected = null;
    _cluster = const [];
    _clusterIndex = 0;
  }

  @override
  void dispose() {
    _disposed = true;
    ++_request;
    _repo.removeListener(_onReportsChanged);
    super.dispose();
  }
}
