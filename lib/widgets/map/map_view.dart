import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../screens/home/data/report_repository.dart';
import '../../screens/home/report_detail_screen.dart';
import '../../services/location_service.dart';
import '../../services/report_api_service.dart';
import '../../theme/app_palette.dart';
import '../../theme/home_colors.dart';
import '../../theme/home_text_styles.dart';
import 'campus_boundary.dart';
import 'density_zones.dart';
import 'report_geo_data.dart';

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

class MapView extends StatefulWidget {
  final double topInset;
  final Future<List<ReportGeoData>> Function() loadReports;
  final TileProvider? tileProvider;
  const MapView({
    super.key,
    this.topInset = 0,
    this.loadReports = ReportApiService.getMapReports,
    this.tileProvider,
  });
  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> {
  final MapController _mapController = MapController();
  final _campusBounds = LatLngBounds(
    const LatLng(-0.9350, 100.4400),
    const LatLng(-0.9000, 100.4800),
  );
  late final _cameraConstraint = CameraConstraint.containCenter(
    bounds: _campusBounds,
  );
  List<ReportGeoData> _allReports = [];
  List<ReportGeoData> _reports = [];
  final Set<String> _categories = {'Kondisi Kampus', 'Informasi Penting'};
  DensityZonesOverlay? _densityZones;
  ReportGeoData? _selectedReport;
  List<ReportGeoData> _cluster = [];
  int _clusterIndex = 0;
  int _request = 0;
  int _revision = 0;
  bool _loading = true;
  bool _loaded = false;
  bool _locating = false;
  bool _opening = false;
  String? _error;
  LatLng? _myPosition;

  @override
  void initState() {
    super.initState();
    _densityZones = buildDensityZones(
      const [],
      boundary: CampusBoundary.unand,
    );
    _revision = ReportRepository.instance.contentRevision;
    ReportRepository.instance.addListener(_onReportsChanged);
    _loadReports();
  }

  void _onReportsChanged() {
    final revision = ReportRepository.instance.contentRevision;
    if (_revision == revision) return;
    _revision = revision;
    _loadReports();
  }

  Future<void> _loadReports() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final reports = await widget.loadReports();
      if (!mounted || request != _request) return;
      setState(() {
        _allReports = reports;
        _loaded = true;
        _rebuildVisibleReports();
      });
    } catch (e) {
      if (mounted && request == _request) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  void _rebuildVisibleReports() {
    _reports = _allReports
        .where((r) => _categories.contains(r.category))
        .toList();
    _densityZones = buildDensityZones(_reports, boundary: CampusBoundary.unand);
    _selectedReport = null;
    _cluster = [];
    _clusterIndex = 0;
  }

  void _toggleCategory(String category) {
    if (_categories.length == 1 && _categories.contains(category)) {
      _message('Pilih minimal satu kategori laporan.');
      return;
    }
    setState(() {
      if (!_categories.remove(category)) _categories.add(category);
      _rebuildVisibleReports();
    });
  }

  void _onPinTap(ReportGeoData tapped) {
    final cluster = _findCluster(tapped, _reports)
      ..sort((a, b) => a.id.compareTo(b.id));
    setState(() {
      _cluster = cluster;
      _clusterIndex = cluster.indexWhere((r) => r.id == tapped.id);
      _selectedReport = tapped;
    });
  }

  void _onMapTap(TapPosition _, LatLng point) {
    if (_mapController.camera.zoom < 16.5 && _reports.isNotEmpty) {
      ReportGeoData? nearest;
      var bestDist = double.infinity;
      for (final r in _reports) {
        final d = _distanceDeg(point, r.position);
        if (d < bestDist) {
          bestDist = d;
          nearest = r;
        }
      }
      // Jika pengguna mengetuk area hotspot kuning/merah saat zoom jauh,
      // langsung perbesar ke titik laporan tersebut dan buka pratinjaunya.
      if (nearest != null && bestDist <= 0.0022) {
        _mapController.move(nearest.position, 16.8);
        _onPinTap(nearest);
        return;
      }
    }
    setState(() {
      _selectedReport = null;
      _cluster = [];
    });
  }

  void _moveCluster(int delta) => setState(() {
    _clusterIndex = (_clusterIndex + delta) % _cluster.length;
    _selectedReport = _cluster[_clusterIndex];
  });

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    try {
      final position = await LocationService.instance.lockCurrentPosition();
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      final bounds = LatLngBounds(
        const LatLng(-0.9350, 100.4400),
        const LatLng(-0.9000, 100.4800),
      );
      if (!bounds.contains(point)) {
        _message('Lokasi Anda berada di luar jangkauan peta kampus.');
        return;
      }
      setState(() => _myPosition = point);
      _mapController.move(point, 17);
    } catch (_) {
      _message(
        'Lokasi belum tersedia. Pastikan GPS dan izin lokasi aktif, lalu coba lagi.',
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _openDetail() async {
    final id = _selectedReport?.id;
    if (id == null || _opening) return;
    setState(() => _opening = true);
    try {
      final report = await ReportApiService.getReportById(id);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ReportDetailScreen(report: report)),
      );
      if (mounted) _loadReports();
    } catch (_) {
      _message(
        'Laporan tidak dapat dibuka. Periksa koneksi atau muat ulang peta.',
      );
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  void dispose() {
    ++_request;
    ReportRepository.instance.removeListener(_onReportsChanged);
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: const LatLng(-0.9142, 100.4608),
            initialZoom: 15,
            minZoom: 14,
            maxZoom: 18,
            cameraConstraint: _cameraConstraint,
            onTap: _onMapTap,
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.pemob_kilas',
              tileProvider: widget.tileProvider,
            ),
            PolygonLayer(
              polygons: [
                Polygon(
                  points: CampusBoundary.unand,
                  color: const Color(0xFF10B981).withValues(alpha: 0.22),
                  borderColor: const Color(0xFF059669).withValues(alpha: 0.82),
                  borderStrokeWidth: 2.0,
                ),
              ],
            ),
            _densityZones?.toLayer() ?? const SizedBox.shrink(),
            _MapLayers(
              reports: _reports,
              selectedReportId: _selectedReport?.id,
              onReportTap: _onPinTap,
            ),
            if (_myPosition != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: _myPosition!,
                    width: 32,
                    height: 32,
                    child: const Icon(
                      Icons.my_location,
                      color: HomeColors.primaryContainer,
                      size: 28,
                    ),
                  ),
                ],
              ),
            const Align(
              alignment: Alignment.bottomLeft,
              child: Padding(
                padding: EdgeInsets.all(4),
                child: Text(
                  '© OpenStreetMap contributors',
                  style: TextStyle(fontSize: 10),
                ),
              ),
            ),
          ],
        ),
        Positioned(
          top: widget.topInset + 8,
          left: 12,
          right: 12,
          child: Material(
            color: AppPalette.surface(context),
            borderRadius: BorderRadius.circular(14),
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final category in const [
                        'Kondisi Kampus',
                        'Informasi Penting',
                      ])
                        FilterChip(
                          label: Text(category),
                          selected: _categories.contains(category),
                          onSelected: (_) => _toggleCategory(category),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      _ZoneLegendDot(
                        color: Color(0xFF10B981),
                        borderColor: Color(0xFF059669),
                        label: 'Area Kampus',
                      ),
                      _ZoneLegendDot(
                        color: Color(0xFFFBBF24),
                        borderColor: Color(0xFFD97706),
                        label: 'Ada Laporan',
                      ),
                      _ZoneLegendDot(
                        color: Color(0xFFEF4444),
                        borderColor: Color(0xFFB91C1C),
                        label: 'Padat',
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (_loading) const LinearProgressIndicator(minHeight: 2),
                  if (!_loading && _error == null && _reports.isNotEmpty)
                    const Text(
                      'Perbesar peta untuk mengetuk titik laporan.',
                      style: TextStyle(fontSize: 12),
                    ),
                  if (!_loading && _error == null && _loaded)
                    Text(
                      _reports.isEmpty
                          ? 'Belum ada laporan pada kategori ini.'
                          : '${_reports.length} laporan ditampilkan',
                      style: HomeTextStyles.bodySm.copyWith(
                        color: AppPalette.textSecondary(context),
                      ),
                    ),
                  if (_error != null) ...[
                    Text(
                      _loaded
                          ? 'Pembaruan gagal. Titik terakhir masih ditampilkan.'
                          : 'Laporan peta belum dapat dimuat.',
                      style: HomeTextStyles.bodySm.copyWith(
                        color: AppPalette.textPrimary(context),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _loading ? null : _loadReports,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Coba lagi'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        Positioned(
          right: 12,
          bottom: MediaQuery.of(context).padding.bottom + 88,
          child: Column(
            children: [
              IconButton.filledTonal(
                onPressed: _loading ? null : _loadReports,
                tooltip: 'Muat ulang laporan peta',
                icon: const Icon(Icons.refresh),
              ),
              const SizedBox(height: 8),
              IconButton.filledTonal(
                onPressed: _locating ? null : _locate,
                tooltip: 'Lokasiku',
                icon: _locating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
              ),
            ],
          ),
        ),
        if (_selectedReport != null)
          Positioned(
            left: 12,
            right: 68,
            bottom: MediaQuery.of(context).padding.bottom + 88,
            child: Material(
              color: AppPalette.surface(context),
              elevation: 3,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _selectedReport!.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: HomeTextStyles.labelLg.copyWith(
                              color: AppPalette.textPrimary(context),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tutup pratinjau',
                          onPressed: () =>
                              setState(() => _selectedReport = null),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _selectedReport!.category,
                        style: HomeTextStyles.bodySm,
                      ),
                    ),
                    if (_cluster.length > 1)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            tooltip: 'Laporan sebelumnya',
                            onPressed: () => _moveCluster(-1),
                            icon: const Icon(Icons.chevron_left),
                          ),
                          Flexible(
                            child: Text(
                              '${_clusterIndex + 1} dari ${_cluster.length} laporan',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Laporan berikutnya',
                            onPressed: () => _moveCluster(1),
                            icon: const Icon(Icons.chevron_right),
                          ),
                        ],
                      ),
                    TextButton.icon(
                      onPressed: _opening ? null : _openDetail,
                      icon: const Icon(Icons.open_in_new),
                      label: Text(
                        _opening ? 'Membuka laporan…' : 'Lihat laporan',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MapLayers extends StatelessWidget {
  final List<ReportGeoData> reports;
  final String? selectedReportId;
  final void Function(ReportGeoData) onReportTap;

  const _MapLayers({
    required this.reports,
    required this.selectedReportId,
    required this.onReportTap,
  });

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final currentZoom = camera.zoom;

    // Tampilkan titik pin/lingkaran padat individual HANYA pada zoom >= 16.5
    final bool showPoints = currentZoom >= 16.5;

    return Stack(
      children: [
        // LAYER 2: Titik Individu (Point/Circle)
        if (showPoints)
          MarkerLayer(
            markers: reports.map((report) {
              final isSelected = report.id == selectedReportId;
              return Marker(
                point: report.position,
                // Pin yang terpilih sedikit lebih besar agar ada ruang untuk ring
                width: isSelected ? 28 : 20,
                height: isSelected ? 28 : 20,
                child: GestureDetector(
                  onTap: () => onReportTap(report),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    width: isSelected ? 26 : 16,
                    height: isSelected ? 26 : 16,
                    decoration: BoxDecoration(
                      // Pin terpilih: putih di tengah + ring biru tebal
                      // Pin normal: merah solid
                      color: isSelected
                          ? HomeColors.surfacePure
                          : HomeColors.statusFacility,
                      shape: BoxShape.circle,
                      border: isSelected
                          ? Border.all(color: HomeColors.primary, width: 3)
                          : Border.all(color: Colors.white, width: 2),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: HomeColors.primary.withValues(
                                  alpha: 0.4,
                                ),
                                blurRadius: 8,
                                spreadRadius: 2,
                              ),
                            ]
                          : const [
                              BoxShadow(color: Colors.black26, blurRadius: 4),
                            ],
                    ),
                    // Titik inti di dalam pin yang terpilih
                    child: isSelected
                        ? Center(
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: HomeColors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

class _ZoneLegendDot extends StatelessWidget {
  final Color color;
  final Color borderColor;
  final String label;

  const _ZoneLegendDot({
    required this.color,
    required this.borderColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.75),
            shape: BoxShape.circle,
            border: Border.all(color: borderColor, width: 1.2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: HomeTextStyles.bodySm.copyWith(
            fontSize: 11,
            color: AppPalette.textSecondary(context),
          ),
        ),
      ],
    );
  }
}
