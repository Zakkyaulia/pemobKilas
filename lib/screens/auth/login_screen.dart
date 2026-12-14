import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../main.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../models/auth_result.dart';
import '../../widgets/auth/login_form.dart';
import '../../widgets/auth/login_header.dart';
import '../../services/auth_session_service.dart';
import '../main_screen.dart';
import '../profile/data/user_profile_repository.dart';
import '../profile/models/user_profile_model.dart';
import 'register_screen.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  void _handleLogin(BuildContext context, AuthResult result) async {

    await AuthSessionService.saveSession(
      identifier: result.user.email,
      token: result.token,
      userData: result.user.toJson(),
    );

    UserProfileRepository.instance.setProfile(
      UserProfileModel(
        userId: result.user.userId,
        email: result.user.email,
        username: result.user.username,
        nama: result.user.nama,
        bio: result.user.bio ?? 'Mahasiswa aktif Universitas Andalas.',
        fotoProfil: result.user.fotoProfil,
        fakultas: result.user.fakultas,
        jurusan: result.user.jurusan,
        pengingatAktif: result.user.pengingatAktif,
      ),
    );

    unawaited(notificationService.refreshNow(showNewBanner: false));

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Selamat datang, ${result.user.nama}! 👋',
          style: GoogleFonts.plusJakartaSans(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        backgroundColor: AppColors.primaryBlue,
      ),
    );

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const MainScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets;
    final screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: AppPalette.canvas(context),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.only(bottom: viewInsets.bottom),
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight:
                  screenHeight -
                  MediaQuery.of(context).padding.top -
                  MediaQuery.of(context).padding.bottom,
            ),
            child: Center(
              child: ConstrainedBox(

                constraints: const BoxConstraints(maxWidth: 440),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xxl,
                  ),
                  child: Column(
                    children: [

                      const LoginHeader(),

                      LoginForm(
                        onSubmit: (AuthResult result) => _handleLogin(context, result),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      _buildRegistrationLink(context),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRegistrationLink(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('Belum punya akun? ', style: AppTextStyles.body.copyWith(color: AppPalette.textSecondary(context))),
        GestureDetector(
          onTap: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (context) => const RegisterScreen()),
            );
          },
          child: Text('Daftar', style: AppTextStyles.link),
        ),
      ],
    );
  }
}
