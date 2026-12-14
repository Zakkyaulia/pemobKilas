import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/auth_result.dart';

class AuthException implements Exception {
  final String message;
  const AuthException(this.message);

  @override
  String toString() => message;
}

abstract final class AuthApiService {
  static Uri get _loginUrl => Uri.parse('${AppConfig.baseUrl}/api/auth/login');
  static Uri get _registerUrl =>
      Uri.parse('${AppConfig.baseUrl}/api/auth/register');

  static const Map<String, String> _jsonHeaders = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  static AuthResult _handleResponse(http.Response response) {
    final Map<String, dynamic> body;
    try {
      body = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw const AuthException('Respons server tidak valid. Coba lagi.');
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {

      final data = body['data'] as Map<String, dynamic>?;
      if (data == null) {
        throw const AuthException('Respons server tidak lengkap. Coba lagi.');
      }
      return AuthResult.fromJson(data);
    }

    final error = body['error'] as Map<String, dynamic>?;
    final message = error?['message'] as String? ?? _defaultMessage(response.statusCode);

    if (response.statusCode == 422) {
      final details = error?['details'];
      if (details is List && details.isNotEmpty) {
        final firstDetail = details.first;
        if (firstDetail is Map && firstDetail['message'] != null) {
          throw AuthException(firstDetail['message'] as String);
        }
      }
    }

    throw AuthException(message);
  }

  static String _defaultMessage(int statusCode) {
    return switch (statusCode) {
      400 => 'Data yang dikirim tidak valid.',
      401 => 'Email atau password salah.',
      409 => 'Email atau username sudah terdaftar.',
      422 => 'Data yang dikirim tidak sesuai format.',
      500 => 'Terjadi kesalahan pada server. Coba lagi nanti.',
      _ => 'Terjadi kesalahan (kode $statusCode). Coba lagi.',
    };
  }

  static Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await http
          .post(
            _loginUrl,
            headers: _jsonHeaders,
            body: jsonEncode({'email': email, 'password': password}),
          )
          .timeout(
            AppConfig.requestTimeout,
            onTimeout: () => throw const AuthException(
              'Koneksi ke server timeout. Periksa koneksi internet kamu.',
            ),
          );
      return _handleResponse(response);
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(
        'Tidak dapat terhubung ke server. Pastikan kamu terhubung ke jaringan.',
      );
    }
  }

  static Future<AuthResult> register({
    required String nama,
    required String username,
    required String email,
    required String password,
  }) async {
    try {
      final response = await http
          .post(
            _registerUrl,
            headers: _jsonHeaders,
            body: jsonEncode({
              'nama': nama,
              'username': username,
              'email': email,
              'password': password,
            }),
          )
          .timeout(
            AppConfig.requestTimeout,
            onTimeout: () => throw const AuthException(
              'Koneksi ke server timeout. Periksa koneksi internet kamu.',
            ),
          );
      return _handleResponse(response);
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(
        'Tidak dapat terhubung ke server. Pastikan kamu terhubung ke jaringan.',
      );
    }
  }
}
