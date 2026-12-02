import 'package:latlong2/latlong.dart';

/// Titik laporan nyata dari GET /api/reports/map.
class ReportGeoData {
  const ReportGeoData({
    required this.id,
    required this.title,
    required this.category,
    required this.position,
    this.weight = 1.0,
  });

  final String id;
  final String title;
  final String category;
  final LatLng position;
  final double weight;

  factory ReportGeoData.fromMap(Map<String, dynamic> map) {
    final latitude = double.tryParse('${map['latitude']}');
    final longitude = double.tryParse('${map['longitude']}');
    if (latitude == null ||
        longitude == null ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        latitude.abs() > 90 ||
        longitude.abs() > 180) {
      throw const FormatException('Koordinat laporan tidak valid.');
    }
    return ReportGeoData(
      id: map['id'] as String,
      title: map['title'] as String,
      category: map['category'] == 'informasi_penting'
          ? 'Informasi Penting'
          : 'Kondisi Kampus',
      position: LatLng(latitude, longitude),
    );
  }
}
