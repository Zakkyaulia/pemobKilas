import 'dart:io';

import 'package:flutter/material.dart';

import '../../theme/home_colors.dart';

/// Gambar kecil laporan dari URL, aset, atau berkas lokal.
/// Ikon kategori ditampilkan jika gambarnya gagal dimuat.
class ReportThumbnail extends StatelessWidget {
  const ReportThumbnail({
    super.key,
    required this.source,
    required this.isCondition,
  });

  final String source;

  /// Laporan berkategori "Kondisi Kampus"; menentukan ikon pengganti.
  final bool isCondition;

  @override
  Widget build(BuildContext context) {
    Widget fallback(BuildContext _, Object _, StackTrace? _) => Icon(
      isCondition ? Icons.apartment_rounded : Icons.campaign_rounded,
      color: HomeColors.primaryContainer,
    );
    if (source.startsWith('http://') || source.startsWith('https://')) {
      return Image.network(source, fit: BoxFit.cover, errorBuilder: fallback);
    }
    if (source.startsWith('assets/')) {
      return Image.asset(source, fit: BoxFit.cover, errorBuilder: fallback);
    }
    return Image.file(File(source), fit: BoxFit.cover, errorBuilder: fallback);
  }
}
