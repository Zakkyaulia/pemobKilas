import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../theme/app_spacing.dart';
import '../../theme/home_colors.dart';
import '../../theme/home_text_styles.dart';
import '../../utils/report_share_helper.dart';
import '../../utils/time_utils.dart';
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

const double _kToastIconSize = 18;

const double _kToastGap = 8;

const double _kToastVPadding = 10;

const double _kToastBottomMargin = 80;

const double _kToastHMargin = 40;

const double _kLoadMoreThreshold = 400;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ReportRepository _repo = ReportRepository.instance;

  SearchFilterResult? _lastFilter;

  final ScrollController _scrollController = ScrollController();

  String? _initialError;

  @override
  void initState() {
    super.initState();

    _repo.addListener(_onRepoChanged);
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadInitialFeed());
  }

  @override
  void dispose() {
    _repo.removeListener(_onRepoChanged);
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onRepoChanged() {
    if (mounted) setState(() {});
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;

    if (_repo.loadMoreError != null) return;
    if (_scrollController.position.extentAfter < _kLoadMoreThreshold) {
      _repo.loadMore();
    }
  }

  Future<void> _loadInitialFeed() async {
    await _repo.loadCached();
    if (!mounted) return;

    await _refreshFeed(notifyFailure: !_repo.isFromCache);
  }

  Future<void> _refreshFeed({bool notifyFailure = true}) async {
    try {
      final applied = await _repo.refresh();
      if (!applied) return;
      if (mounted) setState(() => _initialError = null);
    } catch (e) {
      if (!mounted) return;
      if (_repo.length == 0) {
        setState(() => _initialError = e.toString());
      } else if (notifyFailure) {

        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Gagal memperbarui laporan. Periksa koneksi lalu coba lagi.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
      }
    }
  }

  Future<void> _clearFilter() async {
    try {
      final applied = await _repo.refresh(filter: ReportFilter.none);
      if (applied && mounted) setState(() => _lastFilter = null);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Gagal memuat ulang laporan. Periksa koneksi lalu coba lagi.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Widget _buildStaleCacheBar(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(AppSpacing.sm),
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        color: AppPalette.surfaceSubtle(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppPalette.divider(context)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.cloud_off_rounded,
            size: 18,
            color: AppPalette.textSecondary(context),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Tidak dapat terhubung ke server. Menampilkan data terakhir, '
                '${TimeUtils.formatDayAndTime(_repo.cachedAt!)}.',
                style: HomeTextStyles.bodySm.copyWith(
                  color: AppPalette.textPrimary(context),
                ),
              ),
            ),
          ),
          TextButton(
            onPressed: _repo.isLoading ? null : _refreshFeed,
            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveFilterBar(BuildContext context) {
    final summary = _lastFilter?.summary ?? '';
    final total = _repo.totalCount;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      padding: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        color: HomeColors.primaryContainer.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: HomeColors.primaryContainer.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.filter_list,
            size: 18,
            color: HomeColors.primaryContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: GestureDetector(
              onTap: _navigateToSearch,
              child: Text(
                [
                  'Filter aktif',
                  if (summary.isNotEmpty) summary,
                  if (total != null) '$total laporan',
                ].join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: HomeTextStyles.labelMd.copyWith(
                  color: AppPalette.textPrimary(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          TextButton(onPressed: _clearFilter, child: const Text('Hapus')),
        ],
      ),
    );
  }

  Widget _buildFeedFooter(BuildContext context) {
    final secondary = AppPalette.textSecondary(context);
    Widget message(String text, {IconData? icon, Widget? action}) => Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: 32,
      ),
      child: Column(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 40, color: secondary),
            const SizedBox(height: 12),
          ],
          Text(
            text,
            textAlign: TextAlign.center,
            style: HomeTextStyles.bodySm.copyWith(
              color: secondary,
              height: 1.4,
            ),
          ),
          ?action,
        ],
      ),
    );

    if (_repo.isFromCache && !_repo.isLoading) {
      return message(
        'Sambungkan ke internet untuk melihat laporan lainnya.',
        icon: Icons.cloud_off_rounded,
      );
    }

    if (!_repo.hasLoadedOnce) {
      if (_repo.isLoading || _initialError == null) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return message(
        'Gagal memuat laporan. Tarik ke bawah untuk mencoba lagi.',
        icon: Icons.cloud_off_rounded,
      );
    }

    if (_repo.length == 0) {
      if (_repo.activeFilter.isActive) {
        return message(
          'Tidak ada laporan yang cocok dengan filter ini.',
          icon: Icons.search_off_rounded,
          action: TextButton(
            onPressed: _clearFilter,
            child: const Text('Hapus filter'),
          ),
        );
      }
      return message(
        'Belum ada laporan. Jadilah yang pertama melaporkan kondisi kampus!',
        icon: Icons.inbox_outlined,
      );
    }

    if (_repo.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }

    if (_repo.loadMoreError != null) {
      return message(
        'Gagal memuat laporan berikutnya.',
        action: TextButton(
          onPressed: _repo.loadMore,
          child: const Text('Coba lagi'),
        ),
      );
    }

    if (!_repo.hasMore) {
      return message('Semua laporan sudah ditampilkan');
    }

    return const SizedBox(height: 48);
  }

  Future<void> _navigateToDetail(ReportModel report) async {
    final updatedReport = await Navigator.push<ReportModel>(
      context,
      MaterialPageRoute(
        builder: (context) => ReportDetailScreen(report: report),
      ),
    );

    if (updatedReport != null && mounted) {
      _repo.updateById(updatedReport.id, updatedReport);
    }
  }

  Future<void> _navigateToSearch() async {
    final filterResult = await Navigator.push<SearchFilterResult>(
      context,
      MaterialPageRoute(

        builder: (context) => SearchFilterScreen(initialFilter: _lastFilter),
      ),
    );

    if (filterResult != null && mounted) {

      setState(() => _lastFilter = filterResult.isActive ? filterResult : null);

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.filter_list,
                  size: _kToastIconSize,
                  color: Colors.blueAccent,
                ),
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
        description:
            'Upvote pada laporan "${report.title ?? "Laporan Kampus"}"',
        reportId: report.id,
      );
    }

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

    if (isBookmarked) {
      UserProfileRepository.instance.addActivity(
        actionType: ActivityActionType.bookmark,
        title: 'Anda menyimpan laporan ke bookmark',
        description: report.title ?? 'Laporan Kampus',
        reportId: report.id,
      );
    }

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

  Future<void> _handleShareReport(
    BuildContext context,
    ReportModel report,
  ) async {
    await ReportShareHelper.showShareSheet(context, report);
  }

  void _navigateToPublicProfile(ReportModel report) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PublicProfileScreen.fromReport(report)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    final headerHeight = topPadding + 64;

    final bottomNavHeight = 64 + bottomPadding + 20;

    return Scaffold(
      backgroundColor: AppPalette.canvas(context),
      body: Stack(
        children: [

          RefreshIndicator(
            color: HomeColors.primaryContainer,

            onRefresh: _refreshFeed,

            child: ListView.builder(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.only(
                top: headerHeight,
                bottom: bottomNavHeight,
              ),
              itemCount:
                  _repo.length +
                  1 +
                  (_repo.activeFilter.isActive ? 1 : 0) +
                  (_repo.isShowingStaleCache ? 1 : 0),
              itemBuilder: (context, index) {
                var cursor = index;
                if (_repo.isShowingStaleCache) {
                  if (cursor == 0) return _buildStaleCacheBar(context);
                  cursor -= 1;
                }
                final hasFilterBar = _repo.activeFilter.isActive;
                if (hasFilterBar && cursor == 0) {
                  return _buildActiveFilterBar(context);
                }
                final i = hasFilterBar ? cursor - 1 : cursor;
                if (i == _repo.length) return _buildFeedFooter(context);
                final report = _repo[i];
                return ColoredBox(
                  color: AppPalette.surface(context),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (i > 0)
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: AppPalette.divider(context),
                        ),
                      _FeedItem(
                        key: ValueKey(report.id),
                        report: report,
                        onTap: () => _navigateToDetail(report),
                        onAuthorTap: () => _navigateToPublicProfile(report),
                        onUpvoteChanged: (isUpvoted, count) =>
                            _handleFeedUpvote(i, isUpvoted, count),
                        onUpvoteCooldown: _handleFeedUpvoteCooldown,
                        onBookmarkChanged: (isBookmarked) =>
                            _handleFeedBookmark(i, isBookmarked),
                        onSharePressed: () =>
                            _handleShareReport(context, report),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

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

class _FeedItem extends StatelessWidget {
  const _FeedItem({
    super.key,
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
    final isCurrentUser =
        report.authorName == currentUser.nama ||
        report.authorUsername == currentUser.username;
    final effectiveAvatar = isCurrentUser
        ? currentUser.fotoProfil
        : report.authorAvatarUrl;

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
            dotColor: report.badgeDotColor ?? HomeColors.statusCondition,
            backgroundColor: report.badgeBgColor,
            textColor: report.badgeTextColor,
          )
        : StatusBadge.icon(
            label: report.badgeLabel,
            icon: report.badgeIcon ?? Icons.campaign,
            backgroundColor: report.badgeBgColor,
            textColor: report.badgeTextColor,
          );

    return ReportCardHeader(
      avatar: avatar,
      displayName: report.authorName,

      username: null,
      metaIcon: report.metaIcon,
      metaIconColor: report.metaIconColor,

      metaText: report.locationDisplay,
      badge: badge,
      onAuthorTap: onAuthorTap,
    );
  }
}
