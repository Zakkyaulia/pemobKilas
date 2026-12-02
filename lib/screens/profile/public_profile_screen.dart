import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_palette.dart';
import '../../theme/app_spacing.dart';
import '../../theme/home_colors.dart';
import '../../theme/home_text_styles.dart';
import '../home/data/report_repository.dart';
import 'data/public_profile_repository.dart';
import '../../utils/profile_link.dart';
import '../home/models/report_model.dart';
import '../home/report_detail_screen.dart';

import 'data/campus_users_data.dart';
import '../../utils/app_snackbar.dart';
import '../../widgets/profile/stat_metric_card.dart';

/// Halaman Profil Publik Mahasiswa (FR-16 & FR-B5).
///
/// Ditampilkan saat:
/// 1. Memindai QR profil mahasiswa lain dari pemindai QR.
/// 2. Menekan avatar/nama pengirim laporan pada Feed beranda atau Detail Laporan.
///
/// Karakteristik Profil Publik sesuai PRD:
/// - Menampilkan identitas publik: Foto profil, nama lengkap, username, fakultas/jurusan (jika diisi), bio.
/// - Menampilkan metrik kontribusi publik: Jumlah laporan terbitan, total upvote diterima.
/// - Menampilkan daftar laporan yang dipublikasikan oleh mahasiswa tersebut.
/// - Tombol interaktif untuk menyalin tautan profil dan menampilkan QR publik.
/// - Menjamin privasi: TIDAK menampilkan tab bookmark (privat), riwayat aktivitas pribadi (audit log), atau tombol edit/pengaturan akun.
class PublicProfileScreen extends StatefulWidget {
  const PublicProfileScreen({
    super.key,
    required this.name,
    required this.username,
    this.avatarUrl,
    this.initials,
    this.jurusan,
    this.fakultas,
    this.bio = '',
    this.avatarBgColor,
    this.avatarFgColor,
  });

  /// Factory untuk membuat [PublicProfileScreen] dari sebuah [ReportModel].
  factory PublicProfileScreen.fromReport(ReportModel report) {
    final cleanUsername = report.authorUsername ?? '';
    return PublicProfileScreen(
      name: report.authorName,
      username: cleanUsername,
      avatarUrl: report.authorAvatarUrl,
      initials: report.authorInitials,
      avatarBgColor: report.avatarBgColor,
      avatarFgColor: report.avatarFgColor,
    );
  }

  /// Factory untuk membuat [PublicProfileScreen] dari sebuah [CampusUserItem].
  factory PublicProfileScreen.fromCampusUser(CampusUserItem user) {
    return PublicProfileScreen(
      name: user.name,
      username: user.username,
      avatarUrl: user.avatarUrl,
      initials: user.initials,
      jurusan: user.jurusan,
      fakultas: user.fakultas,
      bio: user.bio,
      avatarBgColor: user.avatarBgColor,
      avatarFgColor: user.avatarFgColor,
    );
  }

  final String name;
  final String username;
  final String? avatarUrl;
  final String? initials;
  final String? jurusan;
  final String? fakultas;
  final String bio;
  final Color? avatarBgColor;
  final Color? avatarFgColor;

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  late final PublicProfileRepository _repo;
  final ScrollController _scrollController = ScrollController();
  int _revision = 0;
  String get name => _repo.profile?.name ?? widget.name;
  String get username =>
      _repo.profile?.displayUsername ??
      '@${widget.username.replaceFirst(RegExp(r'^@'), '')}';
  String? get avatarUrl =>
      _repo.profile == null ? widget.avatarUrl : _repo.profile!.avatarUrl;
  String? get initials => _repo.profile?.initials ?? widget.initials;
  String? get jurusan => _repo.profile?.jurusan;
  String? get fakultas => _repo.profile?.fakultas;
  String get bio => _repo.profile?.bio ?? '';
  Color? get avatarBgColor =>
      _repo.profile?.avatarBgColor ?? widget.avatarBgColor;
  Color? get avatarFgColor =>
      _repo.profile?.avatarFgColor ?? widget.avatarFgColor;
  String get _displayInitials =>
      initials?.isNotEmpty == true ? initials! : 'UN';

