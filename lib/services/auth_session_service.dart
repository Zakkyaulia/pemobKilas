import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Abstraksi penyimpanan aman untuk token JWT agar dapat diganti pada unit test.
abstract class SecureTokenStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class _FlutterSecureTokenStore implements SecureTokenStore {
  const _FlutterSecureTokenStore();

  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Service untuk mengelola status sesi login pengguna.
///
/// - Data non-sensitif (flag login, identifier, profil dasar) disimpan di
///   [SharedPreferences] untuk "Keep Me Logged In".
/// - Token JWT disimpan terenkripsi di [FlutterSecureStorage] (Android Keystore
///   / iOS Keychain) sesuai prinsip keamanan penyimpanan lokal.
abstract final class AuthSessionService {
  static const String _keyIsLoggedIn = 'kilas_is_logged_in';
  static const String _keyUserIdentifier = 'kilas_user_identifier';
  static const String _keyAuthToken = 'kilas_auth_token';
  static const String _keyUserData = 'kilas_user_data';

  static SecureTokenStore _tokenStore = const _FlutterSecureTokenStore();

  @visibleForTesting
  static void setTokenStoreForTesting(SecureTokenStore? store) {
    _tokenStore = store ?? const _FlutterSecureTokenStore();
  }

  /// Memeriksa apakah saat ini ada sesi pengguna aktif.
  static Future<bool> isLoggedIn() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyIsLoggedIn) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Menyimpan sesi login ke penyimpanan lokal perangkat.
  ///
  /// Token JWT ditulis ke penyimpanan terenkripsi ([FlutterSecureStorage]) dan
  /// dibersihkan dari [SharedPreferences] agar tidak tersimpan sebagai plain text.
  static Future<void> saveSession({
    required String identifier,
    String? token,
    Map<String, dynamic>? userData,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyIsLoggedIn, true);
      await prefs.setString(_keyUserIdentifier, identifier);
      if (token != null) {
        final storedSecurely = await _writeSecureToken(token);
        if (storedSecurely) {
          await prefs.remove(_keyAuthToken);
        } else {
          await prefs.setString(_keyAuthToken, token);
        }
      }
      if (userData != null) {
        await prefs.setString(_keyUserData, jsonEncode(userData));
      }
    } catch (_) {
      // Abaikan jika storage gagal
    }
  }

  /// Menghapus sesi login saat pengguna logout.
  static Future<void> clearSession() async {
    try {
      await _deleteSecureToken();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyIsLoggedIn, false);
      await prefs.remove(_keyUserIdentifier);
      await prefs.remove(_keyAuthToken);
      await prefs.remove(_keyUserData);
    } catch (_) {
      // Abaikan jika storage gagal
    }
  }

  /// Mengambil data identitas pengguna yang tersimpan di sesi.
  static Future<String?> getSavedIdentifier() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyUserIdentifier);
    } catch (_) {
      return null;
    }
  }

  /// Mengambil data user lengkap yang tersimpan di sesi lokal.
  static Future<Map<String, dynamic>?> getSavedUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString(_keyUserData);
      if (str != null && str.isNotEmpty) {
        return jsonDecode(str) as Map<String, dynamic>;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// ID akun yang sedang login, atau string kosong jika tidak ada sesi.
  /// Dipakai untuk memisahkan data SQLite lokal per akun.
  static Future<String> getSavedUserId() async {
    final user = await getSavedUser();
    return (user?['user_id'] ?? user?['userId'] ?? '').toString();
  }

  /// Mengambil JWT yang tersimpan untuk dikirim sebagai header Authorization.
  ///
  /// Membaca dari [FlutterSecureStorage] terlebih dahulu; jika masih ada token
  /// lama di [SharedPreferences], otomatis dimigrasikan ke penyimpanan aman.
  static Future<String?> getToken() async {
    try {
      final secureToken = await _readSecureToken();
      if (secureToken != null && secureToken.isNotEmpty) {
        return secureToken;
      }

      final prefs = await SharedPreferences.getInstance();
      final legacyToken = prefs.getString(_keyAuthToken);
      if (legacyToken != null && legacyToken.isNotEmpty) {
        final migrated = await _writeSecureToken(legacyToken);
        if (migrated) {
          await prefs.remove(_keyAuthToken);
        }
        return legacyToken;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _readSecureToken() async {
    try {
      return await _tokenStore.read(_keyAuthToken);
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> _writeSecureToken(String token) async {
    try {
      await _tokenStore.write(_keyAuthToken, token);
      return true;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _deleteSecureToken() async {
    try {
      await _tokenStore.delete(_keyAuthToken);
    } on MissingPluginException {
      // Abaikan pada environment unit test tanpa plugin native.
    } catch (_) {
      // Abaikan jika keystore tidak tersedia.
    }
  }
}
