import 'package:mobile_scanner/mobile_scanner.dart';

/// Membaca kode QR dari berkas gambar di perangkat.
abstract final class QrImageReader {
  /// Isi setiap kode QR pada gambar [path]; kosong jika tidak ada kode QR, dan
  /// null untuk kode yang isinya tidak terbaca.
  static Future<List<String?>> read(String path) async {
    final controller = MobileScannerController(autoStart: false);
    try {
      final capture = await controller.analyzeImage(path);
      return [...?capture?.barcodes.map((barcode) => barcode.rawValue)];
    } finally {
      await controller.dispose();
    }
  }
}
