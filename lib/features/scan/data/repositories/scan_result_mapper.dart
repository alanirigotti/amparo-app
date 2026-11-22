import 'dart:convert';

import '../../domain/entities/analysis_status.dart';
import '../../domain/entities/analysis_evidence.dart';
import '../../domain/entities/content_type.dart';
import '../../domain/entities/http_url.dart';
import '../../domain/entities/risk_level.dart';
import '../../domain/entities/risk_signal.dart';
import '../../domain/entities/scan_result.dart';
import '../services/content_classifier.dart';

class ScanResultMapper {
  const ScanResultMapper();

  Map<String, Object?> toMap(ScanResult result) => {
    'raw_value': result.rawValue,
    'normalized_url': result.normalizedUrl,
    // Compatibility columns retained because v1 declared them NOT NULL.
    // They are never used as classification for a v2 record.
    'risk_level': result.riskLevel?.name ?? 'unclassified',
    'score': result.score ?? 0,
    'analysis_status': result.analysisStatus.name,
    'content_type': result.contentType.name,
    'assessed_risk_level': result.riskLevel?.name,
    'assessed_score': result.score,
    'signals_json': jsonEncode(result.signals.map((s) => s.toJson()).toList()),
    'scanned_at': result.scannedAt.toIso8601String(),
    'was_opened': result.wasOpened ? 1 : 0,
    'evidence_json': result.evidence == null
        ? null
        : jsonEncode(result.evidence!.toJson()),
  };

  ScanResult fromMap(Map<String, Object?> map) {
    final raw = map['raw_value'] is String ? map['raw_value'] as String : '';
    final detected = const ContentClassifier().classify(raw);
    final legacy =
        map['analysis_status'] == null &&
        map['content_type'] == null &&
        map['assessed_risk_level'] == null &&
        map['assessed_score'] == null;
    var status = legacy
        ? detected.status
        : _enumValue(AnalysisStatus.values, map['analysis_status']);
    final type = legacy
        ? detected.type
        : _enumValue(ContentType.values, map['content_type']);
    final riskValue = map[legacy ? 'risk_level' : 'assessed_risk_level'];
    var risk = RiskLevel.fromDatabase(riskValue is String ? riskValue : null);
    final scoreValue = map[legacy ? 'score' : 'assessed_score'];
    int? score = scoreValue is int ? scoreValue : null;
    final normalized = map['normalized_url'] is String
        ? map['normalized_url'] as String
        : null;
    final date = map['scanned_at'] is String
        ? DateTime.tryParse(map['scanned_at'] as String)
        : null;
    var signals = <RiskSignal>[];
    var validSignals = true;
    try {
      final decoded = jsonDecode(map['signals_json'] as String) as List;
      for (final item in decoded) {
        final json = Map<String, Object?>.from(item as Map);
        if (json['code'] is! String ||
            json['title'] is! String ||
            json['explanation'] is! String ||
            json['points'] is! int ||
            (json['points'] as int) < 0) {
          throw const FormatException();
        }
        signals.add(RiskSignal.fromJson(json));
      }
    } catch (_) {
      validSignals = false;
    }
    final storedStatus = status;
    if (status == null ||
        type == null ||
        date == null ||
        !validSignals ||
        (status == AnalysisStatus.completed &&
            (type != ContentType.httpUrl ||
                detected.status != AnalysisStatus.completed ||
                normalized == null ||
                parseHttpUrl(normalized) == null ||
                parseHttpUrl(normalized).toString() !=
                    detected.url.toString() ||
                risk == null ||
                score == null ||
                score < 0 ||
                RiskLevel.fromScore(score) != risk ||
                signals.fold<int>(0, (sum, s) => sum + s.points) != score)) ||
        (!legacy &&
            status == AnalysisStatus.unsupported &&
            (detected.status != AnalysisStatus.unsupported ||
                type != detected.type))) {
      status = AnalysisStatus.inconclusive;
    }
    if (status != AnalysisStatus.completed) {
      risk = null;
      score = null;
      signals = [];
    }
    AnalysisEvidence? evidence;
    // Missing/invalid snapshots remain unavailable. Never infer execution from
    // signals, and never attach old evidence to a result downgraded above.
    if (map['evidence_json'] != null &&
        status == storedStatus &&
        type != null &&
        date != null &&
        validSignals) {
      try {
        final candidate = AnalysisEvidence.fromJson(
          Map<String, Object?>.from(
            jsonDecode(map['evidence_json'] as String) as Map,
          ),
        );
        if (candidate.matches(status, signals)) evidence = candidate;
      } on FormatException {
        // Corrupt JSON or an unsupported schema: preserve the stored result.
      } on TypeError {
        // Invalid field types are not evidence of phishing.
      } on ArgumentError {
        // Unknown enum values cannot be interpreted by this version.
      }
    }
    return ScanResult(
      id: map['id'] is int ? map['id'] as int : null,
      rawValue: raw,
      contentType: type ?? ContentType.unknown,
      analysisStatus: status,
      normalizedUrl: status == AnalysisStatus.completed ? normalized : null,
      riskLevel: risk,
      score: score,
      signals: List.unmodifiable(signals),
      scannedAt: date ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      wasOpened: map['was_opened'] == 1,
      evidence: evidence,
    );
  }

  T? _enumValue<T extends Enum>(List<T> values, Object? value) {
    for (final item in values) {
      if (item.name == value) return item;
    }
    return null;
  }
}
