import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../home/data/report_repository.dart';
import '../home/models/report_model.dart';
import 'data/user_profile_repository.dart';
import 'settings_screen.dart';
import '../report/draft_screen.dart';
import 'widgets/profile_activity_tab.dart';
import 'widgets/profile_app_bar.dart';
import 'widgets/profile_bookmarks_tab.dart';
import 'widgets/profile_header.dart';
import 'widgets/profile_reports_tab.dart';
import 'widgets/profile_stats_row.dart';
import 'widgets/profile_tab_bar.dart';

/// Halaman Profil Utama Pengguna (Akun) KILAS UNAND.
///
/// Menyajikan:
/// 1. Header Profil (FR-03 & Identitas Mahasiswa).
/// 2. Dashboard Statistik Pribadi (FR-17 & FR-B6).
/// 3. Tab Konten: Laporan Sendiri (FR-05, FR-06), Koleksi Bookmark (FR-10), dan Riwayat Aktivitas (FR-24).
/// 4. Pengaturan Cepat & Keluar Akun (FR-18, FR-23, FR-02).
///
/// Kerangka layout, header frosted glass, typography, dan spacing disinkronisasi
/// secara konsisten dengan halaman Beranda (HomeScreen).
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int _selectedTab = 0;
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _revision = ReportRepository.instance.contentRevision;
    ReportRepository.instance.addListener(_onContentChanged);
    _refreshProfileData();
  }

  @override
  void dispose() {
    ReportRepository.instance.removeListener(_onContentChanged);
    super.dispose();
  }

  void _onContentChanged() {
    final rev = ReportRepository.instance.contentRevision;
    if (_revision == rev) return;
    _revision = rev;
    UserProfileRepository.instance.fetchMyStats();
  }

  Future<void> _refreshProfileData() async {
    await ReportRepository.instance.loadCachedBookmarks();
    await Future.wait([
      UserProfileRepository.instance.fetchProfileFromBackend(),
      UserProfileRepository.instance.fetchMyStats(),
      UserProfileRepository.instance.fetchMyActivities(),
      ReportRepository.instance.fetchBookmarks(),
    ]);
  }

  void _navigateToSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  void _navigateToDrafts() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const DraftScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    // Header = status bar + 64px bar height (identik dengan HomeScreen).
    final headerHeight = topPadding + 64;
    // Bottom nav = 64px bar + safe area + extra space for FAB overflow.
    final bottomNavHeight = 64 + bottomPadding + 20;

    return Scaffold(
      backgroundColor: AppPalette.canvas(context),
      body: Stack(
        children: [
          // ── Scrollable profile content ───────────────────────────
          AnimatedBuilder(
            animation: Listenable.merge([
              UserProfileRepository.instance,
              ReportRepository.instance,
            ]),
            builder: (context, _) {
              final repo = UserProfileRepository.instance;
              final profile = repo.profile;
              final allReports = ReportRepository.instance.reports;
              final cleanMyUsername =
                  profile.username.replaceAll('@', '').trim().toLowerCase();

              // Gunakan laporan & metrik langsung dari backend jika sudah dimuat,
              // agar 100% konsisten dengan tampilan Profil Publik saat dikunjungi.
              final List<ReportModel> myReports;
              final int totalReports;
              final int totalUpvotes;
              final int reportsThisMonth;

              if (repo.hasLoadedStats) {
                myReports = repo.myReports;
                totalReports = repo.totalReportsCount;
                totalUpvotes = repo.totalUpvotesCount;
                reportsThisMonth = repo.reportsThisMonthCount;
              } else {
                myReports = allReports.where((r) {
                  if (profile.userId.isNotEmpty &&
                      r.userId != null &&
                      r.userId == profile.userId) {
                    return true;
                  }
                  final authorUname = (r.authorUsername ?? '')
                      .replaceAll('@', '')
                      .trim()
                      .toLowerCase();
                  return cleanMyUsername.isNotEmpty &&
                      authorUname == cleanMyUsername;
                }).toList();
                totalReports = myReports.length;
                totalUpvotes = myReports.fold<int>(
                  0,
                  (acc, curr) => acc + curr.upvoteCount,
                );
                final now = DateTime.now();
                reportsThisMonth = myReports
                    .where((r) =>
                        r.createdAt != null &&
                        r.createdAt!.year == now.year &&
                        r.createdAt!.month == now.month)
                    .length;
              }

              // Laporan bookmark milik pengguna (FR-A7), didukung cache SQLite
              final myBookmarks = ReportRepository.instance.bookmarks;

              return RefreshIndicator(
                edgeOffset: headerHeight,
                onRefresh: _refreshProfileData,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: EdgeInsets.only(
                    top: headerHeight,
                    bottom: bottomNavHeight,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Header Profil (FR-03 & Identitas)
                      ProfileHeader(user: profile),

                      const SizedBox(height: 8),

                      // 2. Baris Statistik Pribadi (FR-17 & FR-B6)
                      ProfileStatsRow(
                        totalReports: totalReports,
                        totalUpvotes: totalUpvotes,
                        reportsThisMonth: reportsThisMonth,
                      ),

                      const SizedBox(height: 12),

                      // 3. Tab Bar (Laporan, Bookmark, Riwayat)
                      ProfileTabBar(
                        selectedIndex: _selectedTab,
                        onTabChanged: (index) {
                          setState(() => _selectedTab = index);
                        },
                        reportCount: totalReports,
                      ),

                      const SizedBox(height: 12),

                      // 4. Konten Tab Terpilih
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: _buildTabContent(
                          _selectedTab,
                          myReports: myReports,
                          myBookmarks: myBookmarks,
                        ),
                      ),

                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              );
            },
          ),

          // ── Fixed frosted header bar (konsisten dengan HomeAppBar) ────────
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ProfileAppBar(
              onSettingsPressed: _navigateToSettings,
              onDraftPressed: _navigateToDrafts,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabContent(
    int tabIndex, {
    required List<ReportModel> myReports,
    required List<ReportModel> myBookmarks,
  }) {
    switch (tabIndex) {
      case 0:
        return ProfileReportsTab(
          key: const ValueKey('reports_tab'),
          reports: myReports,
        );
      case 1:
        return ProfileBookmarksTab(
          key: const ValueKey('bookmarks_tab'),
          bookmarks: myBookmarks,
        );
      case 2:
        return const ProfileActivityTab(
          key: ValueKey('activity_tab'),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
