import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../main.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_spacing.dart';
import '../../theme/home_colors.dart';
import '../../theme/home_text_styles.dart';
import '../../widgets/home/home_app_bar.dart';
import '../../widgets/home/report_card.dart';
import '../../widgets/home/report_card_header.dart';
import '../../widgets/home/status_badge.dart';
import '../../widgets/home/user_avatar.dart';
import '../profile/data/user_profile_repository.dart';
import '../profile/models/user_profile_model.dart';
import '../search/search_filter_screen.dart';
import 'data/report_repository.dart';
import 'models/report_model.dart';
import 'report_detail_screen.dart';
import '../profile/public_profile_screen.dart';

/// Toast icon size (HTML `text-[18px]`).
const double _kToastIconSize = 18;

/// Toast gap between icon and text (Tailwind `gap-2` = 8px).
const double _kToastGap = 8;

/// Toast vertical padding (Tailwind `py-2.5` = 10px).
const double _kToastVPadding = 10;

/// Bottom margin to position toast above nav (HTML `bottom-20` = 80px).
const double _kToastBottomMargin = 80;

/// Horizontal margin for the toast pill.
const double _kToastHMargin = 40;

/// Home screen — Beranda feed assembling header, cards, and bottom nav.
///
/// Mengelola state feed laporan lokal `_reports` dan menangani navigasi
/// ke [ReportDetailScreen] serta menerima data return (pop result).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ReportRepository _repo = ReportRepository.instance;

  /// Filter terakhir yang diterapkan di halaman Cari & Filter (disimpan di memori).
  SearchFilterResult? _lastFilter;

  @override
  void initState() {
    super.initState();
    // Listen to repository changes (e.g. from detail screen) to rebuild feed
    _repo.addListener(_onRepoChanged);
    _repo.fetchReports();
  }

  @override
  void dispose() {
    _repo.removeListener(_onRepoChanged);
    super.dispose();
  }

  void _onRepoChanged() {
    if (mounted) setState(() {});
  }

  /// 5. Navigation / Result Workflow:
  /// Berpindah ke [ReportDetailScreen] membawa objek data [ReportModel],
  /// lalu menunggu (await) nilai result yang dikembalikan saat user kembali.
  Future<void> _navigateToDetail(ReportModel report) async {
    final updatedReport = await Navigator.push<ReportModel>(
      context,
      MaterialPageRoute(
        builder: (context) => ReportDetailScreen(report: report),
      ),
    );

    // Jika ada hasil perubahan data dari halaman detail, perbarui state feed
    if (updatedReport != null && mounted) {
      _repo.updateById(updatedReport.id, updatedReport);
    }
  }

  /// Navigasi ke halaman Cari & Filter, lalu terima hasil filter dari pop result.
  /// Ini mendemonstrasikan Navigation/Result workflow: mengirim data antar screen.
  Future<void> _navigateToSearch() async {
    final filterResult = await Navigator.push<SearchFilterResult>(
      context,
      MaterialPageRoute(
        // Kirim filter terakhir ke screen berikutnya agar pilihan user tidak reset
        builder: (context) => SearchFilterScreen(initialFilter: _lastFilter),
      ),
    );

    // 5. Navigation/Result: Terima data result dari screen Cari & Filter
    // (null berarti user kembali tanpa menekan "Terapkan filter")
    if (filterResult != null && mounted) {
      _lastFilter = filterResult;

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.filter_list,
                    size: _kToastIconSize, color: Colors.blueAccent),
                const SizedBox(width: _kToastGap),
                Flexible(
                  child: Text(
                    'Filter diterapkan: ${filterResult.resultCount} laporan',
                    style: HomeTextStyles.labelMd.copyWith(
                      color: HomeColors.inverseOnSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            backgroundColor: HomeColors.inverseSurface,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9999),
            ),
            elevation: 20,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: _kToastVPadding,
            ),
            margin: const EdgeInsets.fromLTRB(
              _kToastHMargin,
              0,
              _kToastHMargin,
              _kToastBottomMargin,
            ),
            duration: const Duration(seconds: 2),
          ),
        );
    }
  }

  void _handleFeedUpvote(int index, bool isUpvoted, int count) {
    final report = _repo[index];
    _repo.syncUpvote(report.id, isUpvoted, count);

    if (isUpvoted) {
      UserProfileRepository.instance.addActivity(
        actionType: ActivityActionType.upvote,
        title: 'Memberikan Upvote',
        description: 'Upvote pada laporan "${report.title ?? "Laporan Kampus"}"',
        reportId: report.id,
      );
    }

    // 4. Feedback: SnackBar
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.arrow_upward_rounded,
                size: _kToastIconSize,
                color: isUpvoted ? Colors.greenAccent : Colors.orangeAccent,
              ),
              const SizedBox(width: _kToastGap),
              Text(
                isUpvoted ? 'Upvote ditambahkan (+1)' : 'Upvote ditarik (-1)',
                style: HomeTextStyles.labelMd.copyWith(
                  color: HomeColors.inverseOnSurface,
                ),
              ),
            ],
          ),
          backgroundColor: HomeColors.inverseSurface,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9999),
          ),
          elevation: 20,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: _kToastVPadding,
          ),
          margin: const EdgeInsets.fromLTRB(
            _kToastHMargin,
            0,
            _kToastHMargin,
            _kToastBottomMargin,
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  /// 3. Validation & 4. Feedback (Feed Level):
  /// Memberikan feedback ketika tap upvote di feed dilakukan terlalu cepat (< 2 detik).
  void _handleFeedUpvoteCooldown() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.hourglass_empty_rounded,
                size: _kToastIconSize,
                color: HomeColors.statusCondition,
              ),
              const SizedBox(width: _kToastGap),
              Flexible(
                child: Text(
                  'Tunggu sebentar sebelum vote lagi',
                  style: HomeTextStyles.labelMd.copyWith(
                    color: HomeColors.inverseOnSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          backgroundColor: HomeColors.inverseSurface,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9999),
          ),
          elevation: 20,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: _kToastVPadding,
          ),
          margin: const EdgeInsets.fromLTRB(
            _kToastHMargin,
            0,
            _kToastHMargin,
            _kToastBottomMargin,
          ),
          duration: const Duration(milliseconds: 1500),
        ),
      );
  }

  void _handleFeedBookmark(int index, bool isBookmarked) {
    final report = _repo[index];
    _repo.syncBookmark(report.id, isBookmarked);

    UserProfileRepository.instance.addActivity(
      actionType: ActivityActionType.bookmark,
      title: isBookmarked ? 'Menyimpan ke Bookmark' : 'Menghapus Bookmark',
      description: isBookmarked
          ? 'Menyimpan laporan "${report.title ?? "Laporan Kampus"}"'
          : 'Menghapus laporan "${report.title ?? "Laporan Kampus"}" dari koleksi',
      reportId: report.id,
    );

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                size: _kToastIconSize,
                color: isBookmarked ? Colors.blueAccent : Colors.white,
              ),
              const SizedBox(width: _kToastGap),
              Text(
                isBookmarked
                    ? 'Laporan disimpan ke bookmark'
                    : 'Laporan dihapus dari bookmark',
                style: HomeTextStyles.labelMd.copyWith(
                  color: HomeColors.inverseOnSurface,
                ),
              ),
            ],
          ),
          backgroundColor: HomeColors.inverseSurface,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9999),
          ),
          elevation: 20,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: _kToastVPadding,
          ),
          margin: const EdgeInsets.fromLTRB(
            _kToastHMargin,
            0,
            _kToastHMargin,
            _kToastBottomMargin,
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> _showShareToast(BuildContext context, String reportId) async {
    // Menyalin tautan unik laporan secara nyata ke clipboard perangkat
    await Clipboard.setData(
      ClipboardData(text: 'https://kilas.app/p/$reportId'),
    );

    if (!context.mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.check_circle,
                size: _kToastIconSize,
                color: HomeColors.statusResolved,
              ),
              const SizedBox(width: _kToastGap),
              Text(
                'Tautan disalin ke clipboard',
                style: HomeTextStyles.labelMd.copyWith(
                  color: HomeColors.inverseOnSurface,
                ),
              ),
            ],
          ),
          backgroundColor: HomeColors.inverseSurface,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9999),
          ),
          elevation: 20,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: _kToastVPadding,
          ),
          margin: const EdgeInsets.fromLTRB(
            _kToastHMargin,
            0,
            _kToastHMargin,
            _kToastBottomMargin,
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _navigateToPublicProfile(ReportModel report) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublicProfileScreen.fromReport(report),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    // Header = status bar + 64px bar height.
    final headerHeight = topPadding + 64;
    // Bottom nav = 64px bar + safe area + extra space for FAB overflow.
    final bottomNavHeight = 64 + bottomPadding + 20;

    return Scaffold(
      backgroundColor: AppPalette.canvas(context),
      body: Stack(
        children: [
          // ── Scrollable feed ──────────────────────────────────────
          RefreshIndicator(
            color: HomeColors.primaryContainer,
            onRefresh: () => _repo.fetchReports(),
            child: ListView(
              padding: EdgeInsets.only(
                top: headerHeight,
                bottom: bottomNavHeight,
              ),
              children: [
                Container(
                  color: AppPalette.surface(context),
                  child: Column(
                    children: [
                      const _RegistrationCard(),
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: AppPalette.divider(context),
                      ),
                      for (int i = 0; i < _repo.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: AppPalette.divider(context),
                          ),
                        _FeedItem(
                          report: _repo[i],
                          onTap: () => _navigateToDetail(_repo[i]),
                          onAuthorTap: () => _navigateToPublicProfile(_repo[i]),
                          onUpvoteChanged: (isUpvoted, count) =>
                              _handleFeedUpvote(i, isUpvoted, count),
                          onUpvoteCooldown: _handleFeedUpvoteCooldown,
                          onBookmarkChanged: (isBookmarked) =>
                              _handleFeedBookmark(i, isBookmarked),
                          onSharePressed: () =>
                              _showShareToast(context, _repo[i].id),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Fixed header ─────────────────────────────────────────
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: HomeAppBar(onSearchPressed: _navigateToSearch),
          ),
        ],
      ),
    );
  }
}

/// Maps a [ReportModel] to a uniform [ReportCard] widget.
class _FeedItem extends StatelessWidget {
  const _FeedItem({
    required this.report,
    this.onTap,
    this.onAuthorTap,
    this.onUpvoteChanged,
    this.onUpvoteCooldown,
    this.onBookmarkChanged,
    this.onSharePressed,
  });

  final ReportModel report;
  final VoidCallback? onTap;
  final VoidCallback? onAuthorTap;
  final void Function(bool isUpvoted, int count)? onUpvoteChanged;
  final VoidCallback? onUpvoteCooldown;
  final void Function(bool isBookmarked)? onBookmarkChanged;
  final VoidCallback? onSharePressed;

  @override
  Widget build(BuildContext context) {
    return ReportCard(
      header: _buildHeader(),
      title: report.title ?? report.contentTitle ?? '',
      description: report.description ?? report.contentDescription ?? '',
      imageUrl: report.imageUrl,
      media: report.media,
      imageHeight: report.imageHeight ?? 224,
      aspectRatio: report.aspectRatio,
      imageSemanticLabel: report.imageSemanticLabel,
      upvoteCount: report.upvoteCount,
      isUpvoted: report.isUpvoted,
      isBookmarked: report.isBookmarked,
      timestamp: report.timeAgoDisplay,
      isEdited: report.isEdited,
      onTap: onTap,
      onUpvoteChanged: onUpvoteChanged,
      onUpvoteCooldown: onUpvoteCooldown,
      onBookmarkChanged: onBookmarkChanged,
      onSharePressed: onSharePressed,
    );
  }

  ReportCardHeader _buildHeader() {
    final currentUser = UserProfileRepository.instance.currentUser;
    final isCurrentUser = report.authorName == currentUser.nama ||
        report.authorUsername == currentUser.username;
    final effectiveAvatar = isCurrentUser ? currentUser.fotoProfil : report.authorAvatarUrl;

    final Widget avatar = UserAvatar(
      avatarUrl: effectiveAvatar,
      initials: report.authorInitials,
      icon: report.authorIcon,
      backgroundColor: report.avatarBgColor,
      foregroundColor: report.avatarFgColor,
    );

    final Widget badge = report.badgeVariant == BadgeVariant.dot
        ? StatusBadge.dot(
            label: report.badgeLabel,
            dotColor: report.badgeDotColor!,
            backgroundColor: report.badgeBgColor,
            textColor: report.badgeTextColor,
          )
        : StatusBadge.icon(
            label: report.badgeLabel,
            icon: report.badgeIcon!,
            backgroundColor: report.badgeBgColor,
            textColor: report.badgeTextColor,
          );

    return ReportCardHeader(
      avatar: avatar,
      displayName: report.authorName,
      // Jangan tampilkan email/handle di feed agar header lapang dan tidak menumpuk
      username: null,
      metaIcon: report.metaIcon,
      metaIconColor: report.metaIconColor,
      // Hanya lokasi (waktu upload dipindah ke footer di bawah button upvote)
      metaText: report.locationDisplay,
      badge: badge,
      onAuthorTap: onAuthorTap,
    );
  }
}

/// Menampilkan status izin notifikasi dan Firebase Installation ID (FID) perangkat.
/// Nilai FID dipakai untuk mengirim notifikasi uji dari Firebase Console.
class _RegistrationCard extends StatelessWidget {
  const _RegistrationCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      color: AppPalette.surface(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Status perangkat',
            style: HomeTextStyles.labelLg.copyWith(
              fontWeight: FontWeight.w700,
              color: AppPalette.textPrimary(context),
            ),
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder<AuthorizationStatus?>(
            valueListenable: notificationService.authorizationStatus,
            builder: (context, status, _) {
              return Text(
                'Izin notifikasi: ${status ?? "belum diketahui"}',
                style: HomeTextStyles.bodySm.copyWith(
                  color: AppPalette.textSecondary(context),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<String?>(
            valueListenable: notificationService.installationId,
            builder: (context, id, _) {
              if (id == null) {
                return Row(
                  children: [
                    const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Mendaftarkan perangkat ke FCM...',
                      style: HomeTextStyles.bodySm.copyWith(
                        color: AppPalette.textSecondary(context),
                      ),
                    ),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(
                    id,
                    style: HomeTextStyles.bodySm.copyWith(
                      color: AppPalette.textPrimary(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: id));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Installation ID berhasil disalin'),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('Salin Installation ID'),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
