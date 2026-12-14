import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../theme/home_colors.dart';
import '../../theme/home_text_styles.dart';

const double _kAvatarGap = 10;

const double _kNameUsernameGap = 6;

const double _kMetaGap = 4;

const double _kOuterGap = 8;

const double _kNameFontSize = 15;

const double _kMetaIconSize = 13;

class ReportCardHeader extends StatelessWidget {
  const ReportCardHeader({
    super.key,
    required this.avatar,
    required this.displayName,
    this.username,
    required this.metaIcon,
    this.metaIconColor = HomeColors.primary,
    required this.metaText,
    required this.badge,
    this.onAuthorTap,
  });

  final Widget avatar;

  final String displayName;

  final String? username;

  final IconData metaIcon;

  final Color metaIconColor;

  final String metaText;

  final Widget badge;

  final VoidCallback? onAuthorTap;

  @override
  Widget build(BuildContext context) {
    Widget authorIdentity = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        avatar,
        const SizedBox(width: _kAvatarGap),
        Expanded(child: _NameMetaColumn(header: this)),
      ],
    );

    if (onAuthorTap != null) {
      authorIdentity = InkWell(
        onTap: onAuthorTap,
        borderRadius: BorderRadius.circular(8),
        splashColor: HomeColors.primary.withValues(alpha: 0.08),
        highlightColor: HomeColors.primary.withValues(alpha: 0.04),
        child: authorIdentity,
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: authorIdentity),
        const SizedBox(width: _kOuterGap),
        badge,
      ],
    );
  }
}

class _NameMetaColumn extends StatelessWidget {
  const _NameMetaColumn({required this.header});

  final ReportCardHeader header;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _NameRow(header: header),
        const SizedBox(height: 2),
        _MetaRow(
          icon: header.metaIcon,
          iconColor: header.metaIconColor,
          text: header.metaText,
        ),
      ],
    );
  }
}

class _NameRow extends StatelessWidget {
  const _NameRow({required this.header});

  final ReportCardHeader header;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          child: Text(
            header.displayName,
            style: HomeTextStyles.headlineSm.copyWith(
              fontSize: _kNameFontSize,
              fontWeight: FontWeight.w700,
              color: AppPalette.textPrimary(context),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (header.username != null) ...[
          const SizedBox(width: _kNameUsernameGap),
          Flexible(
            child: Text(
              header.username!,
              style: HomeTextStyles.labelSm.copyWith(
                color: AppPalette.textSecondary(context),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.icon,
    required this.iconColor,
    required this.text,
  });

  final IconData icon;
  final Color iconColor;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: _kMetaIconSize, color: iconColor),
        const SizedBox(width: _kMetaGap),
        Expanded(
          child: Text(
            text,
            style: HomeTextStyles.bodySm.copyWith(
              color: AppPalette.textSecondary(context),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
