import '../../home/data/report_repository.dart';
import '../../home/models/report_model.dart';

enum ReportCategory { kondisiKampus, informasiPenting }

enum SortMode { terbaru, upvoteTerbanyak }

enum TimeRange { hariIni, tujuhHari, bulanIni, semua }

enum SearchScope { laporan, pengguna }

class SearchResultItem {
  const SearchResultItem({
    required this.id,
    required this.title,
    required this.location,
    required this.age,
    required this.upvoteCount,
    required this.isUpvoted,
    required this.imageUrl,
    required this.category,
    this.report,
  });

  final String id;
  final String title;
  final String location;

  final Duration age;
  final int upvoteCount;
  final bool isUpvoted;
  final String imageUrl;
  final ReportCategory category;
  final ReportModel? report;

  factory SearchResultItem.fromReport(ReportModel report, DateTime now) {
    return SearchResultItem(
      id: report.id,
      title: report.title ?? report.contentTitle ?? '',
      location: report.locationName ?? '',
      age: report.createdAt != null
          ? now.difference(report.createdAt!)
          : _parseAge(report.metaText),
      upvoteCount: report.upvoteCount,
      isUpvoted: report.isUpvoted,
      imageUrl: report.imageUrl ?? '',
      category: ReportCategories.isImportantInfo(report.badgeLabel)
          ? ReportCategory.informasiPenting
          : ReportCategory.kondisiKampus,
      report: report,
    );
  }

  String get timeAgo {
    if (age.inHours < 1) return '${age.inMinutes}m lalu';
    if (age.inDays < 1) return '${age.inHours} jam lalu';
    if (age.inDays == 1) return 'Kemarin';
    return '${age.inDays} hari lalu';
  }
}

DateTime? _fromDateFor(TimeRange range, DateTime now) {
  switch (range) {
    case TimeRange.hariIni:
      return DateTime(now.year, now.month, now.day);
    case TimeRange.tujuhHari:
      return now.subtract(const Duration(days: 7));
    case TimeRange.bulanIni:
      return DateTime(now.year, now.month, 1);
    case TimeRange.semua:
      return null;
  }
}

class SearchFilterResult {
  const SearchFilterResult({
    required this.query,
    required this.categories,
    required this.sortMode,
    required this.timeRange,
    required this.resultCount,
  });

  final String query;
  final Set<ReportCategory> categories;
  final SortMode sortMode;
  final TimeRange timeRange;
  final int resultCount;

  static const defaultCategories = {
    ReportCategory.kondisiKampus,
    ReportCategory.informasiPenting,
  };

  bool get isActive =>
      query.isNotEmpty ||
      categories.length == 1 ||
      sortMode != SortMode.terbaru ||
      timeRange != TimeRange.semua;

  SearchFilterResult withCount(int count) => SearchFilterResult(
    query: query,
    categories: categories,
    sortMode: sortMode,
    timeRange: timeRange,
    resultCount: count,
  );

  ReportFilter toReportFilter({DateTime? now}) {
    String? category;
    if (categories.length == 1) {
      category = categories.first == ReportCategory.kondisiKampus
          ? 'kondisi_kampus'
          : 'informasi_penting';
    }
    return ReportFilter(
      category: category,
      query: query.isEmpty ? null : query,
      sort: sortMode == SortMode.upvoteTerbanyak ? 'terpopuler' : 'terbaru',
      from: _fromDateFor(timeRange, now ?? DateTime.now()),
    );
  }

  String get summary {
    final parts = <String>[
      if (query.isNotEmpty) '"$query"',
      if (categories.length == 1)
        categories.first == ReportCategory.kondisiKampus
            ? 'Kondisi Kampus'
            : 'Informasi Penting',
      switch (timeRange) {
        TimeRange.hariIni => 'Hari ini',
        TimeRange.tujuhHari => '7 hari',
        TimeRange.bulanIni => 'Bulan ini',
        TimeRange.semua => '',
      },
      if (sortMode == SortMode.upvoteTerbanyak) 'Upvote terbanyak',
    ]..removeWhere((e) => e.isEmpty);
    return parts.join(' · ');
  }
}

Duration _parseAge(String metaText) {

  final parts = metaText.split('•');
  if (parts.length < 2) return Duration.zero;
  final timePart = parts.last
      .trim();

  final mMatch = RegExp(r'(\d+)\s*m\s+lalu').firstMatch(timePart);
  if (mMatch != null) return Duration(minutes: int.parse(mMatch.group(1)!));

  final hMatch = RegExp(r'(\d+)\s*jam\s+lalu').firstMatch(timePart);
  if (hMatch != null) return Duration(hours: int.parse(hMatch.group(1)!));

  final dMatch = RegExp(r'(\d+)\s*hari\s+lalu').firstMatch(timePart);
  if (dMatch != null) return Duration(days: int.parse(dMatch.group(1)!));

  return Duration.zero;
}
