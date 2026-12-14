import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../config/app_config.dart';
import '../screens/profile/data/campus_users_data.dart';
import '../screens/profile/models/user_profile_model.dart';
import 'auth_session_service.dart';

sealed class UserLookupResult {
  const UserLookupResult();
}

class UserLookupSuccess extends UserLookupResult {
  final CampusUserItem user;
  const UserLookupSuccess(this.user);
}

class UserLookupNotFound extends UserLookupResult {
  final String username;
  const UserLookupNotFound(this.username);
}

class UserLookupNetworkError extends UserLookupResult {
  final String message;
  const UserLookupNetworkError(this.message);
}

class UserLookupError extends UserLookupResult {
  final String message;
  const UserLookupError(this.message);
}

class UserApiException implements Exception {
  const UserApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract final class UserApiService {
  static final http.Client _sharedClient = http.Client();

  static http.Client _resolveClient(http.Client? client) =>
      client ?? _sharedClient;

  static Future<Map<String, dynamic>?> getCurrentUser({
    http.Client? client,
  }) async {
    final token = await AuthSessionService.getToken();
    if (token == null || token.isEmpty) return null;

    final response = await _resolveClient(client).get(
      Uri.parse('${AppConfig.baseUrl}/api/auth/me'),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    ).timeout(AppConfig.requestTimeout);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final data = body['data'];
      if (data is Map<String, dynamic>) {
        return data['user'] is Map<String, dynamic>
            ? data['user'] as Map<String, dynamic>
            : data;
      }
    }
    return null;
  }

