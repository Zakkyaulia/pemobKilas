import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_radius.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';

class LoginHeader extends StatelessWidget {
  const LoginHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: AppSpacing.xxl),

        Container(
          width: 80,
          height: 80,
          decoration: const BoxDecoration(
            color: AppColors.accentCyan,
            shape: BoxShape.circle,
          ),
          child: ClipOval(
            child: Image.asset(
              'assets/icons/app_logo_rev1.png',
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => const Icon(Icons.school, color: AppColors.primaryBlue, size: 40),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        Text(
          'KILAS',
          style: AppTextStyles.heading.copyWith(
            color: AppPalette.textPrimary(context),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),

        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: AppPalette.isDark(context) ? const Color(0xFF162544) : AppColors.surfaceLightBlue,
            borderRadius: AppRadius.fullAll,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Kabar Lintas Andalas',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppPalette.primaryAccent(context),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text('•', style: TextStyle(color: AppPalette.textSecondary(context), fontSize: 12)),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Limau Manis',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppPalette.isDark(context) ? const Color(0xFFE2B76B) : AppColors.accentBrownGold,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Text(
            'Sistem Terpadu Pelaporan Insiden & Titik\nHotspot Kampus UNAND',
            style: AppTextStyles.body.copyWith(
              color: AppPalette.textSecondary(context),
              height: 1.4,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }
}
