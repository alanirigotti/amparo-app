import '../entities/scan_result.dart';
import '../repositories/scan_repository.dart';

class AnalyzeQrCodeUseCase {
  const AnalyzeQrCodeUseCase(this._repository);

  final ScanRepository _repository;

  Future<ScanResult> call(String rawValue) {
    return _repository.analyzeQrCode(rawValue);
  }
}
