import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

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

  /// Data notifikasi yang membuka aplikasi dari keadaan tertutup; diproses
  /// setelah SplashScreen selesai (lihat [consumePendingMessage]).
  Map<String, dynamic>? _pendingTapData;

  /// Notifikasi sistem lokal, dipakai untuk menampilkan pesan FCM sebagai
  /// pop-up (heads-up) saat aplikasi sedang terbuka.
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  bool _localNotificationsReady = false;

  /// Channel berprioritas tinggi agar notifikasi tampil sebagai pop-up.
  /// ID ini sama dengan `default_notification_channel_id` di AndroidManifest
  /// dan `channelId` yang dikirim backend.
  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'kilas_notifikasi',
    'Notifikasi KILAS',
    description: 'Pengingat harian dan pemberitahuan laporan KILAS.',
    importance: Importance.high,
  );

  /// Channel khusus notifikasi lokal terjadwal untuk draft yang belum terunggah (FR-C6).
  static const AndroidNotificationChannel _draftChannel =
      AndroidNotificationChannel(
        'kilas_draft_reminder',
        'Pengingat Draft Laporan',
        description:
            'Pengingat lokal terjadwal untuk draft laporan yang belum terunggah.',
        importance: Importance.high,
      );

  bool _timezoneReady = false;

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
      await _initLocalNotifications();
      await _initFcm();
    }

    _startPolling();
    await refreshNow(showNewBanner: false);
  }

  void _ensureTimezoneInitialized() {
    if (_timezoneReady) return;
    try {
      tz.initializeTimeZones();
      try {
        tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
      } catch (_) {
        tz.setLocalLocation(tz.UTC);
      }
      _timezoneReady = true;
    } catch (error) {
      debugPrint('Gagal menyiapkan timezone lokal: $error');
    }
  }

  /// Menyiapkan notifikasi lokal dan channel berprioritas tinggi.
  Future<void> _initLocalNotifications() async {
    try {
      _ensureTimezoneInitialized();
      await _localNotifications.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@drawable/ic_stat_kilas'),
        ),
        onDidReceiveNotificationResponse: (response) =>
            _handleTapData(_decodePayload(response.payload)),
      );

      final androidPlugin = _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidPlugin?.createNotificationChannel(_channel);
      await androidPlugin?.createNotificationChannel(_draftChannel);

      // Aplikasi dibuka dari notifikasi lokal saat aplikasi sudah tertutup.
      final launchDetails = await _localNotifications
          .getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp ?? false) {
        final data = _decodePayload(
          launchDetails?.notificationResponse?.payload,
        );
        if (data.isNotEmpty) _pendingTapData = data;
      }

      _localNotificationsReady = true;
    } catch (error) {
      debugPrint('Notifikasi lokal tidak tersedia: $error');
    }
  }

  Map<String, dynamic> _decodePayload(String? payload) {
    if (payload == null || payload.isEmpty) return const {};
    try {
      final decoded = jsonDecode(payload);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      return const {};
    }
  }

  /// Menampilkan pesan FCM sebagai notifikasi sistem (pop-up di atas layar).
  /// Mengembalikan false jika notifikasi lokal tidak tersedia.
  Future<bool> _showSystemNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (!_localNotificationsReady || notification == null) return false;

    try {
      await _localNotifications.show(
        id: (message.messageId ?? DateTime.now().toIso8601String()).hashCode &
            0x7fffffff,
        title: notification.title,
        body: notification.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.high,
            priority: Priority.high,
            icon: '@drawable/ic_stat_kilas',
            color: const Color(0xFF0048D4),
            styleInformation: BigTextStyleInformation(notification.body ?? ''),
          ),
        ),
        payload: jsonEncode(message.data),
      );
      return true;
    } catch (error) {
      debugPrint('Gagal menampilkan notifikasi sistem: $error');
      return false;
    }
  }

  NotificationDetails _draftNotificationDetails(String body) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        _draftChannel.id,
        _draftChannel.name,
        channelDescription: _draftChannel.description,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@drawable/ic_stat_kilas',
        color: const Color(0xFF0048D4),
        styleInformation: BigTextStyleInformation(body),
      ),
    );
  }

  /// Menjadwalkan notifikasi lokal pengingat draft yang belum terunggah (FR-C6).
  Future<bool> scheduleDraftReminder({
    required int id,
    required String title,
    required String body,
    required Duration delay,
    Map<String, dynamic>? data,
    bool repeatDaily = true,
  }) async {
    if (!_supportsFcm || !_localNotificationsReady) return false;
    try {
      _ensureTimezoneInitialized();
      if (!_timezoneReady) return false;

      final scheduledDate = tz.TZDateTime.now(tz.local).add(delay);
      await _localNotifications.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: scheduledDate,
        notificationDetails: _draftNotificationDetails(body),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: repeatDaily ? DateTimeComponents.time : null,
        payload: jsonEncode(data ?? const {'type': _draftReminderType}),
      );
      return true;
    } catch (error) {
      debugPrint('Gagal menjadwalkan pengingat draft: $error');
      return false;
    }
  }

  /// Menampilkan atau menjadwalkan notifikasi uji untuk pengingat draft lokal (FR-C6).
  Future<bool> triggerDraftReminderTest({
    required int id,
    required String title,
    required String body,
    Duration delay = Duration.zero,
  }) async {
    if (!_supportsFcm || !_localNotificationsReady) return false;
    if (delay <= Duration.zero) {
      try {
        await _localNotifications.show(
          id: id,
          title: title,
          body: body,
          notificationDetails: _draftNotificationDetails(body),
          payload: jsonEncode(const {'type': _draftReminderType}),
        );
        return true;
      } catch (error) {
        debugPrint('Gagal menampilkan uji pengingat draft: $error');
        return false;
      }
    }
    return scheduleDraftReminder(
      id: id,
      title: title,
      body: body,
      delay: delay,
      repeatDaily: false,
    );
  }

  /// Membatalkan notifikasi lokal terjadwal untuk draft (FR-C6).
  Future<void> cancelDraftReminder(int id) async {
    if (!_supportsFcm || !_localNotificationsReady) return;
    try {
      await _localNotifications.cancel(id: id);
    } catch (error) {
      debugPrint('Gagal membatalkan pengingat draft: $error');
    }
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
      // Tampilkan sebagai pop-up notifikasi sistem seperti aplikasi pada
      // umumnya; SnackBar hanya cadangan bila notifikasi lokal tidak tersedia.
      unawaited(
        _showSystemNotification(message).then((shown) {
          if (!shown) _showFcmInAppBanner(message);
        }),
      );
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
          _pendingTapData = initialMessage.data;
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
    final pending = _pendingTapData;
    if (pending == null) return;
    _pendingTapData = null;
    _handleTapData(pending);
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
    final isDailyReminder = message.data['type'] == _dailyReminderType;

    SnackBarAction? action;
    if (isDailyReminder) {
      action = SnackBarAction(
        label: 'Buat Laporan',
        onPressed: () => _handleMessageTap(message),
      );
    } else if (targetId != null) {
      action = SnackBarAction(
        label: 'Lihat',
        onPressed: () => _handleMessageTap(message),
      );
    }

    ScaffoldMessenger.of(overlayContext)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(title),
          duration: const Duration(seconds: 6),
          behavior: SnackBarBehavior.floating,
          action: action,
        ),
      );
  }

  void _handleMessageTap(RemoteMessage message) => _handleTapData(message.data);

  /// Membaca payload data notifikasi (FCM maupun notifikasi lokal) lalu
  /// berpindah ke layar yang sesuai.
  void _handleTapData(Map<String, dynamic> data) {
    if (data.isEmpty) return;

    // Aplikasi masih di SplashScreen: tunda sampai MainScreen siap.
    if (navigatorKey.currentState == null) {
      _pendingTapData = data;
      return;
    }

    final String? type = data['type']?.toString();

    // FR-B7: pengingat harian "Belum melapor hari ini" membuka layar buat laporan.
    if (type == _dailyReminderType) {
      unawaited(_openCreateReport());
      return;
    }

    // FR-C6: pengingat lokal draft terjadwal membuka halaman Draft Laporan.
    if (type == _draftReminderType) {
      unawaited(_openRouteIfSignedIn(AppRoutes.drafts));
      return;
    }

    final String? targetId = (data['reportId'] ?? data['itemId'])?.toString();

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

    debugPrint('Notifikasi tanpa data navigasi: $data');
  }

  static const String _dailyReminderType = 'pengingat_harian';
  static const String _draftReminderType = 'draft_reminder';

  Future<void> _openCreateReport() => _openRouteIfSignedIn(AppRoutes.createReport);

  /// Membuka rute tujuan notifikasi jika pengguna masih login dan rute tersebut
  /// belum berada di paling atas stack navigasi.
  Future<void> _openRouteIfSignedIn(String routeName) async {
    final token = await AuthSessionService.getToken();
    if (token == null || token.isEmpty) return;

    final navigator = navigatorKey.currentState;
    if (navigator == null) return;

    var alreadyOpen = false;
    navigator.popUntil((route) {
      alreadyOpen = route.settings.name == routeName;
      return true; // hanya memeriksa rute teratas, tidak menutup apa pun
    });
    if (alreadyOpen) return;

    navigator.pushNamed(routeName);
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

    SnackBarAction? action;
    if (item.type == NotifType.pengingat) {
      action = SnackBarAction(
        label: 'Buat Laporan',
        onPressed: () {
          NotificationRepository.instance.markAsRead(item.id);
          unawaited(_openCreateReport());
        },
      );
    } else if (item.reportId != null && item.reportId!.isNotEmpty) {
      action = SnackBarAction(
        label: 'Lihat',
        onPressed: () {
          NotificationRepository.instance.markAsRead(item.id);
          navigatorKey.currentState?.pushNamed(
            AppRoutes.detail,
            arguments: item.reportId,
          );
        },
      );
    }

    ScaffoldMessenger.of(overlayContext)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(item.title),
          duration: const Duration(seconds: 5),
          behavior: SnackBarBehavior.floating,
          action: action,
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
