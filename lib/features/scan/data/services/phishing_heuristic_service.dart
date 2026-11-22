import '../rules/heuristic_rule.dart';
import '../rules/no_https_rule.dart';
import '../rules/ip_address_rule.dart';
import '../rules/punycode_rule.dart';
import '../rules/shortener_rule.dart';
import '../rules/at_character_rule.dart';
import '../rules/many_subdomains_rule.dart';
import '../rules/unusual_port_rule.dart';
import '../rules/sensitive_terms_rule.dart';
import '../rules/long_url_rule.dart';
import '../rules/encoded_parts_rule.dart';
import '../../domain/entities/analysis_status.dart';
import '../../domain/entities/analysis_evidence.dart';
import '../../domain/entities/content_type.dart';
import '../../domain/entities/risk_level.dart';
import '../../domain/entities/risk_signal.dart';
import '../../domain/entities/scan_result.dart';
import 'content_classifier.dart';

class PhishingHeuristicService {
  const PhishingHeuristicService();

  // Increment when rules, weights, order or classification thresholds change.
  static const ruleSetVersion = 'amparo-url-heuristics/1';

  static const _unperformedChecks = [
    UnperformedCheck.externalReputation,
    UnperformedCheck.domainAge,
    UnperformedCheck.pageContent,
    UnperformedCheck.redirects,
    UnperformedCheck.dynamicNavigation,
    UnperformedCheck.institutionIdentity,
    UnperformedCheck.cryptographicAuthenticity,
  ];

  // Preserve the historical emission order used by the UI and stored signals.
  static const List<HeuristicRule> _rules = [
    NoHttpsRule(),
    IpAddressRule(),
    PunycodeRule(),
    ShortenerRule(),
    AtCharacterRule(),
    ManySubdomainsRule(),
    UnusualPortRule(),
    SensitiveTermsRule(),
    LongUrlRule(),
    EncodedPartsRule(),
  ];

  ScanResult analyze(String rawValue, {DateTime? now}) {
    final trimmed = rawValue.trim();
    final content = const ContentClassifier().classify(rawValue);
    if (content.status != AnalysisStatus.completed) {
      return ScanResult(
        rawValue: rawValue,
        contentType: content.type,
        analysisStatus: content.status,
        normalizedUrl: null,
        riskLevel: null,
        score: null,
        signals: const [],
        scannedAt: now ?? DateTime.now(),
        evidence: AnalysisEvidence(
          scope: EvidenceScope.contentClassification,
          ruleSetVersion: ruleSetVersion,
          rules: _rules.map(
            (rule) => RuleEvidence(
              ruleCode: rule.code,
              outcome: RuleOutcome.notExecuted,
            ),
          ),
          unperformedChecks: _unperformedChecks,
        ),
      );
    }
    final context = UrlContext(uri: content.url!, rawValue: trimmed);
    final signals = <RiskSignal>[];
    final checks = <RuleEvidence>[];
    for (final rule in _rules) {
      final signal = rule.evaluate(context);
      checks.add(
        RuleEvidence(
          ruleCode: rule.code,
          outcome: signal == null
              ? RuleOutcome.noSignalDetected
              : RuleOutcome.signalDetected,
        ),
      );
      if (signal != null) signals.add(signal);
    }
    final normalized = context.uri.toString();
    return _result(rawValue, normalized, signals, checks, now);
  }

  ScanResult _result(
    String rawValue,
    String? normalizedUrl,
    List<RiskSignal> signals,
    List<RuleEvidence> checks,
    DateTime? now,
  ) {
    final score = signals.fold<int>(0, (sum, signal) => sum + signal.points);
    return ScanResult(
      rawValue: rawValue,
      contentType: ContentType.httpUrl,
      analysisStatus: AnalysisStatus.completed,
      normalizedUrl: normalizedUrl,
      riskLevel: RiskLevel.fromScore(score),
      score: score,
      signals: List.unmodifiable(signals),
      scannedAt: now ?? DateTime.now(),
      evidence: AnalysisEvidence(
        scope: EvidenceScope.localUrlStructure,
        ruleSetVersion: ruleSetVersion,
        rules: checks,
        unperformedChecks: _unperformedChecks,
      ),
    );
  }
}