  @override
  void initState() {
    super.initState();
    _repo = PublicProfileRepository(username: widget.username);
    _revision = ReportRepository.instance.contentRevision;
    ReportRepository.instance.addListener(_onContentChanged);
    _scrollController.addListener(_onScroll);
    _repo.refresh();
  }

  void _onContentChanged() {
    final revision = ReportRepository.instance.contentRevision;
    if (_revision == revision) return;
    _revision = revision;
    _repo.refresh();
  }

  void _onScroll() {
    if (_scrollController.hasClients &&
        _scrollController.position.extentAfter < 300 &&
        _repo.reportsError == null) {
      _repo.loadMore();
    }
  }

  @override
  void dispose() {
    ReportRepository.instance.removeListener(_onContentChanged);
    _scrollController.dispose();
    _repo.dispose();
    super.dispose();
  }

  void _handleCopyProfileLink(BuildContext context) {
    final clean = ProfileLink.normalizeUsername(username);
    if (clean == null) return;
    Clipboard.setData(ClipboardData(text: ProfileLink.forUsername(clean)));
    AppSnackbar.showSuccess(context, 'Tautan profil berhasil disalin.');
  }

  Widget _notice(String message, VoidCallback retry) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Column(
      children: [
        const Icon(Icons.cloud_off_rounded),
        const SizedBox(height: 12),
        Text(message, textAlign: TextAlign.center),
        TextButton.icon(
          onPressed: retry,
          icon: const Icon(Icons.refresh),
          label: const Text('Coba lagi'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _repo,
    builder: (context, _) {
      final isDark = AppPalette.isDark(context);
      final profile = _repo.profile;
      final userReports = _repo.reports;
      return Scaffold(
        backgroundColor: AppPalette.canvas(context),
        appBar: AppBar(
          title: Text(profile == null ? 'Profil Publik' : username),
          actions: [
            if (profile != null)
              IconButton(
                tooltip: 'Salin tautan profil',
                icon: const Icon(Icons.link),
                onPressed: () => _handleCopyProfileLink(context),
              ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _repo.refresh,
          child: ListView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              if (_repo.loading) const LinearProgressIndicator(),
              if (_repo.error != null)
                _notice(
                  profile == null
                      ? _repo.error!
                      : '${_repo.error!}\nData terakhir masih ditampilkan.',
                  () => _repo.refresh(),
                ),
              if (profile != null) ...[
                const SizedBox(height: 12),
                _buildProfileHeroCard(context, isDark),
                const SizedBox(height: 16),
                _buildContributionStatsRow(
                  context,
                  totalReports: profile.reportCount,
                  totalUpvotes: profile.totalUpvotes,
                  isDark: isDark,
                ),
                const SizedBox(height: 24),
                Text(
                  'LAPORAN PUBLIK (${profile.reportCount})',
                  style: HomeTextStyles.labelMd,
                ),
                const SizedBox(height: 12),
                if (!_repo.loading &&
                    _repo.reportsError == null &&
                    userReports.isEmpty)
                  _buildEmptyReportsState(context, isDark),
                ...userReports.map(
                  (report) => _buildReportItem(context, report, isDark),
                ),
                if (_repo.loadingMore)
                  const Center(child: CircularProgressIndicator()),
                if (_repo.reportsError != null)
                  _notice(_repo.reportsError!, () {
                    if (_repo.reportsRefreshFailed) {
                      _repo.refresh();
                    } else {
                      _repo.loadMore();
                    }
                  }),
                if (_repo.hasMore &&
                    !_repo.loading &&
                    !_repo.loadingMore &&
                    _repo.reportsError == null)
                  TextButton(
                    onPressed: _repo.loadMore,
                    child: const Text('Muat laporan berikutnya'),
                  ),
                const SizedBox(height: 20),
                _buildPrivacyBanner(context, isDark),
              ],
            ],
          ),
        ),
      );
    },
  );

  /// Kartu Hero Profil Mahasiswa
  Widget _buildProfileHeroCard(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppPalette.surface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppPalette.divider(context), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar Profil
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: HomeColors.primaryContainer,
                    width: 2.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: HomeColors.primaryContainer.withValues(
                        alpha: 0.18,
                      ),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipOval(child: _buildAvatar(context)),
              ),
              const SizedBox(width: 16),
              // Nama, Username, Jurusan
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            name,
                            style: HomeTextStyles.headlineSm.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppPalette.textPrimary(context),
                              height: 1.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            username,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: HomeTextStyles.labelMd.copyWith(
                              color: isDark
                                  ? const Color(0xFF60A5FA)
                                  : HomeColors.primaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (jurusan != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '$jurusan 🎓',
                        style: HomeTextStyles.labelSm.copyWith(
                          color: AppPalette.textSecondary(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (fakultas != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        fakultas!,
                        style: HomeTextStyles.bodySm.copyWith(
                          color: AppPalette.textSecondary(context),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Bio
          Text(
            bio,
            style: HomeTextStyles.bodySm.copyWith(
              color: AppPalette.textPrimary(context),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  /// Baris Kartu Statistik Kontribusi Publik (FR-17 & FR-B5)
  Widget _buildContributionStatsRow(
    BuildContext context, {
    required int totalReports,
    required int totalUpvotes,
    required bool isDark,
  }) {
    return Row(
      children: [
        Expanded(
          child: StatMetricCard(
            icon: Icons.campaign_outlined,
            iconBg: const Color(0xFFE0E7FF),
            iconColor: const Color(0xFF4338CA),
            value: '$totalReports',
            label: 'Laporan Publik',
            isDark: isDark,
            valueFontSize: 18,
            labelFontSize: 11,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: StatMetricCard(
            icon: Icons.arrow_upward_rounded,
            iconBg: const Color(0xFFDBEAFE),
            iconColor: const Color(0xFF1D4ED8),
            value: '$totalUpvotes',
            label: 'Upvote Didapat',
            isDark: isDark,
            valueFontSize: 18,
            labelFontSize: 11,
          ),
        ),
      ],
    );
  }

  /// Item Kartu Laporan Publik Mahasiswa
  Widget _buildReportItem(BuildContext context, ReportModel item, bool isDark) {
    final isCondition = item.badgeLabel == 'Kondisi Kampus';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppPalette.surface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.divider(context), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => ReportDetailScreen(report: item),
              ),
            );
            if (mounted) _repo.refresh();
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 72,
                    height: 72,
                    color: isDark
                        ? const Color(0xFF13203A)
                        : const Color(0xFFE2E8F0),
                    child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                        ? _buildAdaptiveImage(item.imageUrl!, isCondition)
                        : Icon(
                            isCondition
                                ? Icons.apartment_rounded
                                : Icons.campaign_rounded,
                            color: HomeColors.primaryContainer,
                            size: 32,
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isCondition
                                  ? (isDark
                                        ? const Color(0xFF332205)
                                        : const Color(0xFFFEF3DC))
                                  : (isDark
                                        ? const Color(0xFF162544)
                                        : const Color(0xFFE5EEFF)),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              item.badgeLabel,
                              style: HomeTextStyles.labelSm.copyWith(
                                color: isCondition
                                    ? const Color(0xFFD97706)
                                    : HomeColors.primaryContainer,
                                fontWeight: FontWeight.w700,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            item.timeAgoDisplay,
                            style: HomeTextStyles.bodySm.copyWith(
                              color: AppPalette.textSecondary(context),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.title ?? item.contentTitle ?? 'Laporan Kampus',
                        style: HomeTextStyles.labelMd.copyWith(
                          color: AppPalette.textPrimary(context),
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            item.metaIcon,
                            size: 13,
                            color: item.metaIconColor,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              item.locationDisplay,
                              style: HomeTextStyles.bodySm.copyWith(
                                color: AppPalette.textSecondary(context),
                                fontSize: 11.5,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Row(
                            children: [
                              Icon(
                                Icons.arrow_upward_rounded,
                                size: 13,
                                color: item.isUpvoted
                                    ? HomeColors.primaryContainer
                                    : AppPalette.textSecondary(context),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${item.upvoteCount}',
                                style: HomeTextStyles.labelSm.copyWith(
                                  color: item.isUpvoted
                                      ? HomeColors.primaryContainer
                                      : AppPalette.textSecondary(context),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Empty State jika mahasiswa belum memiliki laporan terbitan
  Widget _buildEmptyReportsState(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
      decoration: BoxDecoration(
        color: AppPalette.surface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppPalette.divider(context)),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: HomeColors.primaryContainer.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.assignment_outlined,
              size: 28,
              color: HomeColors.primaryContainer,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Belum Ada Laporan Terbitan',
            style: HomeTextStyles.headlineSm.copyWith(
              color: AppPalette.textPrimary(context),
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Mahasiswa ini belum menerbitkan laporan publik fasilitas kampus saat ini.',
            textAlign: TextAlign.center,
            style: HomeTextStyles.bodySm.copyWith(
              color: AppPalette.textSecondary(context),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  /// Banner Penjelasan Privasi Sesuai PRD
  Widget _buildPrivacyBanner(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF13203A) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppPalette.divider(context)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.shield_outlined,
            size: 18,
            color: isDark
                ? const Color(0xFF93C5FD)
                : HomeColors.primaryContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Privasi Mahasiswa Dilindungi',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppPalette.textPrimary(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Data privat seperti nomor telepon, koleksi bookmark, riwayat aktivitas akun, dan edit profil tidak ditampilkan pada tampilan profil publik ini.',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: AppPalette.textSecondary(context),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvatar(BuildContext context) {
    if (avatarUrl != null && avatarUrl!.isNotEmpty) {
      if (avatarUrl!.startsWith('http://') ||
          avatarUrl!.startsWith('https://')) {
        return Image.network(
          avatarUrl!,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildInitialsFallback(context),
        );
      }
      if (avatarUrl!.startsWith('assets/')) {
        return Image.asset(
          avatarUrl!,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildInitialsFallback(context),
        );
      }
    }
    return _buildInitialsFallback(context);
  }

  Widget _buildInitialsFallback(BuildContext context) {
    return Container(
      color: avatarBgColor ?? const Color(0xFFDCE9FF),
      alignment: Alignment.center,
      child: Text(
        _displayInitials,
        style: HomeTextStyles.headlineMd.copyWith(
          fontWeight: FontWeight.w800,
          color: avatarFgColor ?? HomeColors.primaryContainer,
        ),
      ),
    );
  }

  Widget _buildAdaptiveImage(String pathOrUrl, bool isCondition) {
    if (pathOrUrl.startsWith('http://') || pathOrUrl.startsWith('https://')) {
      return Image.network(
        pathOrUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Icon(
          isCondition ? Icons.apartment_rounded : Icons.campaign_rounded,
          color: HomeColors.primaryContainer,
        ),
      );
    }
    if (pathOrUrl.startsWith('assets/')) {
      return Image.asset(
        pathOrUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Icon(
          isCondition ? Icons.apartment_rounded : Icons.campaign_rounded,
          color: HomeColors.primaryContainer,
        ),
      );
    }
    return Icon(
      isCondition ? Icons.apartment_rounded : Icons.campaign_rounded,
      color: HomeColors.primaryContainer,
    );
  }
}
