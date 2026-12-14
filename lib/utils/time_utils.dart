class TimeUtils {
  TimeUtils._();

  static String formatTimeAgo(DateTime? dateTime, {bool isShort = true}) {
    if (dateTime == null) return 'Baru saja';

    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.isNegative || difference.inSeconds < 45) {
      return 'Baru saja';
    } else if (difference.inMinutes < 60) {
      final m = difference.inMinutes;
      return isShort ? '${m}m lalu' : '$m menit yang lalu';
    } else if (difference.inHours < 24) {
      final h = difference.inHours;
      return isShort ? '${h}j lalu' : '$h jam yang lalu';
    } else if (difference.inDays < 7) {
      final d = difference.inDays;
      return isShort ? '${d}h lalu' : '$d hari yang lalu';
    } else if (difference.inDays < 30) {
      final w = (difference.inDays / 7).floor();
      return isShort ? '${w}mg lalu' : '$w minggu yang lalu';
    } else {
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
        'Jul', 'Agt', 'Sep', 'Okt', 'Nov', 'Des'
      ];
      final monthName = months[dateTime.month - 1];
      return '${dateTime.day} $monthName ${dateTime.year}';
    }
  }

  static String formatDayAndTime(DateTime dateTime, {DateTime? now}) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agt', 'Sep', 'Okt', 'Nov', 'Des'
    ];
    final today = now ?? DateTime.now();
    final isToday =
        dateTime.year == today.year &&
        dateTime.month == today.month &&
        dateTime.day == today.day;
    final day = isToday
        ? 'hari ini'
        : '${dateTime.day} ${months[dateTime.month - 1]}';
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$day pukul $hour.$minute';
  }

  static Duration remainingEditDuration(DateTime createdAt) {
    final deadline = createdAt.add(const Duration(hours: 24));
    final diff = deadline.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  static String formatRemainingTime(DateTime createdAt) {
    final remaining = remainingEditDuration(createdAt);
    if (remaining == Duration.zero) {
      return 'Batas waktu edit telah berakhir';
    }

    final hours = remaining.inHours;
    final minutes = remaining.inMinutes % 60;

    if (hours > 0) {
      return '$hours jam $minutes menit';
    }
    return '$minutes menit';
  }

  static bool canEdit(DateTime? createdAt) {
    if (createdAt == null) return true;
    final diff = DateTime.now().difference(createdAt);
    return !diff.isNegative && diff.inHours < 24;
  }
}
