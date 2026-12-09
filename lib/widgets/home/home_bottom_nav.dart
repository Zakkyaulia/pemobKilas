import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../screens/notification/data/notification_repository.dart';
import '../../screens/profile/data/user_profile_repository.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_spacing.dart';
import '../../theme/home_colors.dart';
import '../../theme/home_shadows.dart';
import '../../theme/home_text_styles.dart';

/// Navigation bar height (HTML `h-16` = 64px).
const double _kNavHeight = 64;

/// Nav icon size (HTML `text-[24px]`).
const double _kNavIconSize = 24;

/// FAB size (HTML `w-14 h-14` = 56px).
const double _kFabSize = 56;

/// FAB icon size (HTML `text-[28px]`).
const double _kFabIconSize = 28;

/// How far the FAB sticks out above the bar.
/// (56px FAB centred in a 64px bar sits 4px from the top; HTML `-top-5`
/// moves it 20px up => it overflows the bar by 16px.)
const double _kFabOverflow = 16;

/// Notification dot size (HTML `w-2 h-2` = 8px).
const double _kDotSize = 8;

/// Notification dot ring width (HTML `ring-1` = 1px).
const double _kDotRingWidth = 1;

/// Profile image size (HTML `w-6 h-6` = 24px).
const double _kProfileSize = 24;

/// Label top margin (Tailwind `mt-0.5` = 2px).
const double _kLabelTopMargin = 2;

/// Backdrop blur sigma (Tailwind `backdrop-blur-xl` = 24px).
const double _kBlurSigma = 24;


/// Fixed frosted-glass bottom navigation bar for the home screen.
///
/// Contains five items: Beranda, Peta, FAB "+", Notif (with red dot),
/// and Akun (with profile picture).
///
/// The blur layer is clipped to the bar area only. The FAB lives outside
/// the clipped layer so it can overflow the top edge without causing the
/// backdrop blur to spread across the whole screen.
class HomeBottomNav extends StatelessWidget {
  const HomeBottomNav({
    super.key,
    this.currentIndex = 0,
    this.onTap,
  });

  /// Currently selected tab index (0 = Beranda).
  final int currentIndex;

  /// Called when a tab is tapped, with the tab index.
  final void Function(int index)? onTap;

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final barHeight = _kNavHeight + bottomPadding;

    return SizedBox(
      height: barHeight + _kFabOverflow,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Glass layer: blur ONLY inside the bar area.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: barHeight,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: _kBlurSigma,
                  sigmaY: _kBlurSigma,
                ),
                child: Container(
                  padding: EdgeInsets.only(bottom: bottomPadding),
                  decoration: BoxDecoration(
                    color: AppPalette.glassBackground(context),
                    boxShadow: HomeShadows.bottomNavGlass,
                    border: Border(
                      top: BorderSide(color: AppPalette.divider(context)),
                    ),
                  ),
                  child: SizedBox(
                    height: _kNavHeight,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          _NavItem(
                            icon: Icons.home,
                            label: 'Beranda',
                            isActive: currentIndex == 0,
                            onTap: () => onTap?.call(0),
                          ),
                          _NavItem(
                            icon: Icons.map,
                            label: 'Peta',
                            isActive: currentIndex == 1,
                            onTap: () => onTap?.call(1),
                          ),
                          // Empty slot reserved for the FAB.
                          const Expanded(child: SizedBox()),
                          ListenableBuilder(
                            listenable: NotificationRepository.instance,
                            builder: (context, _) {
                              final unreadCount =
                                  NotificationRepository.instance.unreadCount;
                              return _NavItem(
                                icon: currentIndex == 3
                                    ? Icons.notifications_rounded
                                    : Icons.notifications_none,
                                label: 'Notifikasi',
                                isActive: currentIndex == 3,
                                showBadge: unreadCount > 0,
                                badgeCount: unreadCount,
                                onTap: () => onTap?.call(3),
                              );
                            },
                          ),
                          _ProfileNavItem(
                            label: 'Akun',
                            isActive: currentIndex == 4,
                            onTap: () => onTap?.call(4),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // FAB outside the ClipRect: not clipped, still tappable.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [_FabCenter(onTap: () => onTap?.call(2))],
            ),
          ),
        ],
      ),
    );
  }
}

