import 'package:flutter/material.dart';

import '../../../../utils/time_utils.dart';
import '../../../theme/home_colors.dart';

enum CardType {

  report,

  official,
}

enum BadgeVariant {

  dot,

  icon,
}

abstract final class ReportCategories {

  static const String kondisiKampus = 'Kondisi Kampus';

  static const String informasiPenting = 'Informasi Penting';

  static const String _legacyInfoPenting = 'Info Penting';

  static bool isImportantInfo(String? label) {
    return label == informasiPenting || label == _legacyInfoPenting;
  }

  static String normalize(String label) =>
      label == _legacyInfoPenting ? informasiPenting : label;

  static bool isCampusCondition(String? label) {
    return label == kondisiKampus;
  }
}

class ReportModel {
  const ReportModel({
    required this.id,
    required this.cardType,

    required this.authorName,
    this.userId,
    this.authorUsername,
    this.authorInitials,
    this.authorIcon,
    this.authorAvatarUrl,
    required this.avatarBgColor,
    required this.avatarFgColor,

    required this.metaIcon,
    required this.metaIconColor,
    required this.metaText,
    this.locationName,
    this.locationDetail,
    this.timestamp,
    this.createdAt,
    this.editedAt,

    required this.badgeLabel,
    required this.badgeVariant,
    this.badgeDotColor,
    this.badgeIcon,
    required this.badgeBgColor,
    required this.badgeTextColor,

    this.title,
    this.description,
    this.imageUrl,
    this.mediaUrls = const [],
    this.imageHeight,
    this.aspectRatio,
    this.imageSemanticLabel,

    this.contentIcon,
    this.contentTitle,
    this.contentDescription,

    required this.upvoteCount,
    this.isUpvoted = false,
    this.isBookmarked = false,
  });

  final String id;
  final CardType cardType;

  final String authorName;
  final String? userId;
  final String? authorUsername;
  final String? authorInitials;
  final IconData? authorIcon;
  final String? authorAvatarUrl;
  final Color avatarBgColor;
  final Color avatarFgColor;

  final IconData metaIcon;
  final Color metaIconColor;
  final String metaText;
  final String? locationName;
  final String? locationDetail;
  final String? timestamp;
  final DateTime? createdAt;
  final DateTime? editedAt;

  final String badgeLabel;
  final BadgeVariant badgeVariant;
  final Color? badgeDotColor;
  final IconData? badgeIcon;
  final Color badgeBgColor;
  final Color badgeTextColor;

  final String? title;
  final String? description;

  final String? imageUrl;

  final List<String> mediaUrls;
  final double? imageHeight;
  final double? aspectRatio;
  final String? imageSemanticLabel;

  final IconData? contentIcon;
  final String? contentTitle;
  final String? contentDescription;

  final int upvoteCount;
  final bool isUpvoted;
  final bool isBookmarked;

  List<String> get media => mediaUrls.isNotEmpty
      ? mediaUrls
      : (imageUrl != null && imageUrl!.isNotEmpty ? [imageUrl!] : const []);

  bool get isEdited => editedAt != null;

  bool get canEdit => TimeUtils.canEdit(createdAt);

  Duration get remainingEditDuration => createdAt != null
      ? TimeUtils.remainingEditDuration(createdAt!)
      : const Duration(hours: 24);

  String get remainingEditText =>
      createdAt != null ? TimeUtils.formatRemainingTime(createdAt!) : '';

