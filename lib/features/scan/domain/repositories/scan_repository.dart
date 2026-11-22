import '../entities/scan_result.dart';

/// Analyzes scanned content. Nothing is stored: results live only on screen.
abstract interface class ScanRepository {
  Future<ScanResult> analyzeQrCode(String rawValue);
}
