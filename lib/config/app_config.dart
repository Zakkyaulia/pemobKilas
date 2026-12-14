import 'package:flutter/foundation.dart';

abstract final class AppConfig {

  static String get baseUrl {

    const customUrl = String.fromEnvironment('API_URL');
    if (customUrl.isNotEmpty) {
      return customUrl;
    }

    if (kIsWeb) {
      return 'http://localhost:3000';
    }

    return 'http://localhost:3000';
  }

  static const String shareBaseUrl = 'https://kilas-api.onrender.com';

  static const Duration requestTimeout = Duration(seconds: 60);
}
