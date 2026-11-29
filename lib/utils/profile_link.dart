/// Format QR profil yang didukung aplikasi. URL selalu diperiksa domainnya.
abstract final class ProfileLink {
  static final _username = RegExp(r'^[a-z0-9_.]{3,30}$');

  static String? normalizeUsername(String raw) {
    final value = raw.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();
    return _username.hasMatch(value) ? value : null;
  }

  static String forUsername(String username) {
    final clean = normalizeUsername(username);
    if (clean == null) {
      throw const FormatException('Username profil tidak valid.');
    }
    return 'https://kilas.app/u/$clean';
  }

  static String? usernameFrom(String raw) {
    final value = raw.trim();
    // Kompatibilitas QR lama berisi username saja.
    final bare = normalizeUsername(value);
    if (bare != null) return bare;
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort ||
        uri.hasQuery ||
        uri.hasFragment) {
      return null;
    }
    if (uri.scheme == 'https' &&
        uri.host == 'kilas.app' &&
        uri.pathSegments.length == 2 &&
        uri.pathSegments.first == 'u') {
      return normalizeUsername(uri.pathSegments[1]);
    }
    if (uri.scheme == 'kilas' &&
        (uri.host == 'u' || uri.host == 'user') &&
        uri.pathSegments.length == 1) {
      return normalizeUsername(uri.pathSegments.single);
    }
    return null;
  }
}
