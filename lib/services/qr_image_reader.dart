import 'package:mobile_scanner/mobile_scanner.dart';

abstract final class QrImageReader {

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
