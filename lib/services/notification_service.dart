import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../routes/app_routes.dart';
import '../screens/notification/data/notification_repository.dart';
import '../screens/notification/models/notification_model.dart';

/// Handler untuk pesan yang tiba saat aplikasi berada di background
/// atau sudah ditutup.
///
/// Harus berupa fungsi top-level dengan anotasi `@pragma('vm:entry-point')`
/// agar tetap berjalan pada isolate terpisah termasuk saat mode rilis.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('Pesan background diterima: ${message.messageId}');
  debugPrint('Data: ${message.data}');
}

/// Mengatur izin notifikasi, registrasi perangkat (FID), serta penanganan
/// pesan FCM pada keadaan foreground, background, dan terminated.
class NotificationService {
  NotificationService(this.navigatorKey);

  /// Dipakai untuk berpindah layar dari luar widget, termasuk saat
  /// aplikasi dibuka dari notifikasi tanpa BuildContext aktif.
  final GlobalKey<NavigatorState> navigatorKey;

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  /// Firebase Installation ID perangkat ini (dipakai mengirim notifikasi uji
  /// dari Firebase Console atau mendaftarkan perangkat ke server).
  final ValueNotifier<String?> installationId = ValueNotifier<String?>(null);

  /// Status izin notifikasi yang diberikan pengguna.
  final ValueNotifier<AuthorizationStatus?> authorizationStatus =
      ValueNotifier<AuthorizationStatus?>(null);

  StreamSubscription<String>? _registrationSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedAppSubscription;

  /// Menyimpan pesan awal dari [getInitialMessage] jika aplikasi masih
  /// menampilkan SplashScreen saat baru dibuka dari keadaan terminated.
  RemoteMessage? _pendingInitialMessage;

  Future<void> init() async {
    await _requestPermission();
    _listenRegistration();
    try {
      await _messaging.register();
    } catch (error) {
      debugPrint('Gagal mendaftarkan perangkat ke FCM: $error');
    }
    _listenMessages();
    await _handleInitialMessage();
  }

  /// Meminta izin menampilkan notifikasi (wajib di Android 13+).
  Future<void> _requestPermission() async {
    try {
      final settings = await _messaging.requestPermission();
      authorizationStatus.value = settings.authorizationStatus;
      debugPrint('Status izin: ${settings.authorizationStatus}');
    } catch (error) {
      debugPrint('Gagal meminta izin notifikasi: $error');
    }
  }

  /// Berlangganan stream `onRegistered` SEBELUM memanggil `register()`,
  /// agar Firebase Installation ID (FID) tidak terlewat.
  void _listenRegistration() {
    _registrationSubscription = _messaging.onRegistered.listen(
      (String id) {
        installationId.value = id;
        debugPrint('Firebase Installation ID: $id');
      },
      onError: (Object error) {
        debugPrint('Gagal registrasi ke FCM: $error');
      },
    );
  }

  void _listenMessages() {
    // Aplikasi sedang terbuka (foreground): notifikasi tidak ditampilkan sistem,
    // sehingga aplikasi menampilkannya lewat banner/SnackBar in-app.
    _foregroundSubscription = FirebaseMessaging.onMessage.listen((
      RemoteMessage message,
    ) {
      debugPrint('Pesan foreground: ${message.messageId}');
      debugPrint('Data pesan: ${message.data}');
      _recordIncomingNotification(message);
      _showInAppBanner(message);
    });

    // Aplikasi berada di background, lalu notifikasi ditekan pengguna.
    _openedAppSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
      _handleMessageTap,
    );
  }

  /// Menangani notifikasi yang membuka aplikasi dari keadaan terminated.
  Future<void> _handleInitialMessage() async {
    try {
      final RemoteMessage? initialMessage = await _messaging
          .getInitialMessage();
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

  /// Menjalankan navigasi tertunda setelah SplashScreen selesai dan
  /// halaman utama sudah siap.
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
        reportId: reportId,
      ),
    );
  }

  /// Menampilkan isi notifikasi di dalam aplikasi memakai SnackBar,
  /// lengkap dengan aksi "Lihat" untuk membuka laporan terkait.
  void _showInAppBanner(RemoteMessage message) {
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
          action: targetId == null
              ? null
              : SnackBarAction(
                  label: 'Lihat',
                  onPressed: () => _handleMessageTap(message),
                ),
        ),
      );
  }

  /// Membaca payload data lalu berpindah ke layar detail laporan.
  ///
  /// Mendukung payload proyek kelompok KILAS:
  /// - `type`: `'upvote_milestone'` atau `'report_detail'` (serta `'detail'` untuk uji modul)
  /// - `reportId` (serta `itemId` sebagai alias)
  void _handleMessageTap(RemoteMessage message) {
    final String? type = message.data['type'];
    final String? targetId =
        message.data['reportId'] ?? message.data['itemId'];

    const supportedTypes = {'upvote_milestone', 'report_detail', 'detail'};

    if (supportedTypes.contains(type) &&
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

  void dispose() {
    _registrationSubscription?.cancel();
    _foregroundSubscription?.cancel();
    _openedAppSubscription?.cancel();
    installationId.dispose();
    authorizationStatus.dispose();
  }
}
