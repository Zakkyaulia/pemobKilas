import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';

class BiometricLoginButton extends StatelessWidget {
  const BiometricLoginButton({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [

        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Text('atau masuk dengan', style: AppTextStyles.caption.copyWith(color: AppPalette.textSecondary(context))),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),

        GestureDetector(
          onTap: onTap,
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppPalette.isDark(context) ? const Color(0xFF162544) : AppColors.surfaceLightBlue,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppPalette.divider(context), width: 1),
                ),
                child: Icon(
                  Icons.fingerprint_rounded,
                  size: 28,
                  color: AppPalette.primaryAccent(context),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Sidik Jari',
                style: AppTextStyles.caption.copyWith(
                  color: AppPalette.textSecondary(context),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
