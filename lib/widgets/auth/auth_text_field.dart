import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/app_spacing.dart';

class AuthTextField extends StatefulWidget {
  const AuthTextField({
    super.key,
    required this.label,
    required this.hintText,
    this.controller,
    this.isPassword = false,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.validator,
    this.prefixIcon,
    this.enabled = true,
  });

  final String label;

  final String hintText;

  final TextEditingController? controller;

  final bool isPassword;

  final TextInputType keyboardType;

  final TextInputAction textInputAction;

  final String? Function(String?)? validator;

  final IconData? prefixIcon;

  final bool enabled;

  @override
  State<AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<AuthTextField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [

        Text(widget.label, style: AppTextStyles.label.copyWith(color: AppPalette.textPrimary(context))),
        const SizedBox(height: AppSpacing.sm),

        TextFormField(
          controller: widget.controller,
          obscureText: widget.isPassword && _obscured,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          enabled: widget.enabled,
          style: AppTextStyles.input.copyWith(color: AppPalette.textPrimary(context)),
          validator: widget.validator,
          decoration: InputDecoration(
            hintText: widget.hintText,
            hintStyle: AppTextStyles.inputHint.copyWith(color: AppPalette.textSecondary(context)),
            prefixIcon: widget.prefixIcon != null
                ? Icon(widget.prefixIcon, size: 20, color: AppPalette.textSecondary(context))
                : null,
            suffixIcon: widget.isPassword
                ? IconButton(
                    icon: Icon(
                      _obscured
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                      color: AppPalette.textSecondary(context),
                    ),
                    onPressed: () {
                      setState(() => _obscured = !_obscured);
                    },
                    splashRadius: 20,
                  )
                : null,
          ),
        ),
      ],
    );
  }
}
