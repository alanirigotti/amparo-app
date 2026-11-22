import 'analysis_evidence.dart';
import 'analysis_status.dart';
import 'content_type.dart';
import 'risk_level.dart';
import 'risk_signal.dart';
import 'scan_result.dart';

enum EvidenceAvailability { available, unavailable }

/// Read-only view over a result, avoiding a second copy of its classification.
/// Null execution details mean unknown, not "no checks" or "no risk".
class EvidenceReport {
  const EvidenceReport(this._result);

  final ScanResult _result;
  AnalysisStatus get analysisStatus => _result.analysisStatus;
  ContentType get contentType => _result.contentType;
  String get rawValue => _result.rawValue;
  String? get normalizedUrl => _result.normalizedUrl;
  List<RiskSignal> get signals => _result.signals;
  RiskLevel? get riskLevel => _result.riskLevel;
  int? get score => _result.score;
  DateTime get scannedAt => _result.scannedAt;
  AnalysisEvidence? get details => _result.evidence;
  EvidenceAvailability get availability => details == null
      ? EvidenceAvailability.unavailable
      : EvidenceAvailability.available;
}
