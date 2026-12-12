import '../../home/data/report_repository.dart';
import '../../home/models/report_model.dart';

/// Enum for report categories.
enum ReportCategory { kondisiKampus, informasiPenting }

/// Enum for sorting.
enum SortMode { terbaru, upvoteTerbanyak }

/// Enum for time range.
enum TimeRange { hariIni, tujuhHari, bulanIni, semua }

/// Cakupan pencarian: mencari laporan atau mencari akun mahasiswa (FR-15 & FR-B4).
enum SearchScope { laporan, pengguna }

/// Preview result item.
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

  /// Umur laporan sejak dibuat. Dipakai untuk filter rentang waktu & urutan terbaru.
  final Duration age;
  final int upvoteCount;
  final bool isUpvoted;
  final String imageUrl;
  final ReportCategory category;
  final ReportModel? report;

  /// Bentuk kartu hasil dari [report] pada waktu [now].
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

  /// Label waktu relatif yang ditampilkan di UI, diturunkan dari [age].
  String get timeAgo {
    if (age.inHours < 1) return '${age.inMinutes}m lalu';
    if (age.inDays < 1) return '${age.inHours} jam lalu';
    if (age.inDays == 1) return 'Kemarin';
    return '${age.inDays} hari lalu';
  }
}

/// Tanggal awal untuk setiap rentang waktu (null = semua waktu).
/// Dikirim sebagai parameter `from` ke `GET /api/reports`.
DateTime? _fromDateFor(TimeRange range, DateTime now) {
  switch (range) {
    case TimeRange.hariIni:
      return DateTime(now.year, now.month, now.day); // sejak 00:00 hari ini
    case TimeRange.tujuhHari:
      return now.subtract(const Duration(days: 7));
    case TimeRange.bulanIni:
      return DateTime(now.year, now.month, 1); // sejak tanggal 1 bulan ini
    case TimeRange.semua:
      return null;
  }
}

/// Return data when "Terapkan filter" is pressed.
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

  /// Filter bawaan (sama dengan feed tanpa filter).
  static const defaultCategories = {
    ReportCategory.kondisiKampus,
    ReportCategory.informasiPenting,
  };

  /// Apakah filter ini mempersempit feed (bukan pilihan bawaan).
  bool get isActive =>
      query.isNotEmpty ||
      categories.length == 1 ||
      sortMode != SortMode.terbaru ||
      timeRange != TimeRange.semua;

  /// Salinan dengan jumlah laporan yang ditemukan.
  SearchFilterResult withCount(int count) => SearchFilterResult(
    query: query,
    categories: categories,
    sortMode: sortMode,
    timeRange: timeRange,
    resultCount: count,
  );

  /// Bentuk filter yang dikirim ke server lewat [ReportRepository].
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

  /// Ringkasan singkat untuk bar "Filter aktif" di Beranda.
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

/// Cadangan umur laporan dari metaText ("15m lalu", "1 jam lalu") bila
/// [ReportModel.createdAt] tidak tersedia.
Duration _parseAge(String metaText) {
  // metaText format: "Gedung GKB C • 15m lalu" atau "Bundaran PKM UNAND • 1 jam lalu"
  final parts = metaText.split('•');
  if (parts.length < 2) return Duration.zero;
  final timePart = parts.last
      .trim(); // e.g. "15m lalu", "1 jam lalu", "1 hari lalu"

  final mMatch = RegExp(r'(\d+)\s*m\s+lalu').firstMatch(timePart);
  if (mMatch != null) return Duration(minutes: int.parse(mMatch.group(1)!));

  final hMatch = RegExp(r'(\d+)\s*jam\s+lalu').firstMatch(timePart);
  if (hMatch != null) return Duration(hours: int.parse(hMatch.group(1)!));

  final dMatch = RegExp(r'(\d+)\s*hari\s+lalu').firstMatch(timePart);
  if (dMatch != null) return Duration(days: int.parse(dMatch.group(1)!));

  return Duration.zero;
}
