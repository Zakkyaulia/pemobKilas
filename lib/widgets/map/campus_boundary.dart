import 'package:latlong2/latlong.dart';

/// Batas wilayah pemantauan kampus Universitas Andalas (Limau Manis).
///
/// Poligon ini telah disederhanakan dan dihaluskan secara geometris
/// (Douglas-Peucker simplification + Chaikin curve smoothing + safety buffer)
/// agar membentuk garis batas kawasan kampus yang rapi, mulus, dan toleran
/// terhadap GPS drift di gedung tepi kampus.
/// Ring tertutup implisit (titik terakhir tersambung kembali ke titik pertama).
class CampusBoundary {
  CampusBoundary._();

  static const List<LatLng> unand = [
    LatLng(-0.912901, 100.466341),
    LatLng(-0.913461, 100.466265),
    LatLng(-0.913980, 100.466100),
    LatLng(-0.914458, 100.465845),
    LatLng(-0.914895, 100.465502),
    LatLng(-0.915291, 100.465070),
    LatLng(-0.915685, 100.464743),
    LatLng(-0.916078, 100.464523),
    LatLng(-0.916469, 100.464410),
    LatLng(-0.916859, 100.464402),
    LatLng(-0.917173, 100.464311),
    LatLng(-0.917411, 100.464136),
    LatLng(-0.917574, 100.463877),
    LatLng(-0.917660, 100.463535),
    LatLng(-0.917834, 100.463147),
    LatLng(-0.918096, 100.462714),
    LatLng(-0.918445, 100.462237),
    LatLng(-0.918883, 100.461714),
    LatLng(-0.919250, 100.461328),
    LatLng(-0.919548, 100.461077),
    LatLng(-0.919776, 100.460962),
    LatLng(-0.919934, 100.460983),
    LatLng(-0.920112, 100.460941),
    LatLng(-0.920309, 100.460836),
    LatLng(-0.920526, 100.460667),
    LatLng(-0.920763, 100.460436),
    LatLng(-0.920968, 100.460160),
    LatLng(-0.921143, 100.459841),
    LatLng(-0.921287, 100.459477),
    LatLng(-0.921400, 100.459071),
    LatLng(-0.921552, 100.458691),
    LatLng(-0.921742, 100.458337),
    LatLng(-0.921972, 100.458011),
    LatLng(-0.922241, 100.457711),
    LatLng(-0.922473, 100.457285),
    LatLng(-0.922669, 100.456734),
    LatLng(-0.922828, 100.456056),
    LatLng(-0.922951, 100.455253),
    LatLng(-0.923011, 100.454607),
    LatLng(-0.923008, 100.454118),
    LatLng(-0.922944, 100.453786),
    LatLng(-0.922817, 100.453611),
    LatLng(-0.922571, 100.453488),
    LatLng(-0.922207, 100.453416),
    LatLng(-0.921725, 100.453395),
    LatLng(-0.921124, 100.453426),
    LatLng(-0.920887, 100.453191),
    LatLng(-0.921014, 100.452691),
    LatLng(-0.921505, 100.451926),
    LatLng(-0.922359, 100.450895),
    LatLng(-0.923021, 100.449997),
    LatLng(-0.923490, 100.449233),
    LatLng(-0.923766, 100.448601),
    LatLng(-0.923848, 100.448103),
    LatLng(-0.923782, 100.447754),
    LatLng(-0.923567, 100.447557),
    LatLng(-0.923204, 100.447509),
    LatLng(-0.922692, 100.447612),
    LatLng(-0.922186, 100.447901),
    LatLng(-0.921686, 100.448378),
    LatLng(-0.921191, 100.449042),
    LatLng(-0.920703, 100.449892),
    LatLng(-0.920165, 100.450736),
    LatLng(-0.919579, 100.451574),
    LatLng(-0.918944, 100.452406),
    LatLng(-0.918261, 100.453231),
    LatLng(-0.917320, 100.454049),
    LatLng(-0.916123, 100.454860),
    LatLng(-0.914669, 100.455663),
    LatLng(-0.912958, 100.456460),
    LatLng(-0.911503, 100.457203),
    LatLng(-0.910306, 100.457893),
    LatLng(-0.909366, 100.458529),
    LatLng(-0.908682, 100.459112),
    LatLng(-0.908146, 100.459668),
    LatLng(-0.907757, 100.460198),
    LatLng(-0.907516, 100.460700),
    LatLng(-0.907422, 100.461176),
    LatLng(-0.907527, 100.461603),
    LatLng(-0.907830, 100.461982),
    LatLng(-0.908332, 100.462312),
    LatLng(-0.909032, 100.462593),
    LatLng(-0.909550, 100.462895),
    LatLng(-0.909887, 100.463216),
    LatLng(-0.910040, 100.463556),
    LatLng(-0.910012, 100.463916),
    LatLng(-0.910121, 100.464312),
    LatLng(-0.910369, 100.464742),
    LatLng(-0.910754, 100.465206),
    LatLng(-0.911277, 100.465706),
    LatLng(-0.911809, 100.466061),
    LatLng(-0.912350, 100.466273),
  ];

  /// True jika [point] berada di dalam batas kampus (ray casting even-odd).
  static bool contains(LatLng point) {
    final x = point.longitude, y = point.latitude;
    var inside = false;
    for (var i = 0, j = unand.length - 1; i < unand.length; j = i++) {
      final a = unand[i], b = unand[j];
      if ((a.latitude > y) != (b.latitude > y) &&
          x <
              a.longitude +
                  (y - a.latitude) /
                      (b.latitude - a.latitude) *
                      (b.longitude - a.longitude)) {
        inside = !inside;
      }
    }
    return inside;
  }
}
