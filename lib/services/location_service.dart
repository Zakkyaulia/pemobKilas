import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:geolocator/geolocator.dart';

enum GpsLockStatus {
  initial,
  locating,
  locked,
  fakeGpsDetected,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  error,
}

class GpsLocationData {
  final double latitude;
  final double longitude;
  final double? accuracy;
  final String locationName;
  final String formattedCoordinates;
  final DateTime lockedAt;

  const GpsLocationData({
    required this.latitude,
    required this.longitude,
    this.accuracy,
    required this.locationName,
    required this.formattedCoordinates,
    required this.lockedAt,
  });
}

class LocationService {
  LocationService._();
  static final LocationService instance = LocationService._();

  Future<bool> isGpsEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  Future<LocationPermission> checkPermission() async {
    return await Geolocator.checkPermission();
  }

  Future<LocationPermission> requestPermission() async {
    return await Geolocator.requestPermission();
  }

  Future<bool> openLocationSettings() async {
    return await Geolocator.openLocationSettings();
  }

  Future<bool> openAppSettings() async {
    return await Geolocator.openAppSettings();
  }

  Future<Position> lockCurrentPosition() async {

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const GpsServiceDisabledException(
        'Layanan lokasi (GPS) perangkat belum aktif. Silakan aktifkan GPS perangkat Anda terlebih dahulu.',
      );
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw const GpsPermissionDeniedException(
          'Izin akses lokasi ditolak. Aplikasi membutuhkan izin GPS untuk mencatat koordinat asli laporan.',
        );
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw const GpsPermissionPermanentlyDeniedException(
        'Izin akses lokasi ditolak permanen. Silakan buka Pengaturan Aplikasi untuk mengizinkan akses lokasi.',
      );
    }

    Position position;
    try {
      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (_) {

      final lastKnown = await Geolocator.getLastKnownPosition();
      if (lastKnown != null) {
        position = lastKnown;
      } else {
        rethrow;
      }
    }

    if (!kIsWeb && position.isMocked) {
      throw const FakeGpsDetectedException(
        'Lokasi palsu (Fake GPS / Mock Location) terdeteksi. '
        'Matikan aplikasi Fake GPS lalu tekan Refresh untuk mengambil koordinat asli.',
      );
    }

    return position;
  }

  Future<String?> reverseGeocode(double lat, double lng) async {
    if (kIsWeb) {
      return null;
    }
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 4);
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=$lat&lon=$lng&zoom=18&addressdetails=1',
      );
      final request = await client.getUrl(uri);
      request.headers.set(
        'User-Agent',
        'pemob_kilas/1.0 (contact: zakky@unand.ac.id)',
      );
      final response = await request.close().timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final body = await response.transform(utf8.decoder).join();
        final data = jsonDecode(body) as Map<String, dynamic>;
        final address = data['address'] as Map<String, dynamic>?;

        if (address != null) {
          final place = address['amenity'] ??
              address['building'] ??
              address['university'] ??
              address['office'] ??
              address['shop'];
          final road =
              address['road'] ?? address['pedestrian'] ?? address['path'];
          final area = address['suburb'] ??
              address['neighbourhood'] ??
              address['village'] ??
              address['city_district'];

          if (place != null && road != null) {
            return '$place, $road';
          } else if (place != null && area != null) {
            return '$place, $area';
          } else if (road != null && area != null) {
            return '$road, $area';
          } else if (place != null) {
            return '$place';
          } else if (road != null) {
            return '$road';
          }
        }

        final displayName = data['display_name'] as String?;
        if (displayName != null && displayName.isNotEmpty) {
          final parts = displayName.split(',');
          if (parts.length >= 2) {
            return '${parts[0].trim()}, ${parts[1].trim()}';
          }
          return parts[0].trim();
        }
      }
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Reverse geocoding tidak dapat diakses (offline/timeout)',
          name: 'kilas.location',
          error: e,
        );
      }
    }
    return null;
  }
}

class GpsServiceDisabledException implements Exception {
  final String message;
  const GpsServiceDisabledException(this.message);
  @override
  String toString() => message;
}

class GpsPermissionDeniedException implements Exception {
  final String message;
  const GpsPermissionDeniedException(this.message);
  @override
  String toString() => message;
}

class GpsPermissionPermanentlyDeniedException implements Exception {
  final String message;
  const GpsPermissionPermanentlyDeniedException(this.message);
  @override
  String toString() => message;
}

class FakeGpsDetectedException implements Exception {
  final String message;
  const FakeGpsDetectedException(this.message);
  @override
  String toString() => message;
}
