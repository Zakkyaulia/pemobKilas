import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../config/app_config.dart';
import '../../../services/auth_session_service.dart';
import '../models/notification_model.dart';

/// Singleton repository untuk mengelola state daftar notifikasi in-app KILAS.
///
/// Terhubung penuh dengan REST API backend (`/api/notifications`) tanpa Firebase.
class NotificationRepository extends ChangeNotifier {
  NotificationRepository._({
    this._client,
    Future<String?> Function()? tokenProvider,
  }) : _tokenProvider = tokenProvider ?? AuthSessionService.getToken;

  @visibleForTesting
  factory NotificationRepository.forTesting({
    required http.Client client,
    Future<String?> Function()? tokenProvider,
  }) => NotificationRepository._(
    client: client,
    tokenProvider: tokenProvider ?? () async => 'test-token',
  );

  static final NotificationRepository _instance = NotificationRepository._();
  static NotificationRepository get instance => _instance;

  final http.Client? _client;
  final Future<String?> Function() _tokenProvider;

  List<NotificationItem> _items = [];
  int _unreadCount = 0;
  bool _isLoading = false;
  String? _errorMessage;

  /// Semua item notifikasi (paling baru di atas).
  List<NotificationItem> get items => List.unmodifiable(_items);

  /// Jumlah notifikasi yang belum dibaca (dari server atau hasil sinkron lokal).
  int get unreadCount => _unreadCount;

  /// Apakah ada notifikasi yang belum dibaca.
  bool get hasUnread => _unreadCount > 0;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  void _recalculateUnread() {
    _unreadCount = _items.where((n) => !n.isRead).length;
  }

  Future<Map<String, String>> _authHeaders() async {
    final token = await _tokenProvider();
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Future<http.Response> _get(Uri uri, Map<String, String> headers) {
    final fn = _client?.get ?? http.get;
    return fn(uri, headers: headers).timeout(AppConfig.requestTimeout);
  }

  Future<http.Response> _patch(Uri uri, Map<String, String> headers) {
    final fn = _client?.patch ?? http.patch;
    return fn(uri, headers: headers).timeout(AppConfig.requestTimeout);
  }

  Future<http.Response> _delete(Uri uri, Map<String, String> headers) {
    final fn = _client?.delete ?? http.delete;
    return fn(uri, headers: headers).timeout(AppConfig.requestTimeout);
  }

  /// Mengambil riwayat notifikasi + `unreadCount` dari server backend KILAS (FR-C1).
  Future<bool> fetchNotificationsFromBackend() async {
    final token = await _tokenProvider();
    if (token == null || token.isEmpty) {
      reset();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final uri = Uri.parse('${AppConfig.baseUrl}/api/notifications');
      final headers = await _authHeaders();
      final response = await _get(uri, headers);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final body = jsonDecode(response.body) as Map<String, dynamic>;
        final data = body['data'];

        List<dynamic>? rawList;
        int? serverUnread;

        if (data is Map<String, dynamic>) {
          if (data['items'] is List) {
            rawList = data['items'] as List;
          }
          final rawCount = data['unreadCount'] ?? data['unread_count'];
          if (rawCount is num) {
            serverUnread = rawCount.toInt();
          }
        } else if (data is List) {
          rawList = data;
        }

        if (rawList != null) {
          _items = rawList
              .whereType<Map<String, dynamic>>()
              .map(NotificationItem.fromMap)
              .toList();
          if (serverUnread != null) {
            _unreadCount = serverUnread;
          } else {
            _recalculateUnread();
          }
          _isLoading = false;
          _errorMessage = null;
          notifyListeners();
          return true;
        }
      }

      _isLoading = false;
      _errorMessage = 'Gagal memuat notifikasi dari server.';
      notifyListeners();
      return false;
    } catch (_) {
      _isLoading = false;
      _errorMessage = 'Tidak dapat terhubung ke server.';
      notifyListeners();
      return false;
    }
  }

  /// Menandai satu notifikasi sebagai sudah dibaca.
  Future<void> markAsRead(String id) async {
    final idx = _items.indexWhere((n) => n.id == id);
    if (idx != -1 && !_items[idx].isRead) {
      _items[idx] = _items[idx].copyWith(isRead: true);
      _recalculateUnread();
      notifyListeners();
    }

    try {
      final uri = Uri.parse('${AppConfig.baseUrl}/api/notifications/$id/read');
      final headers = await _authHeaders();
      await _patch(uri, headers);
    } catch (_) {
      // Abaikan jika offline sementara; akan tersinkron pada refresh berikutnya
    }
  }

  /// Menandai SEMUA notifikasi sebagai sudah dibaca.
  Future<void> markAllAsRead() async {
    _items = _items.map((n) => n.copyWith(isRead: true)).toList();
    _unreadCount = 0;
    notifyListeners();

    try {
      final uri = Uri.parse('${AppConfig.baseUrl}/api/notifications/read-all');
      final headers = await _authHeaders();
      await _patch(uri, headers);
    } catch (_) {}
  }

  /// Menghapus satu notifikasi.
  Future<void> remove(String id) async {
    _items.removeWhere((n) => n.id == id);
    _recalculateUnread();
    notifyListeners();

    try {
      final uri = Uri.parse('${AppConfig.baseUrl}/api/notifications/$id');
      final headers = await _authHeaders();
      await _delete(uri, headers);
    } catch (_) {}
  }

  /// Menghapus semua notifikasi.
  Future<void> clearAll() async {
    _items.clear();
    _unreadCount = 0;
    notifyListeners();

    try {
      final uri = Uri.parse('${AppConfig.baseUrl}/api/notifications');
      final headers = await _authHeaders();
      await _delete(uri, headers);
    } catch (_) {}
  }

  /// Menambahkan notifikasi baru di posisi teratas.
  void add(NotificationItem item) {
    _items.insert(0, item);
    _recalculateUnread();
    notifyListeners();
  }

  /// Membersihkan state lokal saat logout.
  void reset() {
    _items = [];
    _unreadCount = 0;
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}
