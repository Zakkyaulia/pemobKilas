import 'package:flutter/material.dart';

import '../../../theme/app_palette.dart';
import '../../../theme/app_spacing.dart';
import '../../../theme/home_colors.dart';
import '../../../theme/home_text_styles.dart';
import 'notification_test_screen.dart';

/// Menu Testing: kumpulan alat uji untuk demo dan pengembangan.
///
/// Dibuka dari Pengaturan. Saat ini berisi Uji Notifikasi (FR-A8 & FR-B7);
/// alat uji lain cukup ditambahkan sebagai [_TestingMenuTile] baru.
class TestingMenuScreen extends StatelessWidget {
  const TestingMenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppPalette.canvas(context),
      appBar: AppBar(
        backgroundColor: AppPalette.surface(context),
        foregroundColor: AppPalette.textPrimary(context),
        surfaceTintColor: Colors.transparent,
        title: Text(
          'Menu Testing',
          style: HomeTextStyles.headlineSm.copyWith(
            color: AppPalette.textPrimary(context),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          const _TestingInfoBanner(
            text:
                'Alat bantu untuk demo dan pengujian. Hasil uji hanya dikirim '
                'ke akunmu sendiri.',
          ),
          const SizedBox(height: AppSpacing.lg),
          _TestingMenuTile(
            icon: Icons.notifications_active_outlined,
            color: HomeColors.primary,
            title: 'Uji Notifikasi',
            subtitle:
                'Munculkan pengingat harian dan milestone upvote kapan saja',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const NotificationTestScreen(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TestingInfoBanner extends StatelessWidget {
  const _TestingInfoBanner({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: HomeColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.science_outlined, size: 20, color: HomeColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: HomeTextStyles.bodySm.copyWith(
                color: AppPalette.textPrimary(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TestingMenuTile extends StatelessWidget {
  const _TestingMenuTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppPalette.surface(context),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(
          title,
          style: HomeTextStyles.labelLg.copyWith(
            color: AppPalette.textPrimary(context),
          ),
        ),
        subtitle: Text(
          subtitle,
          style: HomeTextStyles.bodySm.copyWith(
            color: AppPalette.textSecondary(context),
          ),
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          color: AppPalette.textSecondary(context),
        ),
      ),
    );
  }
}