  ReportModel copyWith({
    String? id,
    CardType? cardType,
    String? authorName,
    String? userId,
    String? authorUsername,
    String? authorInitials,
    IconData? authorIcon,
    String? authorAvatarUrl,
    Color? avatarBgColor,
    Color? avatarFgColor,
    IconData? metaIcon,
    Color? metaIconColor,
    String? metaText,
    String? locationName,
    String? locationDetail,
    String? timestamp,
    DateTime? createdAt,
    DateTime? editedAt,
    String? badgeLabel,
    BadgeVariant? badgeVariant,
    Color? badgeDotColor,
    IconData? badgeIcon,
    Color? badgeBgColor,
    Color? badgeTextColor,
    String? title,
    String? description,
    String? imageUrl,
    List<String>? mediaUrls,
    double? imageHeight,
    double? aspectRatio,
    String? imageSemanticLabel,
    IconData? contentIcon,
    String? contentTitle,
    String? contentDescription,
    int? upvoteCount,
    bool? isUpvoted,
    bool? isBookmarked,
  }) {
    return ReportModel(
      id: id ?? this.id,
      cardType: cardType ?? this.cardType,
      authorName: authorName ?? this.authorName,
      userId: userId ?? this.userId,
      authorUsername: authorUsername ?? this.authorUsername,
      authorInitials: authorInitials ?? this.authorInitials,
      authorIcon: authorIcon ?? this.authorIcon,
      authorAvatarUrl: authorAvatarUrl ?? this.authorAvatarUrl,
      avatarBgColor: avatarBgColor ?? this.avatarBgColor,
      avatarFgColor: avatarFgColor ?? this.avatarFgColor,
      metaIcon: metaIcon ?? this.metaIcon,
      metaIconColor: metaIconColor ?? this.metaIconColor,
      metaText: metaText ?? this.metaText,
      locationName: locationName ?? this.locationName,
      locationDetail: locationDetail ?? this.locationDetail,
      timestamp: timestamp ?? this.timestamp,
      createdAt: createdAt ?? this.createdAt,
      editedAt: editedAt ?? this.editedAt,
      badgeLabel: badgeLabel ?? this.badgeLabel,
      badgeVariant: badgeVariant ?? this.badgeVariant,
      badgeDotColor: badgeDotColor ?? this.badgeDotColor,
      badgeIcon: badgeIcon ?? this.badgeIcon,
      badgeBgColor: badgeBgColor ?? this.badgeBgColor,
      badgeTextColor: badgeTextColor ?? this.badgeTextColor,
      title: title ?? this.title,
      description: description ?? this.description,

      imageUrl:
          imageUrl ??
          (mediaUrls != null
              ? (mediaUrls.isNotEmpty ? mediaUrls.first : null)
              : this.imageUrl),
      mediaUrls: mediaUrls ?? this.mediaUrls,
      imageHeight: imageHeight ?? this.imageHeight,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      imageSemanticLabel: imageSemanticLabel ?? this.imageSemanticLabel,
      contentIcon: contentIcon ?? this.contentIcon,
      contentTitle: contentTitle ?? this.contentTitle,
      contentDescription: contentDescription ?? this.contentDescription,
      upvoteCount: upvoteCount ?? this.upvoteCount,
      isUpvoted: isUpvoted ?? this.isUpvoted,
      isBookmarked: isBookmarked ?? this.isBookmarked,
    );
  }

  String get locationDisplay {
    if (locationName != null && locationName!.isNotEmpty) {
      return locationName!;
    }
    final parts = metaText.split('•');
    return parts.first.trim();
  }

  String get rawTimeAgo {
    if (createdAt != null) {
      return TimeUtils.formatTimeAgo(createdAt, isShort: true);
    }
    final parts = metaText.split('•');
    if (parts.length >= 2) {
      return parts.last.trim();
    }
    if (timestamp != null && timestamp!.isNotEmpty) {
      final tParts = timestamp!.split('•');
      return tParts.first.trim();
    }
    return 'Baru saja';
  }

  String get timeAgoDisplay {
    if (createdAt != null) {
      final formatted = TimeUtils.formatTimeAgo(createdAt, isShort: true);
      return isEdited ? '$formatted • (diedit)' : formatted;
    }
    final parts = metaText.split('•');
    String base;
    if (parts.length >= 2) {
      base = parts.last.trim();
    } else if (timestamp != null && timestamp!.isNotEmpty) {
      final tParts = timestamp!.split('•');
      base = tParts.first.trim();
    } else {
      base = 'Baru saja';
    }
    return isEdited && !base.contains('(diedit)') ? '$base • (diedit)' : base;
  }

  String get fullTimeAgoDisplay {
    if (createdAt != null) {
      final formatted = TimeUtils.formatTimeAgo(createdAt, isShort: false);
      return isEdited ? '$formatted • (diedit)' : formatted;
    }
    final base = timestamp ?? 'Baru saja';
    return isEdited && !base.contains('(diedit)') ? '$base • (diedit)' : base;
  }

