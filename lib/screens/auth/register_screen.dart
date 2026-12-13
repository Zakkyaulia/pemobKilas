import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../main.dart';

import '../../models/auth_result.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../services/auth_session_service.dart';
import '../../widgets/auth/login_header.dart';
import '../../widgets/auth/register_form.dart';
import '../main_screen.dart';
import '../profile/data/user_profile_repository.dart';
import '../profile/models/user_profile_model.dart';
import 'login_screen.dart';

class RegisterScreen extends StatelessWidget {
  const RegisterScreen({super.key});

  void _handleRegister(BuildContext context, AuthResult result) async {
    // Simpan sesi — register langsung auto-login (backend kembalikan token)
    await AuthSessionService.saveSession(
      identifier: result.user.email,
      token: result.token,
      userData: result.user.toJson(),
    );

    // Sinkronkan profil aktif pengguna di UserProfileRepository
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

    // Sinkronkan token FCM perangkat dan notifikasi segera setelah registrasi.
    unawaited(notificationService.refreshNow(showNewBanner: false));

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Akun berhasil dibuat! Selamat datang, ${result.user.nama} 🎉',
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

    // Langsung masuk ke MainScreen (auto-login setelah register)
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

                      RegisterForm(
                        onSubmit: (AuthResult result) => _handleRegister(context, result),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      _buildLoginLink(context),
                      const SizedBox(height: AppSpacing.xxl),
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

  Widget _buildLoginLink(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('Sudah punya akun? ', style: AppTextStyles.body.copyWith(color: AppPalette.textSecondary(context))),
        GestureDetector(
          onTap: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (context) => const LoginScreen()),
            );
          },
          child: Text('Masuk', style: AppTextStyles.link),
        ),
      ],
    );
  }
}