  static Future<Map<String, dynamic>> updateProfile({
    String? nama,
    String? username,
    String? bio,
    String? fakultas,
    String? jurusan,
    String? photoPath,
    http.Client? client,
  }) async {
    final token = await AuthSessionService.getToken();
    if (token == null || token.isEmpty) {
      throw const UserApiException('Sesi berakhir, silakan masuk kembali.');
    }

    final request = http.MultipartRequest(
      'PATCH',
      Uri.parse('${AppConfig.baseUrl}/api/users/me'),
    )
      ..headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      })
      ..fields.addAll({
        'nama': ?nama,
        'username': ?username,
        'bio': ?bio,
        'fakultas': ?fakultas,
        'jurusan': ?jurusan,
      });

    try {
      if (photoPath != null) {
        final photo = XFile(photoPath);
        final extension = photo.name.split('.').last.toLowerCase();
        final subtype = switch (extension) {
          'png' => 'png',
          'webp' => 'webp',
          _ => 'jpeg',
        };
        request.files.add(
          http.MultipartFile.fromBytes(
            'foto_profil',
            await photo.readAsBytes(),
            filename: 'avatar.${subtype == 'jpeg' ? 'jpg' : subtype}',
            contentType: MediaType('image', subtype),
          ),
        );
      }

      final response = await _resolveClient(client)
          .send(request)
          .then(http.Response.fromStream)
          .timeout(AppConfig.requestTimeout);

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final data = body['data'];
      if (response.statusCode >= 200 &&
          response.statusCode < 300 &&
          data is Map<String, dynamic>) {
        return data;
      }
      final error = body['error'];
      final message = error is Map ? error['message'] : null;
      throw UserApiException(
        message is String ? message : 'Profil gagal disimpan. Coba lagi.',
      );
    } on UserApiException {
      rethrow;
    } on FormatException {
      throw const UserApiException(
        'Server belum dapat menyimpan profil. Coba lagi nanti.',
      );
    } catch (_) {
      throw const UserApiException(
        'Profil gagal disimpan. Periksa koneksi lalu coba lagi.',
      );
    }
  }

  static Future<List<CampusUserItem>> searchUsers(
    String query, {
    http.Client? client,
  }) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return [];
    try {
      final response = await _resolveClient(client).get(
        Uri.parse('${AppConfig.baseUrl}/api/users/search')
            .replace(queryParameters: {'q': cleanQuery}),
        headers: {'Accept': 'application/json'},
      ).timeout(AppConfig.requestTimeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw const UserApiException(
          'Pencarian belum dapat diproses. Coba lagi sebentar.',
        );
      }
      final data = (jsonDecode(response.body) as Map<String, dynamic>)['data'];
      if (data is! List) {
        throw const UserApiException(
          'Hasil pencarian belum dapat dibaca. Coba lagi.',
        );
      }
      return data
          .map((item) => CampusUserItem.fromJson(item as Map<String, dynamic>))
          .toList();
    } on UserApiException {
      rethrow;
    } catch (_) {
      throw const UserApiException(
        'Tidak dapat mencari pengguna. Periksa koneksi lalu coba lagi.',
      );
    }
  }

  static Future<CampusUserItem> fetchUser(String username) async {
    final result = await getUserByUsername(username);
    return switch (result) {
      UserLookupSuccess(:final user) => user,
      UserLookupNotFound() => throw const UserApiException(
        'Pengguna tidak ditemukan. Akun mungkin sudah berganti username.',
      ),
      UserLookupNetworkError(:final message) => throw UserApiException(message),
      UserLookupError(:final message) => throw UserApiException(message),
    };
  }

  static Future<UserLookupResult> getUserByUsername(
    String username, {
    http.Client? client,
  }) async {
    final cleanUsername = username
        .replaceFirst(RegExp(r'^@'), '')
        .trim()
        .toLowerCase();
    if (cleanUsername.isEmpty) {
      return const UserLookupError('Username tidak valid atau kosong.');
    }

    try {
      final token = await AuthSessionService.getToken();
      final headers = {
        'Accept': 'application/json',
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

      final uri = Uri.parse('${AppConfig.baseUrl}/api/users/$cleanUsername');
      final response = await _resolveClient(client).get(
        uri,
        headers: headers,
      ).timeout(AppConfig.requestTimeout);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final data = body['data'];
        if (data is Map<String, dynamic>) {
          return UserLookupSuccess(CampusUserItem.fromJson(data));
        }
      }

      if (response.statusCode == 404) {
        return UserLookupNotFound(cleanUsername);
      }

      return const UserLookupError(
        'Profil belum dapat dimuat. Coba lagi sebentar.',
      );
    } on SocketException {
      return const UserLookupNetworkError(
        'Tidak dapat memuat profil. Periksa koneksi lalu coba lagi.',
      );
    } on TimeoutException {
      return const UserLookupNetworkError(
        'Waktu tunggu koneksi ke server habis (timeout).',
      );
    } catch (e) {
      return const UserLookupNetworkError(
        'Tidak dapat memuat profil. Periksa koneksi lalu coba lagi.',
      );
    }
  }

  static Future<Map<String, dynamic>> getMyStats(
    String period, {
    http.Client? client,
  }) async {
    final token = await AuthSessionService.getToken();
    final response = await _resolveClient(client).get(
      Uri.parse('${AppConfig.baseUrl}/api/users/me/stats')
          .replace(queryParameters: {'period': period}),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    ).timeout(AppConfig.requestTimeout);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = (jsonDecode(response.body) as Map<String, dynamic>)['data'];
      if (data is Map<String, dynamic>) return data;
    }
    throw const UserApiException('Gagal memuat statistik kontribusi.');
  }

  static Future<bool> updateDailyReminderPreference(
    bool enabled, {
    http.Client? client,
  }) async {
    final token = await AuthSessionService.getToken();
    if (token == null || token.isEmpty) return false;

    final uri = Uri.parse('${AppConfig.baseUrl}/api/users/me/preferences');
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
    final body = jsonEncode({
      'pengingat_aktif': enabled,
      'dailyReminderEnabled': enabled,
    });

    try {
      final response = await _resolveClient(client).patch(
        uri,
        headers: headers,
        body: body,
      ).timeout(AppConfig.requestTimeout);

      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  static Future<List<ActivityLogItem>> getMyActivities({
    String? type,
    String? startDate,
    String? endDate,
    http.Client? client,
  }) async {
    final token = await AuthSessionService.getToken();
    if (token == null || token.isEmpty) return [];

    final queryParams = <String, String>{};
    if (type != null && type.isNotEmpty) queryParams['type'] = type;
    if (startDate != null && startDate.isNotEmpty) {
      queryParams['startDate'] = startDate;
    }
    if (endDate != null && endDate.isNotEmpty) {
      queryParams['endDate'] = endDate;
    }

    final uri = Uri.parse('${AppConfig.baseUrl}/api/users/me/activities').replace(
      queryParameters: queryParams.isEmpty ? null : queryParams,
    );

    try {
      final response = await _resolveClient(client).get(
        uri,
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(AppConfig.requestTimeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw const UserApiException('Gagal memuat riwayat aktivitas.');
      }

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final data = body['data'];
      if (data is! List) return [];
      return data
          .whereType<Map<String, dynamic>>()
          .map(ActivityLogItem.fromMap)
          .toList();
    } on UserApiException {
      rethrow;
    } catch (_) {
      throw const UserApiException(
        'Tidak dapat memuat riwayat aktivitas. Periksa koneksi Anda.',
      );
    }
  }

  static Future<void> deleteMyActivity(
    String id, {
    http.Client? client,
  }) async {
    final token = await AuthSessionService.getToken();
    if (token == null || token.isEmpty) return;

    final uri = Uri.parse('${AppConfig.baseUrl}/api/users/me/activities/$id');
    final response = await _resolveClient(client).delete(
      uri,
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    ).timeout(AppConfig.requestTimeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const UserApiException('Gagal menghapus riwayat aktivitas.');
    }
  }

  static Future<void> clearMyActivities({http.Client? client}) async {
    final token = await AuthSessionService.getToken();
    if (token == null || token.isEmpty) return;

    final uri = Uri.parse('${AppConfig.baseUrl}/api/users/me/activities');
    final response = await _resolveClient(client).delete(
      uri,
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    ).timeout(AppConfig.requestTimeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw const UserApiException('Gagal mengosongkan riwayat aktivitas.');
    }
  }
}
