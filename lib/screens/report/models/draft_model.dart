import 'dart:convert';

import '../../../widgets/home/video_player_box.dart';

/// Status unggah draft laporan (FR-C2).
enum DraftStatus {
  /// Belum diunggah; menunggu dikirim (manual atau otomatis saat online).
  menunggu,

  /// Sedang dikirim ke server.
  mengunggah,

  /// Gagal diunggah; lihat [DraftModel.errorMessage].
  gagal,
}

extension DraftStatusLabel on DraftStatus {
  String get label {
    switch (this) {
      case DraftStatus.menunggu:
        return 'Menunggu';
      case DraftStatus.mengunggah:
        return 'Mengunggah';
      case DraftStatus.gagal:
        return 'Gagal';
    }
  }

  String get apiValue {
    switch (this) {
      case DraftStatus.menunggu:
        return 'pending';
      case DraftStatus.mengunggah:
        return 'uploading';
      case DraftStatus.gagal:
        return 'failed';
    }
  }
}

/// Model data representasi draft laporan KILAS UNAND (FR-C2, FR-C3, FR-C4).
///
/// Menyimpan laporan secara offline di perangkat (terisolasi per [userId])
/// beserta koordinat GPS dan salinan path media lokal sebelum diunggah ke server.
class DraftModel {
  DraftModel({
    required this.id,
    this.userId = '',
    this.title,
    this.description,
    this.selectedCategory = 'Kondisi Kampus',
    this.mediaPaths = const [],
    List<String>? mediaTypes,
    this.locationName,
    this.coordinates,
    this.latitude,
    this.longitude,
    this.status = DraftStatus.menunggu,
    this.errorMessage,
    this.retryCount = 0,
    required this.createdAt,
    required this.updatedAt,
  }) : mediaTypes = mediaTypes ??
            mediaPaths
                .map((p) => isVideoMedia(p) ? 'video' : 'image')
                .toList(growable: false);

  /// Identitas unik draft (misal: "draft-1718901234567").
  final String id;

  /// ID pemilik draft untuk mengisolasi draft per akun login.
  final String userId;

  /// Judul laporan.
  final String? title;

  /// Deskripsi / caption laporan.
  final String? description;

  /// Kategori isu yang dipilih: 'Kondisi Kampus' atau 'Informasi Penting'.
  final String selectedCategory;

  /// Path berkas media lokal permanen (maks. 5, maks. 1 video).
  final List<String> mediaPaths;

  /// Jenis tiap media ('image' / 'video') sejajar dengan [mediaPaths].
  final List<String> mediaTypes;

  /// Nama lokasi hasil reverse geocoding saat draft disimpan (null jika offline).
  final String? locationName;

  /// Koordinat ringkas GPS (format: "lat, lng").
  final String? coordinates;

  /// Nilai latitude GPS saat draft disimpan.
  final double? latitude;

  /// Nilai longitude GPS saat draft disimpan.
  final double? longitude;

  /// Status unggah draft.
  final DraftStatus status;

  /// Alasan gagal unggah terakhir (bila [status] = gagal).
  final String? errorMessage;

  /// Berapa kali draft sudah dicoba diunggah.
  final int retryCount;

  /// Waktu pembuatan awal draft.
  final DateTime createdAt;

  /// Waktu terakhir draft diubah atau disimpan ulang.
  final DateTime updatedAt;

  String get category => selectedCategory;
  String? get caption => description;

