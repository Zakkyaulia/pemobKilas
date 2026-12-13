import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'routes/app_routes.dart';
import 'screens/report/data/draft_reminder_service.dart';
import 'screens/report/data/draft_sync_service.dart';
import 'screens/splash/splash_screen.dart';
import 'services/deep_link_service.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';
import 'theme/app_theme_controller.dart';
import 'theme/home_colors.dart';
import 'widgets/home/video_player_box.dart';

/// Kunci navigator global untuk navigasi saat notifikasi ditekan.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Layanan notifikasi global (FCM pada Android + sinkronisasi REST API).
final NotificationService notificationService =
    NotificationService(navigatorKey);

/// Pembuka tautan laporan yang dibagikan (FR-A4).
final DeepLinkService deepLinkService = DeepLinkService(navigatorKey);

bool get _supportsFirebaseAndroid =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  deepLinkService.init();

  if (_supportsFirebaseAndroid) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      // Didaftarkan sebelum runApp agar pesan yang tiba saat aplikasi
      // berada di background atau tertutup tetap tertangani.
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    } catch (error) {
      debugPrint('Inisialisasi Firebase dilewati: $error');
    }
  }

  await AppThemeController.init();
  await notificationService.init();
  await DraftSyncService.instance.init();
  await DraftReminderService.instance.init();

  runApp(const KilasApp());
}

/// Root widget for the KILAS application.
///
/// Configures [MaterialApp] with the centralized [AppTheme],
/// [navigatorKey] dan [AppRoutes] untuk navigasi notifikasi FCM & in-app,
/// and sets [SplashScreen] as the initial entry point.
class KilasApp extends StatelessWidget {
  const KilasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppThemeController.themeMode,
      builder: (context, currentMode, _) {
        return MaterialApp(
          title: 'KILAS',
          debugShowCheckedModeBanner: false,
          navigatorKey: navigatorKey,
          navigatorObservers: [videoRouteObserver],
          themeMode: currentMode,
          theme: AppTheme.light.copyWith(
            extensions: <ThemeExtension<dynamic>>[StatusColors.light],
          ),
          darkTheme: AppTheme.dark.copyWith(
            extensions: <ThemeExtension<dynamic>>[StatusColors.light],
          ),
          onGenerateRoute: AppRoutes.onGenerateRoute,
          onUnknownRoute: AppRoutes.onUnknownRoute,
          home: const SplashScreen(),
          // Selalu mulai dari splash walaupun dibuka lewat tautan laporan;
          // DeepLinkService membuka laporannya setelah MainScreen siap.
          onGenerateInitialRoutes: (_) => [
            MaterialPageRoute<void>(
              builder: (_) => const SplashScreen(),
              settings: const RouteSettings(name: Navigator.defaultRouteName),
            ),
          ],
        );
      },
    );
  }
}
