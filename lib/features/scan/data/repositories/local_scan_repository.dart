import '../../domain/entities/scan_result.dart';
import '../../domain/repositories/scan_repository.dart';
import '../services/phishing_heuristic_service.dart';

/// Runs the local heuristics only. No result is written to the device, so a
/// new profile name never sees what an earlier one read.
class LocalScanRepository implements ScanRepository {
  const LocalScanRepository(this._heuristicService);

  final PhishingHeuristicService _heuristicService;

  @override
  Future<ScanResult> analyzeQrCode(String rawValue) async =>
      _heuristicService.analyze(rawValue);
}
