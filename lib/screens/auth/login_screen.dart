import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../main.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../models/auth_result.dart';
import '../../widgets/auth/biometric_login_button.dart';
import '../../widgets/auth/login_form.dart';
import '../../widgets/auth/login_header.dart';
import '../../widgets/auth/student_guide_link.dart';
import '../../services/auth_session_service.dart';
import '../main_screen.dart';
import '../profile/data/user_profile_repository.dart';
import '../profile/models/user_profile_model.dart';
import 'register_screen.dart';

/// The Login screen for KILAS — Mahasiswa authentication.
///
/// This is the entry point for user authentication. It orchestrates
/// the login UI layout composed of modular child widgets:
///
/// ```
/// Scaffold
///  └── SafeArea
///       └── SingleChildScrollView (keyboard-safe)
///            └── ConstrainedBox (min full height)
///                 └── Padding
///                      └── Column
///                           ├── LoginHeader
///                           ├── LoginForm
///                           ├── Registration link
///                           ├── BiometricLoginButton
///                           └── StudentGuideLink
/// ```
///
/// The screen is fully scrollable to prevent overflow when the
/// soft keyboard is displayed. Layout is responsive and centers
/// content within a max-width constraint for larger devices.
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  void _handleLogin(BuildContext context, AuthResult result) async {
    // Simpan sesi login: identifier + token JWT + data user dari response backend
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

    // Sinkronkan token FCM perangkat dan notifikasi segera setelah login.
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

    // Navigasi ke MainScreen setelah login (yang memuat HomeScreen)
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const MainScreen()),
    );
  }

  void _handleBiometric(BuildContext context) {
    // [PRD/Figma MISMATCH] Biometric is for profile access, not login.
    // This is a placeholder per Figma UI.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Fitur sidik jari tersedia untuk keamanan halaman profil.',
          style: GoogleFonts.plusJakartaSans(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        backgroundColor: const Color(0xFF1E293B),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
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
                // Cap width for tablets / landscape — login card stays readable.
                constraints: const BoxConstraints(maxWidth: 440),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xxl,
                  ),
                  child: Column(
                    children: [
                      // ── Header ──────────────────────────────────────
                      const LoginHeader(),

                      // ── Login Form Card ─────────────────────────────
                      LoginForm(
                        onSubmit: (AuthResult result) => _handleLogin(context, result),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      // ── Registration Link ───────────────────────────
                      _buildRegistrationLink(context),
                      const SizedBox(height: AppSpacing.xxl),

                      // ── Biometric Quick Login ───────────────────────
                      BiometricLoginButton(
                        onTap: () => _handleBiometric(context),
                      ),

                      // ── Student Guide Link ──────────────────────────
                      const StudentGuideLink(),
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
