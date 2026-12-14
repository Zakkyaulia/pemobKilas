import 'package:flutter/material.dart';

import '../main.dart';
import '../widgets/home/home_bottom_nav.dart';
import 'home/home_screen.dart';
import 'map/map_screen.dart';
import 'notification/notification_screen.dart';
import 'profile/profile_screen.dart';
import 'report/create_report_screen.dart';
import 'report/data/draft_sync_service.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  static void switchToTab(BuildContext context, int navIndex) {
    final state = context.findAncestorStateOfType<_MainScreenState>();
    state?._onTabTapped(navIndex);
  }

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {

  int _currentIndex = 0;

  late final PageController _pageController;
  bool _registeredForLinks = false;

  final List<Widget> _pages = const [
    HomeScreen(),
    MapScreen(),
    NotificationScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _navToPage(_currentIndex));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      notificationService.consumePendingMessage();
      if (mounted) {
        _registeredForLinks = true;
        deepLinkService.onMainScreenReady();
      }
      notificationService.refreshNow();
      DraftSyncService.instance.syncPendingDrafts();
    });
  }

  @override
  void dispose() {
    if (_registeredForLinks) deepLinkService.onMainScreenDisposed();
    _pageController.dispose();
    super.dispose();
  }

  int _navToPage(int navIndex) {
    if (navIndex <= 1) return navIndex;
    if (navIndex >= 3) return navIndex - 1;
    return 0;
  }

  int _pageToNav(int pageIndex) {
    if (pageIndex <= 1) return pageIndex;
    return pageIndex + 1;
  }

  void _onTabTapped(int index) {
    if (index == 2) {

      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => const CreateReportScreen(),
        ),
      );
      return;
    }
    final pageIndex = _navToPage(index);
    final currentPage = _pageController.page?.round() ?? 0;
    final distance = (pageIndex - currentPage).abs();

    if (distance <= 1) {
      _pageController.animateToPage(
        pageIndex,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {

      _pageController.jumpToPage(pageIndex);
    }
  }

  void _onPageChanged(int pageIndex) {
    setState(() {
      _currentIndex = _pageToNav(pageIndex);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          PageView(
            controller: _pageController,
            onPageChanged: _onPageChanged,
            physics: const BouncingScrollPhysics(),
            children: _pages,
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: HomeBottomNav(
              currentIndex: _currentIndex,
              onTap: _onTabTapped,
            ),
          ),
        ],
      ),
    );
  }
}