/// Standard navigation item with icon + label.
class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    this.isActive = false,
    this.showBadge = false,
    this.badgeCount = 0,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final bool showBadge;
  final int badgeCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final iconColor =
        isActive ? HomeColors.primaryContainer : AppPalette.textSecondary(context);
    final labelColor =
        isActive ? HomeColors.primaryContainer : AppPalette.textSecondary(context);
    final labelWeight = isActive ? FontWeight.w700 : FontWeight.w700;

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (showBadge)
              _BadgedIcon(
                icon: icon,
                iconColor: iconColor,
                count: badgeCount,
              )
            else
              Icon(icon, size: _kNavIconSize, color: iconColor),
            const SizedBox(height: _kLabelTopMargin),
            Text(
              label,
              style: HomeTextStyles.labelSm.copyWith(
                color: labelColor,
                fontWeight: labelWeight,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Notification icon with a numeric unread badge.
class _BadgedIcon extends StatelessWidget {
  const _BadgedIcon({
    required this.icon,
    required this.iconColor,
    required this.count,
  });

  final IconData icon;
  final Color iconColor;
  final int count;

  @override
  Widget build(BuildContext context) {
    final label = count > 99 ? '99+' : '$count';
    return SizedBox(
      width: _kNavIconSize,
      height: _kNavIconSize,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Icon(icon, size: _kNavIconSize, color: iconColor),
          if (count > 0)
            Positioned(
              top: -4,
              right: -7,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                decoration: BoxDecoration(
                  color: HomeColors.statusFacility,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: HomeColors.surfacePure,
                    width: _kDotRingWidth,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.0,
                  ),
                ),
              ),
            )
          else
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                width: _kDotSize,
                height: _kDotSize,
                decoration: BoxDecoration(
                  color: HomeColors.statusFacility,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: HomeColors.surfacePure,
                    width: _kDotRingWidth,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Centre floating action button ("+") that hovers above the nav bar.
class _FabCenter extends StatelessWidget {
  const _FabCenter({this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: _kFabSize,
        height: _kFabSize,
        decoration: const BoxDecoration(
          color: HomeColors.primaryContainer,
          shape: BoxShape.circle,
          boxShadow: HomeShadows.fabBlue,
        ),
        alignment: Alignment.center,
        child: const Icon(
          Icons.add,
          size: _kFabIconSize,
          color: HomeColors.onPrimary,
        ),
      ),
    );
  }
}

/// Profile picture navigation item that dynamically follows the current user's profile photo.
class _ProfileNavItem extends StatelessWidget {
  const _ProfileNavItem({
    required this.label,
    this.isActive = false,
    this.onTap,
  });

  final String label;
  final bool isActive;
  final VoidCallback? onTap;

  Widget _buildAvatarImage(String? url, String userName) {
    Widget fallback() => Container(
          width: _kProfileSize,
          height: _kProfileSize,
          color: HomeColors.surfaceSubtle,
          alignment: Alignment.center,
          child: Text(
            userName.isNotEmpty ? userName[0].toUpperCase() : 'U',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: HomeColors.primaryContainer,
            ),
          ),
        );

    if (url == null || url.isEmpty) {
      return fallback();
    }

    if (url.startsWith('http://') || url.startsWith('https://')) {
      return Image.network(
        url,
        width: _kProfileSize,
        height: _kProfileSize,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      );
    }
    if (url.startsWith('assets/')) {
      return Image.asset(
        url,
        width: _kProfileSize,
        height: _kProfileSize,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      );
    }
    return Image.file(
      File(url),
      width: _kProfileSize,
      height: _kProfileSize,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final labelColor =
        isActive ? HomeColors.primaryContainer : AppPalette.textSecondary(context);

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ListenableBuilder(
          listenable: UserProfileRepository.instance,
          builder: (context, _) {
            final user = UserProfileRepository.instance.currentUser;
            final photo = user.fotoProfil;

            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: _kProfileSize + 2,
                  height: _kProfileSize + 2,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isActive
                          ? HomeColors.primaryContainer
                          : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  child: ClipOval(
                    child: _buildAvatarImage(photo, user.nama),
                  ),
                ),
                const SizedBox(height: _kLabelTopMargin),
                Text(
                  label,
                  style: HomeTextStyles.labelSm.copyWith(
                    color: labelColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}