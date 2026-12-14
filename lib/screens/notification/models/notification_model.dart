import 'package:flutter/material.dart';

enum NotifType {

  upvote,

  pengingat,
}

bool isUpvoteMilestone(int count) =>
    count == 25 || count == 50 || (count >= 100 && count % 100 == 0);

class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.timestamp,
    this.isRead = false,
    this.reportId,
  });

  final String id;
  final NotifType type;
  final String title;
  final String body;
  final DateTime timestamp;
  final bool isRead;

  final String? reportId;

  IconData get icon {
    switch (type) {
      case NotifType.upvote:
        return Icons.arrow_upward_rounded;
      case NotifType.pengingat:
        return Icons.alarm_rounded;
    }
  }

  Color get accentColor {
    switch (type) {
      case NotifType.upvote:
        return const Color(0xFF1E60FF);
      case NotifType.pengingat:
        return const Color(0xFFF59E0B);
    }
  }

  Color get iconBgColor {
    switch (type) {
      case NotifType.upvote:
        return const Color(0xFFDCE1FF);
      case NotifType.pengingat:
        return const Color(0xFFFEF3C7);
    }
  }

  String get categoryLabel {
    switch (type) {
      case NotifType.upvote:
        return 'Upvote';
      case NotifType.pengingat:
        return 'Pengingat';
    }
  }

  NotificationItem copyWith({
    String? id,
    NotifType? type,
    String? title,
    String? body,
    DateTime? timestamp,
    bool? isRead,
    String? reportId,
  }) {
    return NotificationItem(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      body: body ?? this.body,
      timestamp: timestamp ?? this.timestamp,
      isRead: isRead ?? this.isRead,
      reportId: reportId ?? this.reportId,
    );
  }

  factory NotificationItem.fromMap(Map<String, dynamic> map) {
    NotifType parseType(String? typeStr) {

      switch (typeStr) {
        case 'upvote':
        case 'upvote_milestone':
          return NotifType.upvote;
        default:
          return NotifType.pengingat;
      }
    }

    return NotificationItem(
      id: (map['id'] ?? '').toString(),
      type: parseType(map['type']),
      title: (map['title'] ?? '').toString(),
      body: (map['body'] ?? '').toString(),
      timestamp: DateTime.tryParse(map['timestamp']?.toString() ?? '') ?? DateTime.now(),
      isRead: map['is_read'] ?? map['isRead'] ?? false,
      reportId: map['report_id'] ?? map['reportId'],
    );
  }

  factory NotificationItem.fromJson(Map<String, dynamic> json) => NotificationItem.fromMap(json);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type.name,
      'title': title,
      'body': body,
      'timestamp': timestamp.toIso8601String(),
      'is_read': isRead,
      'report_id': reportId,
    };
  }

  Map<String, dynamic> toJson() => toMap();
}
