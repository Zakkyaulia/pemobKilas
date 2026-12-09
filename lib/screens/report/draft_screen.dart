import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_palette.dart';
import '../../theme/app_spacing.dart';
import '../../theme/home_colors.dart';
import '../../theme/home_shadows.dart';
import '../../theme/home_text_styles.dart';
import '../../utils/time_utils.dart';
import 'create_report_screen.dart';
import 'data/draft_repository.dart';
import 'data/draft_sync_service.dart';
import 'models/draft_model.dart';

/// Konstanta styling header konsisten dengan HomeScreen & NotificationScreen.
const double _kBarHeight = 64;
const double _kBlurSigma = 24;

/// Halaman Draft Laporan KILAS UNAND (FR-C2, FR-C3, FR-C4).
///
/// Menampilkan daftar seluruh draf laporan lokal milik user aktif:
/// - Mengunggah satu draft secara manual ("Unggah Sekarang") atau seluruh antrean ("Unggah Semua")
/// - Membuka mode edit draft ([CreateReportScreen] dengan `initialDraft`)
/// - Menghapus draft satuan atau seluruh draft dengan konfirmasi
/// - Mencegah penghapusan atau pengubahan saat draft sedang berstatus `Mengunggah`
class DraftScreen extends StatefulWidget {
  const DraftScreen({super.key});

  @override
  State<DraftScreen> createState() => _DraftScreenState();
}

class _DraftScreenState extends State<DraftScreen> {
  bool _isUploadingAll = false;

  @override
  void initState() {
    super.initState();
    DraftRepository.instance.init();
  }

