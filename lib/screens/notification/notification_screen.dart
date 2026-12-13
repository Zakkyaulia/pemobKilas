import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../routes/app_routes.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_spacing.dart';
import '../../theme/home_colors.dart';
import '../../theme/home_shadows.dart';
import '../../theme/home_text_styles.dart';
import '../../utils/time_utils.dart';
import '../profile/data/user_profile_repository.dart';
import 'data/notification_repository.dart';
import 'models/notification_model.dart';

/// Header bar height konsisten dengan layar lain (64px).
const double _kBarHeight = 64.0;

/// Blur sigma backdrop glass, identik dengan HomeAppBar.
const double _kBlurSigma = 24.0;

/// Halaman Pusat Notifikasi KILAS (FR-C1).
///
/// Menampilkan daftar riwayat notifikasi pengguna dari backend REST API:
/// - Badge jumlah notifikasi belum dibaca di header & navigasi
/// - Saklar "Pengingat Harian (Belum Melapor Hari Ini)" tersinkron ke backend
/// - Filter: Semua, Upvote / Milestone, dan Pengingat
/// - Tandai satu atau semua dibaca + navigasi ke detail laporan
/// - Hapus satu notifikasi (swipe atau tombol hapus) & hapus semua dengan konfirmasi
class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  /// Filter yang sedang aktif. Null berarti tampilkan semua.
  NotifType? _activeFilter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      NotificationRepository.instance.fetchNotificationsFromBackend();
    });
  }

  List<NotificationItem> _filteredItems(List<NotificationItem> all) {
    if (_activeFilter == null) return all;
    return all.where((n) => n.type == _activeFilter).toList();
  }

  /// Grouping: hari ini / kemarin / lebih lama.
  Map<String, List<NotificationItem>> _groupItems(List<NotificationItem> items) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    final result = <String, List<NotificationItem>>{
      'Hari Ini': [],
      'Kemarin': [],
      'Lebih Lama': [],
    };

    for (final item in items) {
      final localTime = item.timestamp.toLocal();
      final d = DateTime(localTime.year, localTime.month, localTime.day);
      if (d == today) {
        result['Hari Ini']!.add(item);
      } else if (d == yesterday) {
        result['Kemarin']!.add(item);
      } else {
        result['Lebih Lama']!.add(item);
      }
    }

    result.removeWhere((_, v) => v.isEmpty);
    return result;
  }

  Future<void> _onRefresh() async {
    await Future.wait([
      NotificationRepository.instance.fetchNotificationsFromBackend(),
      UserProfileRepository.instance.fetchProfileFromBackend(),
    ]);
  }

  Future<void> _handleNotifTap(NotificationItem item) async {
    unawaited(NotificationRepository.instance.markAsRead(item.id));
    if (!mounted) return;
    if (item.type == NotifType.pengingat) {
      await Navigator.of(context).pushNamed(AppRoutes.createReport);
      return;
    }
    if (item.reportId != null && item.reportId!.isNotEmpty) {
      await Navigator.of(context).pushNamed(
        AppRoutes.detail,
        arguments: item.reportId,
      );
    }
  }

  Future<void> _handleToggleReminder(bool value) async {
    final ok = await UserProfileRepository.instance.togglePengingatHarian(value);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? (value
                    ? 'Pengingat harian diaktifkan.'
                    : 'Pengingat harian dinonaktifkan.')
                : 'Gagal menyimpan pengaturan pengingat ke server.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _showClearConfirm() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _ClearAllSheet(
        onConfirm: () {
          NotificationRepository.instance.clearAll();
          Navigator.pop(context);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final headerHeight = topPadding + _kBarHeight;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: AppPalette.canvas(context),
      body: Stack(
        children: [
          // ── Konten scroll ───────────────────────────────────────────
          ListenableBuilder(
            listenable: Listenable.merge([
              NotificationRepository.instance,
              UserProfileRepository.instance,
            ]),
            builder: (context, _) {
              final repo = NotificationRepository.instance;
              final filtered = _filteredItems(repo.items);
              final grouped = _groupItems(filtered);
              final reminderEnabled =
                  UserProfileRepository.instance.profile.pengingatAktif;

              return RefreshIndicator(
                edgeOffset: headerHeight,
                color: HomeColors.primaryContainer,
                onRefresh: _onRefresh,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  slivers: [
                    // Spacer untuk header
                    SliverToBoxAdapter(
                      child: SizedBox(height: headerHeight + AppSpacing.md),
                    ),

                    // Saklar Pengingat Harian (FR-C1)
                    SliverToBoxAdapter(
                      child: _DailyReminderCard(
                        enabled: reminderEnabled,
                        onChanged: _handleToggleReminder,
                      ),
                    ),

                    const SliverToBoxAdapter(
                      child: SizedBox(height: AppSpacing.md),
                    ),

                    // Filter chips
                    SliverToBoxAdapter(
                      child: _FilterChips(
                        activeFilter: _activeFilter,
                        onFilterChanged: (f) => setState(() => _activeFilter = f),
                      ),
                    ),

                    const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.sm)),

                    // Loading indikator saat daftar masih kosong
                    if (repo.isLoading && repo.items.isEmpty)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (filtered.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: _EmptyState(
                          isFiltered: _activeFilter != null,
                          errorMessage: repo.errorMessage,
                        ),
                      )
                    else ...[
                      for (final entry in grouped.entries) ...[
                        SliverToBoxAdapter(
                          child: _GroupHeader(label: entry.key),
                        ),
                        SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, i) {
                              final item = entry.value[i];
                              return _DismissibleNotifTile(
                                item: item,
                                onDismissed: () =>
                                    NotificationRepository.instance.remove(item.id),
                                onDeletePressed: () =>
                                    NotificationRepository.instance.remove(item.id),
                                onTap: () => _handleNotifTap(item),
                              );
                            },
                            childCount: entry.value.length,
                          ),
                        ),
                      ],
                      SliverToBoxAdapter(
                        child: SizedBox(height: bottomPadding + 96),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),

          // ── Frosted glass header ─────────────────────────────────────
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: _NotifAppBar(
              onClearAll: _showClearConfirm,
            ),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Saklar Pengingat Harian
// ════════════════════════════════════════════════════════════════════════════

class _DailyReminderCard extends StatelessWidget {
  const _DailyReminderCard({
    required this.enabled,
    required this.onChanged,
  });

  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppPalette.surface(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppPalette.divider(context)),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.alarm_rounded,
                color: Color(0xFFF59E0B),
                size: 20,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pengingat Harian (Belum Melapor Hari Ini)',
                    style: HomeTextStyles.labelMd.copyWith(
                      color: AppPalette.textPrimary(context),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Terima pengingat harian pukul 16:00 WIB jika belum melapor',
                    style: HomeTextStyles.bodySm.copyWith(
                      color: AppPalette.textSecondary(context),
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            Switch.adaptive(
              value: enabled,
              activeTrackColor: HomeColors.primaryContainer,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// App Bar
// ════════════════════════════════════════════════════════════════════════════

class _NotifAppBar extends StatelessWidget {
  const _NotifAppBar({required this.onClearAll});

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
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children: [
                  // Ikon notif dengan badge angka unread
                  ListenableBuilder(
                    listenable: NotificationRepository.instance,
                    builder: (context, _) {
                      final unread = NotificationRepository.instance.unreadCount;
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: HomeColors.primaryContainer
                                  .withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.notifications_rounded,
                              size: 20,
                              color: HomeColors.primaryContainer,
                            ),
                          ),
                          if (unread > 0)
                            Positioned(
                              top: -2,
                              right: -4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: HomeColors.statusFacility,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppPalette.surface(context),
                                    width: 1.5,
                                  ),
                                ),
                                child: Text(
                                  unread > 99 ? '99+' : '$unread',
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(width: AppSpacing.md),
                  // Title + subtitle
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Notifikasi',
                          style: HomeTextStyles.headlineSm.copyWith(
                            color: AppPalette.textPrimary(context),
                            height: 1.0,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        ListenableBuilder(
                          listenable: NotificationRepository.instance,
                          builder: (context, _) {
                            final count =
                                NotificationRepository.instance.unreadCount;
                            return Text(
                              count > 0
                                  ? '$count notifikasi belum dibaca'
                                  : 'Semua sudah dibaca',
                              style: HomeTextStyles.labelSm.copyWith(
                                color: count > 0
                                    ? HomeColors.primaryContainer
                                    : AppPalette.textSecondary(context),
                                height: 1.0,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  // Aksi: tandai semua dibaca
                  ListenableBuilder(
                    listenable: NotificationRepository.instance,
                    builder: (context, _) {
                      final hasUnread = NotificationRepository.instance.hasUnread;
                      if (!hasUnread) return const SizedBox.shrink();
                      return IconButton(
                        onPressed: NotificationRepository.instance.markAllAsRead,
                        tooltip: 'Tandai Semua Dibaca',
                        icon: const Icon(
                          Icons.done_all_rounded,
                          size: 22,
                          color: HomeColors.primaryContainer,
                        ),
                      );
                    },
                  ),
                  // Aksi: hapus semua
                  ListenableBuilder(
                    listenable: NotificationRepository.instance,
                    builder: (context, _) {
                      if (NotificationRepository.instance.items.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return IconButton(
                        onPressed: onClearAll,
                        tooltip: 'Hapus semua notifikasi',
                        icon: Icon(
                          Icons.delete_sweep_rounded,
                          size: 22,
                          color: AppPalette.textSecondary(context),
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

// ════════════════════════════════════════════════════════════════════════════
// Filter Chips
// ════════════════════════════════════════════════════════════════════════════

class _FilterChips extends StatelessWidget {
  const _FilterChips({
    required this.activeFilter,
    required this.onFilterChanged,
  });

  final NotifType? activeFilter;
  final void Function(NotifType?) onFilterChanged;

  static const _filters = [
    (null, 'Semua', Icons.apps_rounded),
    (NotifType.upvote, 'Upvote / Milestone', Icons.arrow_upward_rounded),
    (NotifType.pengingat, 'Pengingat', Icons.alarm_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        itemCount: _filters.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, i) {
          final (type, label, icon) = _filters[i];
          final isActive = activeFilter == type;
          return GestureDetector(
            onTap: () => onFilterChanged(type),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeInOut,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isActive
                    ? HomeColors.primaryContainer
                    : AppPalette.surface(context),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isActive
                      ? HomeColors.primaryContainer
                      : AppPalette.divider(context),
                ),
                boxShadow: isActive ? HomeShadows.sm : [],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 14,
                    color: isActive
                        ? HomeColors.onPrimary
                        : AppPalette.textSecondary(context),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: HomeTextStyles.labelMd.copyWith(
                      color: isActive
                          ? HomeColors.onPrimary
                          : AppPalette.textSecondary(context),
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Group Header
// ════════════════════════════════════════════════════════════════════════════

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          Text(
            label.toUpperCase(),
            style: HomeTextStyles.labelSm.copyWith(
              color: AppPalette.textSecondary(context),
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Divider(
              height: 1,
              color: AppPalette.divider(context),
            ),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Dismissible Notification Tile
// ════════════════════════════════════════════════════════════════════════════

class _DismissibleNotifTile extends StatelessWidget {
  const _DismissibleNotifTile({
    required this.item,
    required this.onDismissed,
    required this.onDeletePressed,
    required this.onTap,
  });

  final NotificationItem item;
  final VoidCallback onDismissed;
  final VoidCallback onDeletePressed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: _DismissBackground(),
      onDismissed: (_) => onDismissed(),
      child: _NotifTile(
        item: item,
        onTap: onTap,
        onDeletePressed: onDeletePressed,
      ),
    );
  }
}

/// Background merah yang muncul saat swipe dismiss.
class _DismissBackground extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: AppSpacing.xl),
      color: HomeColors.statusFacility.withValues(alpha: 0.12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.delete_outline_rounded,
            color: HomeColors.statusFacility,
            size: 22,
          ),
          const SizedBox(width: 6),
          Text(
            'Hapus',
            style: HomeTextStyles.labelMd.copyWith(
              color: HomeColors.statusFacility,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Notification Tile
// ════════════════════════════════════════════════════════════════════════════

class _NotifTile extends StatelessWidget {
  const _NotifTile({
    required this.item,
    required this.onTap,
    required this.onDeletePressed,
  });

  final NotificationItem item;
  final VoidCallback onTap;
  final VoidCallback onDeletePressed;

  @override
  Widget build(BuildContext context) {
    final isUnread = !item.isRead;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isUnread
              ? HomeColors.primaryContainer.withValues(alpha: 0.04)
              : Colors.transparent,
          border: Border(
            bottom: BorderSide(
              color: AppPalette.divider(context),
              width: 0.5,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Ikon kategori ──────────────────────────────────────
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: item.iconBgColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      item.icon,
                      size: 22,
                      color: item.accentColor,
                    ),
                  ),
                  if (isUnread)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: HomeColors.primaryContainer,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppPalette.canvas(context),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),

              const SizedBox(width: AppSpacing.md),

              // ── Konten teks ────────────────────────────────────────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Baris pertama: kategori chip + timestamp + tombol hapus
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: item.iconBgColor,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            item.categoryLabel,
                            style: HomeTextStyles.labelSm.copyWith(
                              color: item.accentColor,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          TimeUtils.formatTimeAgo(
                            item.timestamp,
                            isShort: true,
                          ),
                          style: HomeTextStyles.labelSm.copyWith(
                            color: AppPalette.textSecondary(context),
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: 'Hapus notifikasi',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 28,
                            minHeight: 28,
                          ),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: AppPalette.textSecondary(context)
                                .withValues(alpha: 0.65),
                          ),
                          onPressed: onDeletePressed,
                        ),
                      ],
                    ),

                    const SizedBox(height: AppSpacing.xs),

                    // Judul
                    Text(
                      item.title,
                      style: HomeTextStyles.labelLg.copyWith(
                        color: AppPalette.textPrimary(context),
                        fontWeight: isUnread ? FontWeight.w700 : FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),

                    const SizedBox(height: 2),

                    // Deskripsi
                    Text(
                      item.body,
                      style: HomeTextStyles.bodySm.copyWith(
                        color: AppPalette.textSecondary(context),
                        height: 1.5,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),

                    // Garis aksen bawah jika ada reportId
                    if (item.reportId != null && item.reportId!.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 10,
                            color: item.accentColor,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            'Lihat laporan',
                            style: HomeTextStyles.labelSm.copyWith(
                              color: item.accentColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Empty State
// ════════════════════════════════════════════════════════════════════════════

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.isFiltered, this.errorMessage});

  final bool isFiltered;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xxxl),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: HomeColors.primaryContainer.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isFiltered
                  ? Icons.filter_list_off_rounded
                  : Icons.notifications_none_rounded,
              size: 40,
              color: HomeColors.primaryContainer.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            isFiltered
                ? 'Tidak ada notifikasi\ndalam kategori ini'
                : 'Belum ada notifikasi',
            textAlign: TextAlign.center,
            style: HomeTextStyles.headlineSm.copyWith(
              color: AppPalette.textPrimary(context),
              height: 1.4,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            errorMessage != null && !isFiltered
                ? '$errorMessage Tarik ke bawah untuk memuat ulang.'
                : isFiltered
                    ? 'Coba pilih kategori lain atau lihat semua notifikasi.'
                    : 'Notifikasi tentang capaian upvote dan pengingat harian akan muncul di sini.',
            textAlign: TextAlign.center,
            style: HomeTextStyles.bodyMd.copyWith(
              color: AppPalette.textSecondary(context),
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
// Clear All Bottom Sheet
// ════════════════════════════════════════════════════════════════════════════

class _ClearAllSheet extends StatelessWidget {
  const _ClearAllSheet({required this.onConfirm});

  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        bottom: MediaQuery.of(context).padding.bottom + AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: AppPalette.surface(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppPalette.divider(context)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppPalette.divider(context),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: HomeColors.statusFacility.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.delete_sweep_rounded,
                    size: 28,
                    color: HomeColors.statusFacility,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Hapus Semua Notifikasi?',
                  style: HomeTextStyles.headlineSm.copyWith(
                    color: AppPalette.textPrimary(context),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Semua notifikasi akan dihapus secara permanen dan tidak bisa dikembalikan.',
                  style: HomeTextStyles.bodyMd.copyWith(
                    color: AppPalette.textSecondary(context),
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: AppPalette.surfaceSubtle(context),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppPalette.divider(context)),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Batal',
                            style: HomeTextStyles.labelLg.copyWith(
                              color: AppPalette.textPrimary(context),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: GestureDetector(
                        onTap: onConfirm,
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: HomeColors.statusFacility,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: HomeColors.statusFacility
                                    .withValues(alpha: 0.3),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Hapus Semua',
                            style: HomeTextStyles.labelLg.copyWith(
                              color: HomeColors.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
