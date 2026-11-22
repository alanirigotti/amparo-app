import 'analysis_status.dart';
import 'risk_signal.dart';

/// Scope actually reached, not a claim of trust in the destination.
enum EvidenceScope { contentClassification, localUrlStructure }

enum RuleOutcome { signalDetected, noSignalDetected, notExecuted }

/// These checks are outside the MVP and never contribute risk points.
enum UnperformedCheck {
  externalReputation,
  domainAge,
  pageContent,
  redirects,
  dynamicNavigation,
  institutionIdentity,
  cryptographicAuthenticity,
}

class RuleEvidence {
  const RuleEvidence({required this.ruleCode, required this.outcome});

  /// References RiskSignal.code when outcome is signalDetected.
  final String ruleCode;
  final RuleOutcome outcome;

  Map<String, Object> toJson() => {
    'rule_code': ruleCode,
    'outcome': outcome.name,
  };
}

/// Immutable execution snapshot. Status, input, signals, score and date remain
/// in ScanResult; no historical execution is inferred from missing signals.
class AnalysisEvidence {
  AnalysisEvidence({
    required this.scope,
    required this.ruleSetVersion,
    required Iterable<RuleEvidence> rules,
    required Iterable<UnperformedCheck> unperformedChecks,
  }) : rules = List.unmodifiable(rules),
       unperformedChecks = List.unmodifiable(unperformedChecks);

  final EvidenceScope scope;
  final String ruleSetVersion;
  final List<RuleEvidence> rules;
  final List<UnperformedCheck> unperformedChecks;

  Iterable<RuleEvidence> get executedRules =>
      rules.where((rule) => rule.outcome != RuleOutcome.notExecuted);
  Iterable<RuleEvidence> get unexecutedRules =>
      rules.where((rule) => rule.outcome == RuleOutcome.notExecuted);

  /// Checks internal consistency only; never reruns rules or consults today's
  /// rule catalogue, which may differ from the stored version.
  bool matches(AnalysisStatus status, List<RiskSignal> signals) {
    if (ruleSetVersion.trim().isEmpty ||
        rules.isEmpty ||
        rules.any((rule) => rule.ruleCode.trim().isEmpty) ||
        rules.map((rule) => rule.ruleCode).toSet().length != rules.length ||
        unperformedChecks.toSet().length != unperformedChecks.length) {
      return false;
    }
    if (status != AnalysisStatus.completed) {
      return scope == EvidenceScope.contentClassification &&
          executedRules.isEmpty &&
          signals.isEmpty;
    }
    if (scope != EvidenceScope.localUrlStructure ||
        unexecutedRules.isNotEmpty) {
      return false;
    }
    final detected = rules
        .where((rule) => rule.outcome == RuleOutcome.signalDetected)
        .map((rule) => rule.ruleCode)
        .toList();
    return detected.length == signals.length &&
        Iterable<int>.generate(
          detected.length,
        ).every((index) => detected[index] == signals[index].code);
  }

  Map<String, Object> toJson() => {
    'schema_version': 1,
    'scope': scope.name,
    'rule_set_version': ruleSetVersion,
    'rules': rules.map((rule) => rule.toJson()).toList(),
    'unperformed_checks': unperformedChecks.map((check) => check.name).toList(),
  };

  factory AnalysisEvidence.fromJson(Map<String, Object?> json) {
    if (json['schema_version'] != 1) {
      throw const FormatException('Unsupported evidence schema');
    }
    return AnalysisEvidence(
      scope: EvidenceScope.values.byName(json['scope'] as String),
      ruleSetVersion: json['rule_set_version'] as String,
      rules: (json['rules'] as List).map((item) {
        final rule = Map<String, Object?>.from(item as Map);
        return RuleEvidence(
          ruleCode: rule['rule_code'] as String,
          outcome: RuleOutcome.values.byName(rule['outcome'] as String),
        );
      }),
      unperformedChecks: (json['unperformed_checks'] as List).map(
        (check) => UnperformedCheck.values.byName(check as String),
      ),
    );
  }
}