  void _openDraft(BuildContext context, DraftModel draft) {
    if (draft.status == DraftStatus.mengunggah) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CreateReportScreen(initialDraft: draft),
      ),
    );
  }

  Future<void> _uploadSingle(BuildContext context, DraftModel draft) async {
    final result = await DraftSyncService.instance.uploadSingleDraft(draft.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            result.message,
            style: HomeTextStyles.labelMd.copyWith(color: Colors.white),
          ),
          backgroundColor:
              result.success ? const Color(0xFF10B981) : const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(AppSpacing.lg),
        ),
      );
  }

  Future<void> _uploadAll(BuildContext context) async {
    if (_isUploadingAll) return;
    setState(() => _isUploadingAll = true);
    final res =
        await DraftSyncService.instance.syncPendingDrafts(includeFailed: true);
    if (!mounted) return;
    setState(() => _isUploadingAll = false);

    final String msg;
    final Color bg;
    if (res.uploaded > 0 && res.failed == 0) {
      msg = '${res.uploaded} draft berhasil diunggah ke server.';
      bg = const Color(0xFF10B981);
    } else if (res.uploaded > 0 && res.failed > 0) {
      msg = '${res.uploaded} berhasil, ${res.failed} gagal diunggah.';
      bg = const Color(0xFFF59E0B);
    } else if (res.failed > 0) {
      msg = '${res.failed} draft gagal diunggah. Periksa keterangan error pada kartu.';
      bg = const Color(0xFFEF4444);
    } else {
      msg = 'Tidak ada draft yang siap diunggah atau perangkat sedang offline.';
      bg = const Color(0xFF334155);
    }

    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            msg,
            style: HomeTextStyles.labelMd.copyWith(color: Colors.white),
          ),
          backgroundColor: bg,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          margin: const EdgeInsets.all(AppSpacing.lg),
        ),
      );
  }

  void _confirmDeleteSingle(BuildContext context, DraftModel draft) {
    if (draft.status == DraftStatus.mengunggah) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Draft sedang diunggah dan tidak dapat dihapus sekarang.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppPalette.surface(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Hapus draft laporan ini?',
          style: HomeTextStyles.headlineSm.copyWith(
            fontWeight: FontWeight.w700,
            color: AppPalette.textPrimary(context),
          ),
        ),
        content: Text(
          'Draft "${draft.displayTitle}" beserta media lokalnya akan dihapus permanen dari perangkat.',
          style: HomeTextStyles.bodyMd.copyWith(
            color: AppPalette.textSecondary(context),
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Batal',
              style: HomeTextStyles.labelMd.copyWith(
                color: AppPalette.textSecondary(context),
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final deleted =
                  await DraftRepository.instance.deleteDraft(draft.id);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    deleted
                        ? 'Draft berhasil dihapus.'
                        : 'Draft sedang mengunggah dan tidak dapat dihapus.',
                    style: HomeTextStyles.labelMd.copyWith(color: Colors.white),
                  ),
                  backgroundColor: const Color(0xFFEF4444),
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  margin: const EdgeInsets.all(AppSpacing.lg),
                ),
              );
            },
            child: Text(
              'Hapus',
              style: HomeTextStyles.labelMd.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmClearAll(BuildContext context) {
    if (DraftRepository.instance.hasUploading) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Tunggu hingga proses unggah selesai sebelum menghapus semua draft.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final count = DraftRepository.instance.draftCount;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppPalette.surface(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Hapus semua $count draft laporan?',
          style: HomeTextStyles.headlineSm.copyWith(
            fontWeight: FontWeight.w700,
            color: AppPalette.textPrimary(context),
          ),
        ),
        content: Text(
          'Semua draft laporan beserta salinan media lokal akan dihapus permanen. Tindakan ini tidak dapat dibatalkan.',
          style: HomeTextStyles.bodyMd.copyWith(
            color: AppPalette.textSecondary(context),
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Batal',
              style: HomeTextStyles.labelMd.copyWith(
                color: AppPalette.textSecondary(context),
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await DraftRepository.instance.clearAll();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Semua draft berhasil dihapus.',
                    style: HomeTextStyles.labelMd.copyWith(color: Colors.white),
                  ),
                  backgroundColor: const Color(0xFFEF4444),
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                  margin: const EdgeInsets.all(AppSpacing.lg),
                ),
              );
            },
            child: Text(
              'Hapus Semua',
              style: HomeTextStyles.labelMd.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final headerHeight = topPadding + _kBarHeight;

    return Scaffold(
      backgroundColor: AppPalette.canvas(context),
      body: Stack(
        children: [
          ListenableBuilder(
            listenable: DraftRepository.instance,
            builder: (context, _) {
              final drafts = DraftRepository.instance.drafts;

              if (drafts.isEmpty) {
                return _DraftEmptyView(
                  headerHeight: headerHeight,
                  bottomPadding: bottomPadding,
                );
              }

              final uploadableCount = drafts
                  .where((d) => d.status != DraftStatus.mengunggah)
                  .length;

              return ListView.separated(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.only(
                  top: headerHeight + AppSpacing.md,
                  bottom: bottomPadding + AppSpacing.xxl,
                  left: AppSpacing.lg,
                  right: AppSpacing.lg,
                ),
                itemCount: drafts.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return _InfoAndSyncBanner(
                      draftCount: drafts.length,
                      uploadableCount: uploadableCount,
                      isUploadingAll: _isUploadingAll,
                      onUploadAll: () => _uploadAll(context),
                    );
                  }
                  final draft = drafts[index - 1];
                  return _DraftCard(
                    draft: draft,
                    onTap: () => _openDraft(context, draft),
                    onUploadNow: () => _uploadSingle(context, draft),
                    onDelete: () => _confirmDeleteSingle(context, draft),
                  );
                },
              );
            },
          ),

          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _DraftAppBar(
              onClearAll: () => _confirmClearAll(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// Header frosted glass dengan judul, count, dan tombol Hapus Semua.
class _DraftAppBar extends StatelessWidget {
  const _DraftAppBar({required this.onClearAll});

  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: _kBlurSigma, sigmaY: _kBlurSigma),
        child: Container(
          padding: EdgeInsets.only(top: topPadding),
          decoration: BoxDecoration(
            color: AppPalette.glassBackground(context),
            boxShadow: HomeShadows.headerGlass,
            border: Border(
              bottom: BorderSide(color: AppPalette.divider(context)),
            ),
          ),
          child: SizedBox(
            height: _kBarHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      color: AppPalette.textPrimary(context),
                      size: 24,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Draft Laporan',
                          style: HomeTextStyles.headlineSm.copyWith(
                            color: AppPalette.textPrimary(context),
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 2),
                        ListenableBuilder(
                          listenable: DraftRepository.instance,
                          builder: (context, _) {
                            final count = DraftRepository.instance.draftCount;
                            return Text(
                              count == 0
                                  ? 'Tidak ada draft'
                                  : '$count draft tersimpan',
                              style: HomeTextStyles.bodySm.copyWith(
                                color: AppPalette.textSecondary(context),
                                height: 1.0,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  ListenableBuilder(
                    listenable: DraftRepository.instance,
                    builder: (context, _) {
                      if (!DraftRepository.instance.hasDrafts) {
                        return const SizedBox.shrink();
                      }
                      final uploading = DraftRepository.instance.hasUploading;
                      return TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFEF4444),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                        ),
                        onPressed: uploading ? null : onClearAll,
                        icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                        label: Text(
                          'Hapus Semua',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Banner informatif + tombol Unggah Semua.
class _InfoAndSyncBanner extends StatelessWidget {
  const _InfoAndSyncBanner({
    required this.draftCount,
    required this.uploadableCount,
    required this.isUploadingAll,
    required this.onUploadAll,
  });

  final int draftCount;
  final int uploadableCount;
  final bool isUploadingAll;
  final VoidCallback onUploadAll;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: HomeColors.primaryContainer.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: HomeColors.primaryContainer.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.cloud_sync_rounded,
                size: 20,
                color: HomeColors.primaryContainer,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Draft tersimpan offline beserta koordinat GPS dan media lokal. Draft berstatus Menunggu akan otomatis terunggah saat perangkat online.',
                  style: HomeTextStyles.bodySm.copyWith(
                    color: AppPalette.textPrimary(context),
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          if (uploadableCount > 0) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: HomeColors.primaryContainer,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: isUploadingAll ? null : onUploadAll,
                icon: isUploadingAll
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.cloud_upload_rounded, size: 18),
                label: Text(
                  isUploadingAll
                      ? 'Mengunggah Antrean...'
                      : 'Unggah Semua ($uploadableCount)',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Kartu tampilan per item draft.
class _DraftCard extends StatelessWidget {
  const _DraftCard({
    required this.draft,
    required this.onTap,
    required this.onUploadNow,
    required this.onDelete,
  });

  final DraftModel draft;
  final VoidCallback onTap;
  final VoidCallback onUploadNow;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final isCondition = draft.selectedCategory == 'Kondisi Kampus';
    final isUploading = draft.status == DraftStatus.mengunggah;

    final badgeBg =
        isCondition ? const Color(0xFFFEF3DC) : const Color(0xFFE5EEFF);
    final badgeTextColor =
        isCondition ? const Color(0xFFB45309) : const Color(0xFF1D4ED8);
    final badgeBorderColor =
        isCondition ? const Color(0xFFFDE68A) : const Color(0xFFBFDBFE);

    final timeAgo = TimeUtils.formatTimeAgo(draft.updatedAt, isShort: false);

    return InkWell(
      onTap: isUploading ? null : onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppPalette.surface(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppPalette.divider(context)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Baris atas: Kategori & Waktu Terakhir Diedit
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: badgeBorderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isCondition
                            ? Icons.warning_amber_rounded
                            : Icons.info_outline_rounded,
                        size: 13,
                        color: badgeTextColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        draft.selectedCategory,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: badgeTextColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Icon(
                  Icons.schedule_rounded,
                  size: 14,
                  color: AppPalette.textSecondary(context),
                ),
                const SizedBox(width: 4),
                Text(
                  timeAgo,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: AppPalette.textSecondary(context),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Text(
              draft.displayTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: HomeTextStyles.headlineSm.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: draft.title != null && draft.title!.trim().isNotEmpty
                    ? AppPalette.textPrimary(context)
                    : AppPalette.textSecondary(context),
                fontStyle: draft.title == null || draft.title!.trim().isEmpty
                    ? FontStyle.italic
                    : FontStyle.normal,
              ),
            ),

            const SizedBox(height: 6),

            Text(
              draft.displayDescription,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: HomeTextStyles.bodySm.copyWith(
                color: AppPalette.textSecondary(context),
                height: 1.4,
              ),
            ),

            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _StatusChip(status: draft.status),
                if (draft.hasMedia)
                  _MediaChip(
                    summary: draft.mediaSummary,
                    hasVideo: draft.videoCount > 0,
                  ),
                if (draft.locationName != null &&
                    draft.locationName!.isNotEmpty)
                  _LocationChip(locationName: draft.locationName!),
              ],
            ),

            if (draft.status == DraftStatus.gagal &&
                draft.errorMessage != null) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 14,
                    color: Color(0xFFEF4444),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      draft.errorMessage!,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        color: const Color(0xFFEF4444),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 12),
            const Divider(height: 1, thickness: 1),
            const SizedBox(height: 10),

            if (isUploading)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: HomeColors.primaryContainer,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Sedang mengunggah ke server...',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: HomeColors.primaryContainer,
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  // Tombol Unggah Sekarang (FR-C2)
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: HomeColors.primaryContainer,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: onUploadNow,
                      icon: const Icon(Icons.cloud_upload_rounded, size: 17),
                      label: Text(
                        'Unggah Sekarang',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  // Tombol Edit Draft (FR-C3)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppPalette.textPrimary(context),
                      side: BorderSide(color: AppPalette.divider(context)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: onTap,
                    icon: const Icon(Icons.edit_note_rounded, size: 18),
                    label: Text(
                      'Edit',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  // Tombol Hapus Draft (FR-C4)
                  IconButton(
                    style: IconButton.styleFrom(
                      backgroundColor:
                          const Color(0xFFEF4444).withValues(alpha: 0.08),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      padding: const EdgeInsets.all(10),
                    ),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Color(0xFFEF4444),
                      size: 20,
                    ),
                    tooltip: 'Hapus Draft',
                    onPressed: onDelete,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Chip status unggah draft: Menunggu / Mengunggah / Gagal.
class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final DraftStatus status;

  @override
  Widget build(BuildContext context) {
    final (Color color, IconData icon) = switch (status) {
      DraftStatus.menunggu => (
          const Color(0xFFF59E0B),
          Icons.schedule_send_rounded,
        ),
      DraftStatus.mengunggah => (
          HomeColors.primaryContainer,
          Icons.cloud_upload_outlined,
        ),
      DraftStatus.gagal => (const Color(0xFFEF4444), Icons.cloud_off_rounded),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            status.label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Chip indikator media terlampir pada draft.
class _MediaChip extends StatelessWidget {
  const _MediaChip({
    required this.summary,
    required this.hasVideo,
  });

  final String summary;
  final bool hasVideo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppPalette.surfaceSubtle(context),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppPalette.divider(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            hasVideo ? Icons.perm_media_rounded : Icons.image_rounded,
            size: 14,
            color: HomeColors.primaryContainer,
          ),
          const SizedBox(width: 4),
          Text(
            '$summary Terlampir',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppPalette.textPrimary(context),
            ),
          ),
        ],
      ),
    );
  }
}

/// Chip indikator lokasi GPS tersimpan pada draft.
class _LocationChip extends StatelessWidget {
  const _LocationChip({required this.locationName});

  final String locationName;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppPalette.surfaceSubtle(context),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppPalette.divider(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.location_on_outlined,
            size: 14,
            color: Color(0xFF10B981),
          ),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              locationName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppPalette.textSecondary(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tampilan jika tidak ada draft yang tersimpan (Empty State).
class _DraftEmptyView extends StatelessWidget {
  const _DraftEmptyView({
    required this.headerHeight,
    required this.bottomPadding,
  });

  final double headerHeight;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.only(
          top: headerHeight + AppSpacing.xl,
          bottom: bottomPadding + AppSpacing.xl,
          left: AppSpacing.xxl,
          right: AppSpacing.xxl,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: HomeColors.primaryContainer.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.drafts_outlined,
                size: 40,
                color: HomeColors.primaryContainer,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Belum Ada Draft Tersimpan',
              textAlign: TextAlign.center,
              style: HomeTextStyles.headlineSm.copyWith(
                fontWeight: FontWeight.w700,
                color: AppPalette.textPrimary(context),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Laporan yang Anda simpan saat menulis atau saat offline akan muncul di sini dan otomatis terunggah saat koneksi kembali pulih.',
              textAlign: TextAlign.center,
              style: HomeTextStyles.bodyMd.copyWith(
                color: AppPalette.textSecondary(context),
                height: 1.5,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: HomeColors.primaryContainer,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const CreateReportScreen()),
                );
              },
              icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
              label: Text(
                'Mulai Buat Laporan',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
