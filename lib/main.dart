import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'routes/app_routes.dart';
import 'screens/splash/splash_screen.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';
import 'theme/app_theme_controller.dart';
import 'theme/home_colors.dart';

/// Kunci navigator global untuk navigasi saat notifikasi FCM ditekan.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Layanan notifikasi FCM global.
final NotificationService notificationService =
    NotificationService(navigatorKey);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Didaftarkan sebelum runApp agar pesan yang tiba saat aplikasi
  // berada di background atau tertutup tetap tertangani.
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  await AppThemeController.init();
  await notificationService.init();

  runApp(const KilasApp());
}

/// Root widget for the KILAS application.
///
/// Configures [MaterialApp] with the centralized [AppTheme],
/// [navigatorKey] dan [AppRoutes] untuk navigasi notifikasi FCM,
/// and sets [SplashScreen] as the initial animated entry point.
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
        );
      },
    );
  }
}
