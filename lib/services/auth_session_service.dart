import 'dart:convert';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/services.dart' show MissingPluginException;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  static Future<bool> isLoggedIn() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyIsLoggedIn) ?? false;
    } catch (_) {
      return false;
    }
  }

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

    }
  }

  static Future<void> clearSession() async {
    try {
      await _deleteSecureToken();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyIsLoggedIn, false);
      await prefs.remove(_keyUserIdentifier);
      await prefs.remove(_keyAuthToken);
      await prefs.remove(_keyUserData);
    } catch (_) {

    }
  }

  static Future<String?> getSavedIdentifier() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyUserIdentifier);
    } catch (_) {
      return null;
    }
  }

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

  static Future<String> getSavedUserId() async {
    final user = await getSavedUser();
    return (user?['user_id'] ?? user?['userId'] ?? '').toString();
  }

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
      return;
    } catch (_) {
      return;
    }
  }
}