  /// Membuat salinan instans draft dengan modifikasi beberapa atribut.
  DraftModel copyWith({
    String? id,
    String? userId,
    String? title,
    String? description,
    String? selectedCategory,
    List<String>? mediaPaths,
    List<String>? mediaTypes,
    String? locationName,
    String? coordinates,
    double? latitude,
    double? longitude,
    DraftStatus? status,
    String? errorMessage,
    bool clearErrorMessage = false,
    int? retryCount,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    final nextPaths = mediaPaths ?? this.mediaPaths;
    final nextTypes = mediaTypes ??
        (mediaPaths != null
            ? nextPaths.map((p) => isVideoMedia(p) ? 'video' : 'image').toList()
            : this.mediaTypes);

    return DraftModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      description: description ?? this.description,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      mediaPaths: nextPaths,
      mediaTypes: nextTypes,
      locationName: locationName ?? this.locationName,
      coordinates: coordinates ?? this.coordinates,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      status: status ?? this.status,
      errorMessage: clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      retryCount: retryCount ?? this.retryCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Menghasilkan representasi judul yang aman ditampilkan di antarmuka pengguna.
  String get displayTitle {
    if (title != null && title!.trim().isNotEmpty) {
      return title!.trim();
    }
    return 'Draft Tanpa Judul';
  }

  /// Menghasilkan representasi cuplikan keterangan untuk card pratinjau.
  String get displayDescription {
    if (description != null && description!.trim().isNotEmpty) {
      return description!.trim();
    }
    return 'Belum ada keterangan laporan.';
  }

  /// Cek apakah draft memiliki lampiran media.
  bool get hasMedia => mediaPaths.isNotEmpty;

  /// Jumlah foto & video terlampir.
  int get videoCount => mediaPaths.where(isVideoMedia).length;
  int get photoCount => mediaPaths.length - videoCount;

  /// Ringkasan lampiran, misal "2 Foto • 1 Video".
  String get mediaSummary {
    final parts = <String>[
      if (photoCount > 0) '$photoCount Foto',
      if (videoCount > 0) '$videoCount Video',
    ];
    return parts.join(' • ');
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'title': title,
      'description': description,
      'selectedCategory': selectedCategory,
      'mediaPaths': mediaPaths,
      'mediaTypes': mediaTypes,
      'locationName': locationName,
      'coordinates': coordinates,
      'latitude': latitude,
      'longitude': longitude,
      'status': status.name,
      'errorMessage': errorMessage,
      'retryCount': retryCount,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  Map<String, dynamic> toJson() => toMap();

  factory DraftModel.fromMap(Map<String, dynamic> map) {
    DraftStatus parseStatus(dynamic raw) {
      final s = raw?.toString() ?? '';
      switch (s) {
        case 'mengunggah':
        case 'uploading':
          return DraftStatus.mengunggah;
        case 'gagal':
        case 'failed':
          return DraftStatus.gagal;
        default:
          return DraftStatus.menunggu;
      }
    }

    final paths = (map['mediaPaths'] as List?)
            ?.map((e) => e.toString())
            .where((p) => p.isNotEmpty)
            .toList() ??
        const <String>[];
    final types = (map['mediaTypes'] as List?)
        ?.map((e) => e.toString())
        .toList();

    return DraftModel(
      id: (map['id'] ?? '').toString(),
      userId: (map['userId'] ?? map['user_id'] ?? '').toString(),
      title: map['title'] as String?,
      description: map['description'] as String?,
      selectedCategory:
          (map['selectedCategory'] ?? map['category'] ?? 'Kondisi Kampus')
              .toString(),
      mediaPaths: paths,
      mediaTypes: types,
      locationName: map['locationName'] as String?,
      coordinates: map['coordinates'] as String?,
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      status: parseStatus(map['status']),
      errorMessage: map['errorMessage'] as String?,
      retryCount: (map['retryCount'] as num?)?.toInt() ?? 0,
      createdAt:
          DateTime.tryParse(map['createdAt']?.toString() ?? '') ?? DateTime.now(),
      updatedAt:
          DateTime.tryParse(map['updatedAt']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  factory DraftModel.fromJson(Map<String, dynamic> json) =>
      DraftModel.fromMap(json);

  /// Mengonversi [DraftModel] ke baris kolom tabel SQLite `drafts`.
  Map<String, dynamic> toSqlMap() {
    return {
      'id': id,
      'user_id': userId,
      'title': title,
      'description': description,
      'selected_category': selectedCategory,
      'media_paths': jsonEncode(mediaPaths),
      'media_types': jsonEncode(mediaTypes),
      'location_name': locationName,
      'coordinates': coordinates,
      'latitude': latitude,
      'longitude': longitude,
      'status': status.name,
      'error_message': errorMessage,
      'retry_count': retryCount,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
  }

  /// Membentuk [DraftModel] dari baris tabel SQLite `drafts`.
  factory DraftModel.fromSqlMap(Map<String, dynamic> row) {
    List<String> decodeStringList(dynamic raw) {
      if (raw is List) {
        return raw.map((e) => e.toString()).toList();
      }
      if (raw is String && raw.isNotEmpty) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is List) {
            return decoded.map((e) => e.toString()).toList();
          }
        } catch (_) {}
      }
      return const [];
    }

    return DraftModel.fromMap({
      'id': row['id'],
      'userId': row['user_id'],
      'title': row['title'],
      'description': row['description'],
      'selectedCategory': row['selected_category'],
      'mediaPaths': decodeStringList(row['media_paths']),
      'mediaTypes': decodeStringList(row['media_types']),
      'locationName': row['location_name'],
      'coordinates': row['coordinates'],
      'latitude': row['latitude'],
      'longitude': row['longitude'],
      'status': row['status'],
      'errorMessage': row['error_message'],
      'retryCount': row['retry_count'],
      'createdAt':
          DateTime.tryParse(row['created_at']?.toString() ?? '')
              ?.toLocal()
              .toIso8601String(),
      'updatedAt':
          DateTime.tryParse(row['updated_at']?.toString() ?? '')
              ?.toLocal()
              .toIso8601String(),
    });
  }
}
