import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../screens/profile/data/campus_users_data.dart';
import 'auth_session_service.dart';

/// Hasil pencarian detail user via [UserApiService.getUserByUsername].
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

/// Service HTTP client untuk pemanggilan API endpoint `/api/users`.
class UserApiException implements Exception {
  const UserApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

abstract final class UserApiService {
  /// Mencari pengguna berdasarkan username, nama, atau jurusan melalui backend Express.
  ///
  /// Mengembalikan list [CampusUserItem] dari database MySQL.
  /// Jika [query] kosong, mengembalikan list kosong (awal pencarian kosong).
  static Future<List<CampusUserItem>> searchUsers(
    String query, {
    http.Client? client,
  }) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return [];
    try {
      final response = await (client?.get ?? http.get)(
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

  /// Mengambil data profil publik pengguna berdasarkan username dari backend.
  ///
  /// Mengembalikan [UserLookupResult] dengan rincian sukses, tidak ditemukan, atau error jaringan.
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
      final response = await (client?.get ?? http.get)(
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
}
