import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../routes/app_routes.dart';
import '../screens/notification/data/notification_repository.dart';
import '../screens/notification/models/notification_model.dart';
import 'auth_session_service.dart';

/// Handler untuk pesan FCM yang tiba saat aplikasi berada di background
/// atau sudah ditutup.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('Pesan background diterima: ${message.messageId}');
  debugPrint('Data: ${message.data}');
}

/// Layanan notifikasi hybrid: FCM (pada Android) + REST API polling berkala.
///
/// Mengatur izin notifikasi, registrasi perangkat (FID/FCM), penanganan pesan FCM
/// pada foreground/background/terminated, serta sinkronisasi daftar notifikasi
/// dengan backend `/api/notifications`.
class NotificationService with WidgetsBindingObserver {
  NotificationService(this.navigatorKey);

  final GlobalKey<NavigatorState> navigatorKey;

  /// Firebase Installation ID perangkat ini (dipakai untuk uji notifikasi
  /// dari Firebase Console atau registrasi perangkat ke backend).
  final ValueNotifier<String?> installationId = ValueNotifier<String?>(null);

  /// Status izin notifikasi yang diberikan pengguna.
  final ValueNotifier<AuthorizationStatus?> authorizationStatus =
      ValueNotifier<AuthorizationStatus?>(null);

  StreamSubscription<String>? _registrationSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedAppSubscription;
  RemoteMessage? _pendingInitialMessage;

  Timer? _pollingTimer;
  bool _initialized = false;
  bool _hasCompletedInitialSync = false;
  final Set<String> _seenNotificationIds = <String>{};

  static const Duration _pollInterval = Duration(seconds: 30);

  bool get _supportsFcm =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    WidgetsBinding.instance.addObserver(this);

    if (_supportsFcm) {
      await _initFcm();
    }

