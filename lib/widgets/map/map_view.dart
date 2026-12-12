import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../screens/home/report_detail_screen.dart';
import '../../screens/map/view_models/map_view_model.dart';
import '../../theme/app_palette.dart';
import '../../theme/home_colors.dart';
import '../../theme/home_text_styles.dart';
import 'campus_boundary.dart';
import 'density_zones.dart';
import 'report_geo_data.dart';

class MapView extends StatefulWidget {
  final double topInset;

  /// Pengganti sumber titik laporan untuk pengujian.
  final Future<List<ReportGeoData>> Function()? loadReports;
  final TileProvider? tileProvider;
  const MapView({
    super.key,
    this.topInset = 0,
    this.loadReports,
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
  late final MapViewModel _viewModel;

  List<ReportGeoData>? _zoneReports;
  DensityZonesOverlay? _densityZones;
  int _zoneGeneration = 0;

  @override
  void initState() {
    super.initState();
    _viewModel = MapViewModel(loadReports: widget.loadReports);
  }

  @override
  void dispose() {
    _zoneGeneration++;
    _viewModel.dispose();
    _mapController.dispose();
    super.dispose();
  }

  /// Zona kepadatan; hanya dihitung ulang di background isolate saat titik berubah.
  Widget _buildDensityLayer() {
    final reports = _viewModel.visibleReports;
    if (!identical(reports, _zoneReports)) {
      _zoneReports = reports;
      if (reports.isEmpty) {
        _zoneGeneration++;
        _densityZones = null;
      } else {
        _scheduleDensityUpdate(reports);
      }
    }
    return _densityZones?.toLayer() ?? const SizedBox.shrink();
  }

  void _scheduleDensityUpdate(List<ReportGeoData> reports) {
    final gen = ++_zoneGeneration;
    buildDensityZonesAsync(reports, boundary: CampusBoundary.unand).then((
      overlay,
    ) {
      if (!mounted || gen != _zoneGeneration) return;
      setState(() => _densityZones = overlay);
    });
  }

  void _toggleCategory(String category) {
    if (!_viewModel.toggleCategory(category)) {
      _message('Pilih minimal satu kategori laporan.');
    }
  }

  void _onMapTap(TapPosition _, LatLng point) {
    // Ketukan pada area hotspot saat zoom jauh: perbesar ke titik laporan
    // terdekat dan buka pratinjaunya.
    if (_mapController.camera.zoom < 16.5) {
      final nearest = _viewModel.nearestTo(point);
      if (nearest != null) {
        _mapController.move(nearest.position, 16.8);
        _viewModel.select(nearest);
        return;
      }
    }
    _viewModel.clearSelection();
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _locate() async {
    try {
      final point = await _viewModel.locate(isAllowed: _campusBounds.contains);
      if (!mounted) return;
      if (point == null) {
        _message('Lokasi Anda berada di luar jangkauan peta kampus.');
        return;
      }
      _mapController.move(point, 17);
    } catch (_) {
      _message(
        'Lokasi belum tersedia. Pastikan GPS dan izin lokasi aktif, lalu coba lagi.',
      );
    }
  }

  Future<void> _openDetail() async {
    try {
      final report = await _viewModel.loadSelectedReport();
      if (report == null || !mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ReportDetailScreen(report: report)),
      );
      if (mounted) _viewModel.refresh();
    } catch (_) {
      _message(
        'Laporan tidak dapat dibuka. Periksa koneksi atau muat ulang peta.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    final selected = _viewModel.selected;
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
            _buildDensityLayer(),
            _MapLayers(
              reports: _viewModel.visibleReports,
              selectedReportId: selected?.id,
              onReportTap: _viewModel.select,
            ),
            if (_viewModel.myPosition != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: _viewModel.myPosition!,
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
                      for (final category in MapViewModel.categories)
                        FilterChip(
                          label: Text(category),
                          selected: _viewModel.isCategorySelected(category),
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
                  if (_viewModel.isLoading) const LinearProgressIndicator(minHeight: 2),
                  if (!_viewModel.isLoading && !_viewModel.hasError && _viewModel.visibleReports.isNotEmpty)
                    const Text(
                      'Perbesar peta untuk mengetuk titik laporan.',
                      style: TextStyle(fontSize: 12),
                    ),
                  if (!_viewModel.isLoading && !_viewModel.hasError && _viewModel.hasLoaded)
                    Text(
                      _viewModel.visibleReports.isEmpty
                          ? 'Belum ada laporan pada kategori ini.'
                          : '${_viewModel.visibleReports.length} laporan ditampilkan',
                      style: HomeTextStyles.bodySm.copyWith(
                        color: AppPalette.textSecondary(context),
                      ),
                    ),
                  if (_viewModel.hasError) ...[
                    Text(
                      _viewModel.hasLoaded
                          ? 'Pembaruan gagal. Titik terakhir masih ditampilkan.'
                          : 'Laporan peta belum dapat dimuat.',
                      style: HomeTextStyles.bodySm.copyWith(
                        color: AppPalette.textPrimary(context),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _viewModel.isLoading ? null : _viewModel.refresh,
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
                onPressed: _viewModel.isLoading ? null : _viewModel.refresh,
                tooltip: 'Muat ulang laporan peta',
                icon: const Icon(Icons.refresh),
              ),
              const SizedBox(height: 8),
              IconButton.filledTonal(
                onPressed: _viewModel.isLocating ? null : _locate,
                tooltip: 'Lokasiku',
                icon: _viewModel.isLocating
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
        if (selected != null)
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
                            selected.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: HomeTextStyles.labelLg.copyWith(
                              color: AppPalette.textPrimary(context),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tutup pratinjau',
                          onPressed: _viewModel.clearSelection,
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        selected.category,
                        style: HomeTextStyles.bodySm,
                      ),
                    ),
                    if (_viewModel.clusterSize > 1)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            tooltip: 'Laporan sebelumnya',
                            onPressed: () => _viewModel.moveInCluster(-1),
                            icon: const Icon(Icons.chevron_left),
                          ),
                          Flexible(
                            child: Text(
                              '${_viewModel.clusterIndex + 1} dari ${_viewModel.clusterSize} laporan',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Laporan berikutnya',
                            onPressed: () => _viewModel.moveInCluster(1),
                            icon: const Icon(Icons.chevron_right),
                          ),
                        ],
                      ),
                    TextButton.icon(
                      onPressed: _viewModel.isOpening ? null : _openDetail,
                      icon: const Icon(Icons.open_in_new),
                      label: Text(
                        _viewModel.isOpening ? 'Membuka laporan…' : 'Lihat laporan',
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
