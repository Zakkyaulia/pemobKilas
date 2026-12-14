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

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

final NotificationService notificationService =
    NotificationService(navigatorKey);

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
