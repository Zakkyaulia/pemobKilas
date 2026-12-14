import 'package:flutter/material.dart';

import '../../../theme/home_colors.dart';

class CampusUserItem {
  final String userId;
  final String name;
  final String username;
  final String? avatarUrl;
  final String initials;
  final String? jurusan;
  final String? fakultas;
  final String bio;
  final Color avatarBgColor;
  final Color avatarFgColor;
  final int reportCount;
  final int totalUpvotes;

  const CampusUserItem({
    required this.userId,
    required this.name,
    required this.username,
    this.avatarUrl,
    required this.initials,
    this.jurusan,
    this.fakultas,
    this.bio = '',
    this.avatarBgColor = HomeColors.surfaceVariant,
    this.avatarFgColor = HomeColors.primary,
    this.reportCount = 0,
    this.totalUpvotes = 0,
  });

  factory CampusUserItem.fromJson(Map<String, dynamic> json) {
    final name = json['nama'] as String? ?? 'Mahasiswa';
    final rawUsername = json['username'] as String? ?? '';
    final username = rawUsername
        .replaceFirst(RegExp(r'^@'), '')
        .trim()
        .toLowerCase();

    final parts = name.trim().split(RegExp(r'\s+'));
    final initials = parts.length > 1
        ? '${parts[0].isNotEmpty ? parts[0][0] : ''}${parts[1].isNotEmpty ? parts[1][0] : ''}'
              .toUpperCase()
        : (name.isNotEmpty
              ? name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase()
              : 'U');

    final hash = username.hashCode.abs();
    final colors = [
      (const Color(0xFFE0E7FF), const Color(0xFF4338CA)),
      (const Color(0xFFDBEAFE), const Color(0xFF1D4ED8)),
      (const Color(0xFFFEF3C7), const Color(0xFFB45309)),
      (const Color(0xFFDCFCE7), const Color(0xFF15803D)),
      (const Color(0xFFFCE7F3), const Color(0xFFBE185D)),
      (const Color(0xFFF3E8FF), const Color(0xFF7E22CE)),
      (const Color(0xFFFFEDD5), const Color(0xFFC2410C)),
    ];
    final selectedColor = colors[hash % colors.length];

    return CampusUserItem(
      userId: json['user_id'] as String? ?? '',
      name: name,
      username: username,
      avatarUrl: json['foto_profil'] as String?,
      initials: initials,
      jurusan: json['jurusan'] as String?,
      fakultas: json['fakultas'] as String?,
      bio: json['bio'] as String? ?? '',
      avatarBgColor: selectedColor.$1,
      avatarFgColor: selectedColor.$2,
      reportCount: (json['report_count'] as num?)?.toInt() ?? 0,
      totalUpvotes: (json['total_upvotes'] as num?)?.toInt() ?? 0,
    );
  }

  String get displayUsername => '@$username';

  CampusUserItem copyWithStats({
    required int reportCount,
    required int totalUpvotes,
  }) {
    return CampusUserItem(
      userId: userId,
      name: name,
      username: username,
      avatarUrl: avatarUrl,
      initials: initials,
      jurusan: jurusan,
      fakultas: fakultas,
      bio: bio,
      avatarBgColor: avatarBgColor,
      avatarFgColor: avatarFgColor,
      reportCount: reportCount,
      totalUpvotes: totalUpvotes,
    );
  }
}
