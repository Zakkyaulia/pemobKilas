import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../database/search_history_dao.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/home_colors.dart';
import '../../widgets/search/search_history_section.dart';
import '../profile/data/campus_users_data.dart';
import '../profile/public_profile_screen.dart';
import 'data/search_history_repository.dart';
import 'models/search_filter_models.dart';
import 'view_models/report_filter_view_model.dart';
import 'view_models/user_search_view_model.dart';
import 'widgets/report_filter_section.dart';
import 'widgets/report_preview_section.dart';
import 'widgets/user_search_section.dart';

export 'models/search_filter_models.dart';

/// Halaman Cari & Filter: memfilter laporan Timeline (FR-B3) dan mencari akun
/// mahasiswa (FR-B4).
///
/// Layar ini hanya mengatur tampilan, pesan, dan navigasi. Logikanya ada di
/// [ReportFilterViewModel] dan [UserSearchViewModel]. Saat ditutup, filter
/// terakhir yang diterapkan dikembalikan ke layar pemanggil sebagai
/// [SearchFilterResult], atau null jika tidak ada yang diterapkan.
class SearchFilterScreen extends StatefulWidget {
  const SearchFilterScreen({super.key, this.initialFilter});

  /// Filter terakhir yang diterapkan; null = nilai bawaan.
  final SearchFilterResult? initialFilter;

  @override
  State<SearchFilterScreen> createState() => _SearchFilterScreenState();
}

class _SearchFilterScreenState extends State<SearchFilterScreen> {
  final SearchHistoryRepository _history = SearchHistoryRepository();
  late final ReportFilterViewModel _reportVm;
  late final UserSearchViewModel _userVm;

  SearchScope _scope = SearchScope.laporan;
  late final TextEditingController _searchController;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _previewKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _reportVm = ReportFilterViewModel(
      history: _history,
      initial: widget.initialFilter,
    );
    _userVm = UserSearchViewModel(history: _history);
    _searchController = TextEditingController(text: widget.initialFilter?.query)
      ..addListener(_onQueryChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _reportVm.dispose();
    _userVm.dispose();
    _history.dispose();
    super.dispose();
  }

  // ── Aksi pengguna ───────────────────────────────────────────────────────

  /// Kata kunci berawalan "@" otomatis berpindah ke pencarian akun.
  void _onQueryChanged() {
    final text = _searchController.text.trim();
    if (text.startsWith('@') && text.length > 1 && !_isUserScope) {
      setState(() => _scope = SearchScope.pengguna);
    }
    if (_isUserScope) _userVm.search(text);
  }

  bool get _isUserScope => _scope == SearchScope.pengguna;

  void _selectScope(SearchScope scope) {
    setState(() => _scope = scope);
    if (_isUserScope) _userVm.search(_searchController.text);
  }

  void _searchFromHistory(SearchHistoryEntry entry) {
    FocusScope.of(context).unfocus();
    // Pencarian akun berjalan otomatis lewat [_onQueryChanged].
    _searchController.value = TextEditingValue(
      text: entry.keyword,
      selection: TextSelection.collapsed(offset: entry.keyword.length),
    );
    if (_isUserScope) {
      _userVm.recordHistory(entry.keyword);
    } else {
      _applyFilter();
    }
  }