    _startPolling();
    await refreshNow(showNewBanner: false);
  }

  Future<void> _initFcm() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await _requestPermission(messaging);
      _listenRegistration(messaging);
      try {
        await messaging.register();
      } catch (error) {
        debugPrint('Gagal mendaftarkan perangkat ke FCM: $error');
      }
      _listenMessages();
      await _handleInitialMessage(messaging);
    } catch (error) {
      debugPrint('FCM tidak tersedia pada sesi ini: $error');
    }
  }

  Future<void> _requestPermission(FirebaseMessaging messaging) async {
    try {
      final settings = await messaging.requestPermission();
      authorizationStatus.value = settings.authorizationStatus;
      debugPrint('Status izin: ${settings.authorizationStatus}');
    } catch (error) {
      debugPrint('Gagal meminta izin notifikasi: $error');
    }
  }

  void _listenRegistration(FirebaseMessaging messaging) {
    _registrationSubscription = messaging.onRegistered.listen(
      (String id) {
        installationId.value = id;
        debugPrint('Firebase Installation ID: $id');
        unawaited(_registerDeviceTokenOnBackend(id));
      },
      onError: (Object error) {
        debugPrint('Gagal registrasi ke FCM: $error');
      },
    );
  }

  Future<void> _registerDeviceTokenOnBackend(String fcmToken) async {
    try {
      final jwt = await AuthSessionService.getToken();
      if (jwt == null || jwt.isEmpty || fcmToken.isEmpty) return;

      final uri = Uri.parse('${AppConfig.baseUrl}/api/users/me/devices');
      await http
          .post(
            uri,
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $jwt',
            },
            body: jsonEncode({
              'fcm_token': fcmToken,
              'platform': defaultTargetPlatform == TargetPlatform.iOS
                  ? 'ios'
                  : 'android',
            }),
          )
          .timeout(AppConfig.requestTimeout);
    } catch (_) {
      // Abaikan jika offline; akan tersinkron saat login/sesi berikutnya
    }
  }

  void _listenMessages() {
    _foregroundSubscription = FirebaseMessaging.onMessage.listen((
      RemoteMessage message,
    ) {
      debugPrint('Pesan foreground: ${message.messageId}');
      debugPrint('Data pesan: ${message.data}');
      _recordIncomingNotification(message);
      _showFcmInAppBanner(message);
      unawaited(refreshNow(showNewBanner: false));
    });

    _openedAppSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
      _handleMessageTap,
    );
  }

  Future<void> _handleInitialMessage(FirebaseMessaging messaging) async {
    try {
      final RemoteMessage? initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        if (navigatorKey.currentState == null) {
          _pendingInitialMessage = initialMessage;
        } else {
          _handleMessageTap(initialMessage);
        }
      }
    } catch (error) {
      debugPrint('Gagal membaca initial message: $error');
    }
  }

  /// Menjalankan navigasi tertunda setelah SplashScreen selesai.
  void consumePendingMessage() {
    final pending = _pendingInitialMessage;
    if (pending == null) return;
    _pendingInitialMessage = null;
    _handleMessageTap(pending);
  }

  void _recordIncomingNotification(RemoteMessage message) {
    final title = message.notification?.title;
    final body = message.notification?.body ?? '';
    if (title == null || title.isEmpty) return;

    final typeStr = message.data['type'];
    final reportId = message.data['reportId'] ?? message.data['itemId'];

    NotificationRepository.instance.add(
      NotificationItem(
        id: message.messageId ??
            'fcm-${DateTime.now().millisecondsSinceEpoch}',
        type: typeStr == 'pengingat_harian'
            ? NotifType.pengingat
            : NotifType.upvote,
        title: title,
        body: body.isNotEmpty ? body : 'Ketuk untuk melihat detail laporan.',
        timestamp: DateTime.now(),
        isRead: false,
        reportId: reportId?.toString(),
      ),
    );
  }

  void _showFcmInAppBanner(RemoteMessage message) {
    final overlayContext = navigatorKey.currentState?.overlay?.context;
    if (overlayContext == null) return;

    final title = message.notification?.title ?? 'Notifikasi baru';
    final targetId = message.data['reportId'] ?? message.data['itemId'];

    ScaffoldMessenger.of(overlayContext)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(title),
          duration: const Duration(seconds: 6),
          behavior: SnackBarBehavior.floating,
          action: targetId == null
              ? null
              : SnackBarAction(
                  label: 'Lihat',
                  onPressed: () => _handleMessageTap(message),
                ),
        ),
      );
  }

  void _handleMessageTap(RemoteMessage message) {
    final String? type = message.data['type']?.toString();
    final String? targetId =
        (message.data['reportId'] ?? message.data['itemId'])?.toString();

    const supportedTypes = {'upvote_milestone', 'report_detail', 'detail'};

    if ((supportedTypes.contains(type) || targetId != null) &&
        targetId != null &&
        targetId.isNotEmpty) {
      navigatorKey.currentState?.pushNamed(
        AppRoutes.detail,
        arguments: targetId,
      );
      return;
    }

    debugPrint('Notifikasi tanpa data navigasi: ${message.data}');
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(_pollInterval, (_) {
      refreshNow(showNewBanner: true);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshNow(showNewBanner: true);
    }
  }

  /// Memuat notifikasi terbaru dari REST API bila pengguna sudah login.
  Future<void> refreshNow({bool showNewBanner = false}) async {
    final token = await AuthSessionService.getToken();
    if (token == null || token.isEmpty) {
      _seenNotificationIds.clear();
      _hasCompletedInitialSync = false;
      return;
    }

    final fid = installationId.value;
    if (fid != null && fid.isNotEmpty) {
      unawaited(_registerDeviceTokenOnBackend(fid));
    }

    final repo = NotificationRepository.instance;
    final success = await repo.fetchNotificationsFromBackend();
    if (!success) return;

    final currentIds = repo.items.map((item) => item.id).toSet();
    if (_hasCompletedInitialSync && showNewBanner) {
      final newlyArrivedUnread = repo.items.where(
        (item) => !item.isRead && !_seenNotificationIds.contains(item.id),
      );
      if (newlyArrivedUnread.isNotEmpty) {
        _showRestInAppBanner(newlyArrivedUnread.first);
      }
    }

    _seenNotificationIds
      ..clear()
      ..addAll(currentIds);
    _hasCompletedInitialSync = true;
  }

  void _showRestInAppBanner(NotificationItem item) {
    final overlayContext = navigatorKey.currentState?.overlay?.context;
    if (overlayContext == null) return;

    ScaffoldMessenger.of(overlayContext)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(item.title),
          duration: const Duration(seconds: 5),
          behavior: SnackBarBehavior.floating,
          action: (item.reportId == null || item.reportId!.isEmpty)
              ? null
              : SnackBarAction(
                  label: 'Lihat',
                  onPressed: () {
                    NotificationRepository.instance.markAsRead(item.id);
                    navigatorKey.currentState?.pushNamed(
                      AppRoutes.detail,
                      arguments: item.reportId,
                    );
                  },
                ),
        ),
      );
  }

  Future<void> resetSession() async {
    final fid = installationId.value;
    if (fid != null && fid.isNotEmpty) {
      try {
        final jwt = await AuthSessionService.getToken();
        if (jwt != null && jwt.isNotEmpty) {
          final uri = Uri.parse(
            '${AppConfig.baseUrl}/api/users/me/devices/${Uri.encodeComponent(fid)}',
          );
          await http
              .delete(
                uri,
                headers: {
                  'Accept': 'application/json',
                  'Authorization': 'Bearer $jwt',
                },
              )
              .timeout(AppConfig.requestTimeout);
        }
      } catch (_) {}
    }

    _seenNotificationIds.clear();
    _hasCompletedInitialSync = false;
    NotificationRepository.instance.reset();
  }

  void dispose() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
    _registrationSubscription?.cancel();
    _foregroundSubscription?.cancel();
    _openedAppSubscription?.cancel();
    installationId.dispose();
    authorizationStatus.dispose();
    if (_initialized) {
      WidgetsBinding.instance.removeObserver(this);
      _initialized = false;
    }
  }
}
