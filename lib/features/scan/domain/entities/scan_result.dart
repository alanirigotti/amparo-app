import 'analysis_status.dart';
import 'analysis_evidence.dart';
import 'content_type.dart';
import 'evidence_report.dart';
import 'http_url.dart';
import 'risk_level.dart';
import 'risk_signal.dart';

class ScanResult {
  const ScanResult({
    this.id,
    required this.rawValue,
    required this.analysisStatus,
    required this.contentType,
    required this.normalizedUrl,
    required RiskLevel? riskLevel,
    required int? score,
    required this.signals,
    required this.scannedAt,
    this.wasOpened = false,
    this.evidence,
  }) : riskLevel = analysisStatus == AnalysisStatus.completed
           ? riskLevel
           : null,
       score = analysisStatus == AnalysisStatus.completed ? score : null;

  final int? id;
  final String rawValue;
  final AnalysisStatus analysisStatus;
  final ContentType contentType;
  final String? normalizedUrl;
  final RiskLevel? riskLevel;
  final int? score;
  final List<RiskSignal> signals;
  final DateTime scannedAt;
  final bool wasOpened;
  // Null for legacy records or unavailable/invalid execution details.
  final AnalysisEvidence? evidence;
  EvidenceReport get evidenceReport => EvidenceReport(this);

  bool get canOpen =>
      analysisStatus == AnalysisStatus.completed &&
      contentType == ContentType.httpUrl &&
      (riskLevel == RiskLevel.low || riskLevel == RiskLevel.medium) &&
      score != null &&
      score! >= 0 &&
      RiskLevel.fromScore(score!) == riskLevel &&
      normalizedUrl != null &&
      parseHttpUrl(normalizedUrl!) != null;

  ScanResult copyWith({int? id, bool? wasOpened}) {
    return ScanResult(
      id: id ?? this.id,
      rawValue: rawValue,
      analysisStatus: analysisStatus,
      contentType: contentType,
      normalizedUrl: normalizedUrl,
      riskLevel: riskLevel,
      score: score,
      signals: signals,
      scannedAt: scannedAt,
      wasOpened: wasOpened ?? this.wasOpened,
      evidence: evidence,
    );
  }
}