  void _openProfile(CampusUserItem user) {
    _userVm.recordHistory();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublicProfileScreen.fromCampusUser(user),
      ),
    );
  }

  Future<void> _applyFilter() async {
    final status = await _reportVm.apply(_searchController.text);
    if (!mounted) return;
    switch (status) {
      case FilterApplyStatus.noCategory:
        _showMessage(
          'Pilih minimal satu kategori untuk menerapkan filter',
          icon: Icons.warning_amber_rounded,
          iconColor: Colors.orangeAccent,
          seconds: 3,
        );
      case FilterApplyStatus.failed:
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Gagal menerapkan filter. Periksa koneksi lalu coba lagi.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
      case FilterApplyStatus.applied:
        _showMessage(
          'Filter diterapkan · ${_reportVm.totalCount} laporan ditemukan',
          icon: Icons.check_circle,
          iconColor: const Color(0xFF10B981),
        );
        _scrollToPreview();
      case FilterApplyStatus.superseded:
        break;
    }
  }

  /// Menggulir ke Pratinjau hasil agar langsung terlihat.
  void _scrollToPreview() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final preview = _previewKey.currentContext;
      if (preview == null) return;
      Scrollable.ensureVisible(
        preview,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  void _handleBack() => Navigator.pop(context, _reportVm.appliedResult);

  void _reset() {
    _searchController.text = '';
    _reportVm.reset();
  }

  void _showMessage(
    String message, {
    IconData? icon,
    Color? iconColor,
    int seconds = 2,
  }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, color: iconColor, size: 20),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  message,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF213145),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
          elevation: 20,
          margin: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          duration: Duration(seconds: seconds),
        ),
      );
  }

  // ── Tampilan ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.of(context).padding;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBack();
      },
      child: Scaffold(
        backgroundColor: AppPalette.canvas(context),
        body: ListenableBuilder(
          listenable: Listenable.merge([_reportVm, _userVm]),
          builder: (context, _) => Column(
            children: [
              _buildHeader(padding.top),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.only(bottom: 120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: AppSpacing.lg),
                      _buildSearchBar(),
                      const SizedBox(height: 14),
                      _buildScopeSelector(),
                      const SizedBox(height: 20),
                      if (_isUserScope) ...[
                        _buildHistory(
                          entries: _userVm.history,
                          onRemoved: _userVm.removeHistory,
                          onCleared: _userVm.clearHistory,
                        ),
                        UserSearchSection(
                          viewModel: _userVm,
                          onUserSelected: _openProfile,
                        ),
                      ] else ...[
                        _buildHistory(
                          entries: _reportVm.history,
                          onRemoved: _reportVm.removeHistory,
                          onCleared: _reportVm.clearHistory,
                        ),
                        ReportFilterSection(viewModel: _reportVm),
                        const SizedBox(height: 24),
                        ReportPreviewSection(
                          key: _previewKey,
                          viewModel: _reportVm,
                          onVoteTooFast: () => _showMessage(
                            'Tunggu sebentar sebelum memberi vote lagi.',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (!_isUserScope) _buildFooter(padding.bottom),
            ],
          ),
        ),
      ),
    );
  }

  /// Riwayat hanya tampil selama kolom pencarian masih kosong.
  Widget _buildHistory({
    required List<SearchHistoryEntry> entries,
    required ValueChanged<SearchHistoryEntry> onRemoved,
    required VoidCallback onCleared,
  }) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _searchController,
      builder: (context, value, _) {
        if (value.text.trim().isNotEmpty || entries.isEmpty) {
          return const SizedBox.shrink();
        }
        return SearchHistorySection(
          entries: entries,
          onSelected: _searchFromHistory,
          onRemoved: onRemoved,
          onCleared: onCleared,
        );
      },
    );
  }

  Widget _buildHeader(double topPadding) {
    return Container(
      color: AppPalette.surface(context),
      child: Column(
        children: [
          SizedBox(height: topPadding),
          SizedBox(
            height: 56,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children: [
                  // Back button
                  GestureDetector(
                    onTap: _handleBack,
                    child: Icon(
                      Icons.arrow_back,
                      color: AppPalette.textPrimary(context),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Title
                  Text(
                    'Cari & Filter',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppPalette.textPrimary(context),
                    ),
                  ),
                  const Spacer(),
                  // Reset button
                  GestureDetector(
                    onTap: _reset,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.refresh_rounded,
                          color: HomeColors.primary,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Reset',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: HomeColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Separator line
          Container(height: 1, color: AppPalette.divider(context)),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    final isDark = AppPalette.isDark(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: AppPalette.surface(context),
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(
            color: isDark ? const Color(0xFF3B82F6) : HomeColors.primary,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            const SizedBox(width: 16),
            // Search icon
            Icon(
              Icons.search,
              color: AppPalette.textSecondary(context),
              size: 20,
            ),
            const SizedBox(width: 10),
            // Text field (transparent to avoid double-box border nesting)
            Expanded(
              child: TextField(
                controller: _searchController,
                textAlignVertical: TextAlignVertical.center,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) {
                  if (_scope == SearchScope.laporan) {
                    _applyFilter();
                  }
                },
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: AppPalette.textPrimary(context),
                ),
                decoration: InputDecoration(
                  hintText: _scope == SearchScope.pengguna
                      ? 'Cari @username atau nama mahasiswa...'
                      : 'Cari laporan kampus...',
                  hintStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: AppPalette.textSecondary(context),
                  ),
                  filled: false,
                  fillColor: Colors.transparent,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            // Dynamic clear button: only shown when user types text
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _searchController,
              builder: (context, value, _) {
                if (value.text.isEmpty) {
                  return const SizedBox(width: 16);
                }
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () {
                      _searchController.clear();
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppPalette.surfaceSubtle(context)
                            : HomeColors.bgBlue100,
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.close_rounded,
                          color: HomeColors.primary,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScopeSelector() {
    final isDark = AppPalette.isDark(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: isDark
              ? AppPalette.surfaceSubtle(context)
              : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(AppRadius.full),
          border: Border.all(color: AppPalette.divider(context)),
        ),
        child: Row(
          children: [
            _buildScopeButton(
              title: 'Laporan Kampus',
              icon: Icons.newspaper_rounded,
              scope: SearchScope.laporan,
              isDark: isDark,
            ),
            _buildScopeButton(
              title: 'Mahasiswa / Akun',
              icon: Icons.person_search_rounded,
              scope: SearchScope.pengguna,
              isDark: isDark,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScopeButton({
    required String title,
    required IconData icon,
    required SearchScope scope,
    required bool isDark,
  }) {
    final isSelected = _scope == scope;

    return Expanded(
      child: GestureDetector(
        onTap: () => _selectScope(scope),
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark ? const Color(0xFF1D4ED8) : HomeColors.primary)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.full),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: HomeColors.primary.withValues(alpha: 0.25),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: isSelected
                    ? Colors.white
                    : AppPalette.textSecondary(context),
              ),
              const SizedBox(width: 6),
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : AppPalette.textSecondary(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(double bottomPadding) {
    return Container(
      color: AppPalette.surface(context),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Accent line / divider
          Container(height: 1, color: AppPalette.divider(context)),
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              12,
              AppSpacing.lg,
              12 + bottomPadding,
            ),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _reportVm.isApplying ? null : _applyFilter,
                style: ElevatedButton.styleFrom(
                  backgroundColor: HomeColors.primary,
                  foregroundColor: HomeColors.onPrimary,
                  padding: EdgeInsets.zero,
                  alignment: Alignment.center,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.medium),
                  ),
                  elevation: 0,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.filter_list,
                      size: 18,
                      color: HomeColors.onPrimary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Terapkan filter',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: HomeColors.onPrimary,
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
