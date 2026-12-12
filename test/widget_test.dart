// Smoke test dasar untuk layar autentikasi aplikasi KILAS.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:pemob_kilas/theme/app_theme.dart';
import 'package:pemob_kilas/theme/home_colors.dart';
import 'package:pemob_kilas/widgets/auth/login_form.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget buildLoginApp() => MaterialApp(
    theme: AppTheme.light.copyWith(
      extensions: <ThemeExtension<dynamic>>[StatusColors.light],
    ),
    home: const Scaffold(
      body: SingleChildScrollView(child: LoginForm()),
    ),
  );

  testWidgets('LoginForm menampilkan komponen autentikasi utama', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildLoginApp());

    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
  });

  testWidgets('LoginForm memvalidasi form kosong sebelum submit', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildLoginApp());

    await tester.tap(find.text('Masuk'));
    await tester.pump();

    expect(find.text('Email tidak boleh kosong'), findsOneWidget);
    expect(find.text('Password tidak boleh kosong'), findsOneWidget);
  });
}
