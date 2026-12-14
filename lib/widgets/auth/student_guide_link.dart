import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';

class StudentGuideLink extends StatelessWidget {
  const StudentGuideLink({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          children: [
            TextSpan(text: 'Mahasiswa baru? ', style: AppTextStyles.body.copyWith(color: AppPalette.textSecondary(context))),
            TextSpan(
              text: 'Lihat panduan',
              style: AppTextStyles.link,
              recognizer: TapGestureRecognizer()..onTap = onTap,
            ),
          ],
        ),
      ),
    );
  }
}