  factory ReportModel.fromMap(Map<String, dynamic> map) {
    final cTypeStr = (map['card_type'] ?? map['cardType'] ?? 'report')
        .toString();
    final cardType = cTypeStr == 'official'
        ? CardType.official
        : CardType.report;

    final rawCategory = (map['category'] ?? '').toString();
    final badgeLabel = rawCategory == 'informasi_penting'
        ? ReportCategories.informasiPenting
        : rawCategory == 'kondisi_kampus'
        ? ReportCategories.kondisiKampus
        : ReportCategories.normalize(
            (map['badge_label'] ??
                    map['badgeLabel'] ??
                    ReportCategories.kondisiKampus)
                .toString(),
          );
    final isCondition = !ReportCategories.isImportantInfo(badgeLabel);

    DateTime? parseDate(dynamic val) {
      if (val == null) return null;
      if (val is DateTime) return val;
      return DateTime.tryParse(val.toString());
    }

    final rawMedia = map['media'];
    final mediaFromMap = <String>[
      if (rawMedia is List)
        for (final m in rawMedia)
          if (m is Map && m['url'] != null)
            m['url'].toString()
          else if (m is String)
            m,
    ];

    return ReportModel(
      id: (map['id'] ?? '').toString(),
      userId: map['user_id'] as String?,
      cardType: cardType,
      authorName: (map['author_name'] ?? map['authorName'] ?? 'Warga Kampus')
          .toString(),
      authorUsername: map['author_username'] ?? map['authorUsername'],
      authorInitials: map['author_initials'] ?? map['authorInitials'],
      authorAvatarUrl: map['author_avatar_url'] ?? map['authorAvatarUrl'],
      avatarBgColor: const Color(0xFFE2E8F0),
      avatarFgColor: const Color(0xFF006A61),
      metaIcon: Icons.location_on_rounded,
      metaIconColor: const Color(0xFF006A61),
      metaText: (map['meta_text'] ?? map['metaText'] ?? 'UNAND').toString(),
      locationName: map['location_name'] ?? map['locationName'],
      locationDetail: map['location_detail'] ?? map['locationDetail'],
      timestamp: map['timestamp'],
      createdAt: parseDate(map['created_at'] ?? map['createdAt']),
      editedAt: parseDate(map['edited_at'] ?? map['editedAt']),
      badgeLabel: badgeLabel,
      badgeVariant: isCondition ? BadgeVariant.dot : BadgeVariant.icon,
      badgeDotColor: isCondition ? HomeColors.statusCondition : null,
      badgeIcon: isCondition ? null : Icons.campaign,
      badgeBgColor: isCondition
          ? HomeColors.tertiaryFixed
          : HomeColors.surfaceContainerHigh,
      badgeTextColor: isCondition
          ? HomeColors.onTertiaryFixedVariant
          : HomeColors.primary,
      title: map['title'],
      description: map['description'],
      imageUrl: mediaFromMap.isNotEmpty
          ? mediaFromMap.first
          : (map['image_url'] ?? map['imageUrl']),
      mediaUrls: mediaFromMap,
      contentTitle: map['content_title'] ?? map['contentTitle'],
      contentDescription:
          map['content_description'] ?? map['contentDescription'],
      upvoteCount: (map['upvote_count'] ?? map['upvoteCount'] ?? 0) is int
          ? (map['upvote_count'] ?? map['upvoteCount'] ?? 0) as int
          : int.tryParse(
                  (map['upvote_count'] ?? map['upvoteCount'] ?? 0).toString(),
                ) ??
                0,
      isUpvoted: map['is_upvoted'] ?? map['isUpvoted'] ?? false,
      isBookmarked: map['is_bookmarked'] ?? map['isBookmarked'] ?? false,
    );
  }

  factory ReportModel.fromJson(Map<String, dynamic> json) =>
      ReportModel.fromMap(json);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'card_type': cardType.name,
      'author_name': authorName,
      'user_id': userId,
      'author_username': authorUsername,
      'author_initials': authorInitials,
      'author_avatar_url': authorAvatarUrl,
      'meta_text': metaText,
      'location_name': locationName,
      'location_detail': locationDetail,
      'timestamp': timestamp,
      'created_at': createdAt?.toIso8601String(),
      'edited_at': editedAt?.toIso8601String(),
      'badge_label': badgeLabel,
      'badge_variant': badgeVariant.name,
      'title': title,
      'description': description,
      'image_url': imageUrl,
      'media': media,
      'content_title': contentTitle,
      'content_description': contentDescription,
      'upvote_count': upvoteCount,
      'is_upvoted': isUpvoted,
      'is_bookmarked': isBookmarked,
    };
  }

  Map<String, dynamic> toJson() => toMap();
}
