import 'dart:developer' as developer;

import 'package:flutter/foundation.dart' show kDebugMode, visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../config/app_config.dart';
import '../screens/home/models/report_model.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/home_colors.dart';
import '../theme/home_text_styles.dart';
import 'app_snackbar.dart';

typedef ShareExecutor = Future<void> Function({
  required String text,
  String? subject,
  Rect? sharePositionOrigin,
});

/// Helper terpusat untuk membagikan tautan laporan KILAS (FR-A4 / FR-07).
///
/// Menyediakan:
/// - Pembentukan URL & ringkasan teks laporan (`<shareBaseUrl>/p/<id>`)
/// - Bottom sheet dengan pilihan **Bagikan ke Aplikasi Lain** (`share_plus`)
///   dan **Salin Tautan** (`Clipboard`).
abstract final class ReportShareHelper {
  static ShareExecutor _shareExecutor = _defaultShareExecutor;

  @visibleForTesting
  static void setShareExecutorForTesting(ShareExecutor? executor) {
    _shareExecutor = executor ?? _defaultShareExecutor;
  }

  static Future<void> _defaultShareExecutor({
    required String text,
    String? subject,
    Rect? sharePositionOrigin,
  }) async {
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: subject,
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
  }

  /// Tautan publik unik untuk satu laporan.
  static String buildReportUrl(String reportId) =>
      '${AppConfig.shareBaseUrl}/p/${reportId.trim()}';

  /// Menyusun teks lengkap untuk dibagikan ke aplikasi perpesanan lain.
  static String buildShareText(ReportModel report) {
    final url = buildReportUrl(report.id);
    final rawTitle = (report.title ?? report.contentTitle ?? '').trim();
    final title = rawTitle.isNotEmpty ? rawTitle : 'Laporan Kampus KILAS';
    final category = report.badgeLabel.trim();
    final location = report.locationDisplay.trim();

    final lines = <String>[
      if (category.isNotEmpty) '[$category] $title' else title,
      if (location.isNotEmpty) 'Lokasi: $location',
      '',
      'Lihat detail laporan di KILAS:',
      url,
    ];
    return lines.join('\n');
  }

  /// Menyalin tautan laporan ke clipboard dan menampilkan feedback SnackBar.
  static Future<void> copyLink(
    BuildContext context,
    ReportModel report,
  ) async {
    await Clipboard.setData(ClipboardData(text: buildReportUrl(report.id)));
    if (!context.mounted) return;
    AppSnackbar.showSuccess(context, 'Tautan laporan disalin ke clipboard');
  }

  /// Membuka native share sheet untuk membagikan tautan & ringkasan laporan.
  /// Jika platform tidak mendukung share sheet, otomatis fallback menyalin tautan.
  static Future<void> shareViaSystemSheet(
    BuildContext context,
    ReportModel report,
  ) async {
    Rect? origin;
    // Dari Beranda, context milik sliver sehingga bukan RenderBox: jangan di-cast.
    final box = context.findRenderObject();
    if (box is RenderBox && box.hasSize) {
      origin = box.localToGlobal(Offset.zero) & box.size;
    }

    try {
      await _shareExecutor(
        text: buildShareText(report),
        subject: report.title ?? report.contentTitle ?? 'Laporan KILAS',
        sharePositionOrigin: origin,
      );
    } catch (e) {
      if (kDebugMode) {
        developer.log(
          'Gagal membuka share sheet, fallback salin tautan',
          name: 'kilas.share',
          error: e,
        );
      }
      if (!context.mounted) return;
      await copyLink(context, report);
    }
  }

  /// Menampilkan bottom sheet pilihan berbagi tautan laporan.
  static Future<void> showShareSheet(
    BuildContext context,
    ReportModel report,
  ) async {
    final url = buildReportUrl(report.id);
    final title =
        (report.title ?? report.contentTitle ?? 'Laporan Kampus').trim();

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppPalette.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppPalette.divider(sheetContext),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Bagikan Laporan',
                  style: HomeTextStyles.headlineSm.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppPalette.textPrimary(sheetContext),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: HomeTextStyles.bodySm.copyWith(
                    color: AppPalette.textSecondary(sheetContext),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppPalette.surfaceSubtle(sheetContext),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppPalette.divider(sheetContext),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.link_rounded,
                        size: 18,
                        color: HomeColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          url,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: HomeTextStyles.bodySm.copyWith(
                            color: AppPalette.textPrimary(sheetContext),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: HomeColors.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.share_rounded,
                      color: HomeColors.primary,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    'Bagikan ke Aplikasi Lain',
                    style: HomeTextStyles.labelLg.copyWith(
                      color: AppPalette.textPrimary(sheetContext),
                    ),
                  ),
                  subtitle: Text(
                    'WhatsApp, Telegram, atau aplikasi lain',
                    style: HomeTextStyles.bodySm.copyWith(
                      color: AppPalette.textSecondary(sheetContext),
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    if (!context.mounted) return;
                    await shareViaSystemSheet(context, report);
                  },
                ),
                Divider(height: 1, color: AppPalette.divider(sheetContext)),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: HomeColors.statusResolved.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.copy_rounded,
                      color: HomeColors.statusResolved,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    'Salin Tautan',
                    style: HomeTextStyles.labelLg.copyWith(
                      color: AppPalette.textPrimary(sheetContext),
                    ),
                  ),
                  subtitle: Text(
                    'Salin tautan laporan ke clipboard',
                    style: HomeTextStyles.bodySm.copyWith(
                      color: AppPalette.textSecondary(sheetContext),
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    if (!context.mounted) return;
                    await copyLink(context, report);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
