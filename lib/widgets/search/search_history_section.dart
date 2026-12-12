import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../database/search_history_dao.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_spacing.dart';
import '../../theme/home_colors.dart';

/// Riwayat pencarian terakhir: ketuk untuk mencari lagi, × untuk menghapus.
class SearchHistorySection extends StatelessWidget {
  const SearchHistorySection({
    super.key,
    required this.entries,
    required this.onSelected,
    required this.onRemoved,
    required this.onCleared,
  });

  final List<SearchHistoryEntry> entries;
  final ValueChanged<SearchHistoryEntry> onSelected;
  final ValueChanged<SearchHistoryEntry> onRemoved;
  final VoidCallback onCleared;

  @override
  Widget build(BuildContext context) {
    final secondary = AppPalette.textSecondary(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'RIWAYAT PENCARIAN',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: secondary,
                  ),
                ),
              ),
              TextButton(
                onPressed: onCleared,
                child: Text(
                  'Hapus semua',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: HomeColors.primary,
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final entry in entries)
                InputChip(
                  key: ValueKey(entry.id),
                  avatar: Icon(Icons.history_rounded, color: secondary),
                  label: Text(
                    entry.keyword,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  labelStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: AppPalette.textPrimary(context),
                  ),
                  backgroundColor: AppPalette.surface(context),
                  side: BorderSide(color: AppPalette.divider(context)),
                  shape: const StadiumBorder(),
                  onPressed: () => onSelected(entry),
                  onDeleted: () => onRemoved(entry),
                  deleteIcon: const Icon(Icons.close_rounded, size: 16),
                  deleteIconColor: secondary,
                  deleteButtonTooltipMessage: 'Hapus dari riwayat',
                ),
            ],
          ),
        ],
      ),
    );
  }
}
