import 'package:flutter/foundation.dart';

import '../../../services/qr_image_reader.dart';
import '../../../services/user_api_service.dart';
import '../../../utils/command.dart';
import '../../../utils/profile_link.dart';
import '../../../utils/result.dart';
import '../data/campus_user_repository.dart';
import '../data/campus_users_data.dart';

/// Jenis hasil pemindaian; menentukan ikon dan warna kartu hasil.
enum QrScanStatus {
  found,
  notKilasQr,
  userNotFound,
  offline,
  lookupFailed,
  noQrInImage,
  emptyQr,
  unreadableImage,
}

/// Hasil satu kali pemindaian QR yang siap ditampilkan.
class QrScanResult {
  const QrScanResult(this.status, this.title, this.message, {this.user});

  final QrScanStatus status;
  final String title;
  final String message;

  /// Pemilik QR; hanya terisi jika [status] adalah [QrScanStatus.found].
  final CampusUserItem? user;
}

/// State tab "Pindai QR" (FR-B5). Username pada QR selalu diperiksa ke server
/// sebelum Profil Publik dapat dibuka.
class QrScanViewModel extends ChangeNotifier {
  QrScanViewModel({
    this._users = CampusUserRepository.instance,
    this._readImage = QrImageReader.read,
  });

  final CampusUserRepository _users;
  final Future<List<String?>> Function(String path) _readImage;
  bool _disposed = false;

  bool _isProcessing = false;
  QrScanResult? _result;

  /// Command anti-double-tap untuk pemindaian teks QR dari kamera.
  late final Command1<QrScanResult, String> scanTextCommand =
      Command1<QrScanResult, String>(_scanTextResult);

  /// Command anti-double-tap untuk pemindaian gambar QR dari galeri.
  late final Command1<QrScanResult, String> scanImageCommand =
      Command1<QrScanResult, String>(_scanImageResult);

  bool get isProcessing =>
      _isProcessing || scanTextCommand.running || scanImageCommand.running;
  QrScanResult? get result => _result;

  Future<Result<QrScanResult>> _scanTextResult(String raw) async {
    final res = await scanText(raw);
    return res.status == QrScanStatus.found
        ? Result.ok(res)
        : Result.error(Exception(res.title));
  }

  Future<Result<QrScanResult>> _scanImageResult(String path) async {
    final res = await scanImage(path);
    return res.status == QrScanStatus.found
        ? Result.ok(res)
        : Result.error(Exception(res.title));
  }

  /// Memproses teks QR dari kamera.
  Future<QrScanResult> scanText(String raw) => _run(() => _lookup(raw));

  /// Memproses gambar dari galeri. Jika ada beberapa kode QR, yang berisi
  /// tautan profil KILAS didahulukan.
  Future<QrScanResult> scanImage(String path) => _run(() async {
    try {
      final codes = await _readImage(path);
      if (codes.isEmpty) {
        return const QrScanResult(
          QrScanStatus.noQrInImage,
          'Kode QR Tidak Ditemukan',
          'Gambar yang Anda pilih tidak memuat kode QR. Pastikan memilih foto atau tangkapan layar yang memuat kode QR profil KILAS yang jelas.',
        );
      }
      final values = codes.whereType<String>();
      final raw =
          values
              .where((value) => ProfileLink.usernameFrom(value) != null)
              .firstOrNull ??
          values.firstOrNull;
      if (raw == null || raw.trim().isEmpty) {
        return const QrScanResult(
          QrScanStatus.emptyQr,
          'Kode QR Kosong',
          'Kode QR pada gambar tidak memiliki data atau teks yang dapat dibaca.',
        );
      }
      return await _lookup(raw.trim());
    } catch (_) {
      return _unreadableImage;
    }
  });

  static const QrScanResult _unreadableImage = QrScanResult(
    QrScanStatus.unreadableImage,
    'Gagal Memproses Gambar',
    'Gambar belum dapat dibaca. Coba pilih gambar QR yang lebih jelas.',
  );

  /// Dipanggil saat galeri gagal memberikan gambar.
  void reportUnreadableImage() {
    _result = _unreadableImage;
    notifyListeners();
  }

  /// Menutup kartu hasil.
  void clearResult() {
    _result = null;
    notifyListeners();
  }

  Future<QrScanResult> _run(Future<QrScanResult> Function() scan) async {
    _isProcessing = true;
    _result = null;
    notifyListeners();
    final result = await scan();
    if (_disposed) return result;
    _isProcessing = false;
    _result = result;
    notifyListeners();
    return result;
  }

  Future<QrScanResult> _lookup(String raw) async {
    final username = ProfileLink.usernameFrom(raw);
    if (username == null) {
      return const QrScanResult(
        QrScanStatus.notKilasQr,
        'Bukan QR Profil KILAS',
        'Gunakan QR profil dari KILAS dengan tautan https://kilas.app/u/username.',
      );
    }
    return switch (await _users.lookup(username)) {
      UserLookupSuccess(:final user) => QrScanResult(
        QrScanStatus.found,
        'Profil Ditemukan',
        '${user.name} (${user.displayUsername})',
        user: user,
      ),
      UserLookupNotFound(:final username) => QrScanResult(
        QrScanStatus.userNotFound,
        'Mahasiswa Tidak Terdaftar',
        'Kode QR valid, namun akun @$username tidak ditemukan di database KILAS.',
      ),
      UserLookupNetworkError(:final message) => QrScanResult(
        QrScanStatus.offline,
        'Koneksi Backend Terputus',
        message,
      ),
      UserLookupError(:final message) => QrScanResult(
        QrScanStatus.lookupFailed,
        'Validasi Gagal',
        message,
      ),
    };
  }

  @override
  void dispose() {
    _disposed = true;
    scanTextCommand.dispose();
    scanImageCommand.dispose();
    super.dispose();
  }
}
