import 'dart:convert';

import 'package:amparo/features/scan/data/repositories/scan_result_mapper.dart';
import 'package:amparo/features/scan/data/services/phishing_heuristic_service.dart';
import 'package:amparo/features/scan/domain/entities/analysis_evidence.dart';
import 'package:amparo/features/scan/domain/entities/analysis_status.dart';
import 'package:amparo/features/scan/domain/entities/content_type.dart';
import 'package:amparo/features/scan/domain/entities/evidence_report.dart';
import 'package:amparo/features/scan/domain/entities/risk_level.dart';
import 'package:flutter_test/flutter_test.dart';

import 'analysis_result_test.dart' show pixPayload;

const ruleCodes = [
  'no_https',
  'ip_address',
  'punycode',
  'shortener',
  'at_character',
  'many_subdomains',
  'unusual_port',
  'sensitive_terms',
  'long_url',
  'encoded_parts',
];

void main() {
  const service = PhishingHeuristicService();
  const mapper = ScanResultMapper();
  final now = DateTime.utc(2026, 10, 19);

  for (final (url, codes, score, risk) in [
    ('https://example.com', <String>[], 0, RiskLevel.low),
    ('http://example.com', ['no_https'], 2, RiskLevel.medium),
    (
      'http://192.168.0.1/login',
      ['no_https', 'ip_address', 'sensitive_terms'],
      6,
      RiskLevel.high,
    ),
  ]) {
    test('execution snapshot and classification: $url', () {
      final result = service.analyze(url, now: now);
      final report = result.evidenceReport;
      final evidence = report.details!;
      expect(report.availability, EvidenceAvailability.available);
      expect(report.analysisStatus, AnalysisStatus.completed);
      expect(report.contentType, ContentType.httpUrl);
      expect(report.rawValue, url);
      expect(report.normalizedUrl, result.normalizedUrl);
      expect(report.scannedAt, now);
      expect(report.signals, same(result.signals));
      expect(report.score, score);
      expect(report.riskLevel, risk);
      expect(evidence.scope, EvidenceScope.localUrlStructure);
      expect(evidence.rules.map((r) => r.ruleCode), ruleCodes);
      expect(evidence.executedRules, hasLength(10));
      expect(evidence.unexecutedRules, isEmpty);
      expect(evidence.matches(result.analysisStatus, result.signals), isTrue);
      for (final rule in evidence.rules) {
        expect(
          rule.outcome,
          codes.contains(rule.ruleCode)
              ? RuleOutcome.signalDetected
              : RuleOutcome.noSignalDetected,
        );
      }
      expect(report.signals.map((s) => s.code), codes);
      expect(report.signals.fold<int>(0, (sum, s) => sum + s.points), score);
    });
  }

  for (final (raw, status, type) in [
    ('login password', AnalysisStatus.unsupported, ContentType.text),
    (
      'ftp://user@192.168.0.1/login',
      AnalysisStatus.unsupported,
      ContentType.unsupportedScheme,
    ),
    (pixPayload, AnalysisStatus.unsupported, ContentType.pix),
    ('', AnalysisStatus.inconclusive, ContentType.unknown),
    (
      'https://example.com:99999/login',
      AnalysisStatus.inconclusive,
      ContentType.unknown,
    ),
  ]) {
    test('ineligible content records skipped rules: $raw', () {
      final result = service.analyze(raw, now: now);
      final evidence = result.evidence!;
      expect(result.analysisStatus, status);
      expect(result.contentType, type);
      expect(evidence.scope, EvidenceScope.contentClassification);
      expect(evidence.rules.map((r) => r.ruleCode), ruleCodes);
      expect(evidence.executedRules, isEmpty);
      expect(evidence.unexecutedRules, hasLength(10));
      expect(result.signals, isEmpty);
      expect(result.score, isNull);
      expect(result.riskLevel, isNull);
      expect(result.canOpen, isFalse);
      expect(evidence.matches(status, result.signals), isTrue);
    });
  }

  test('all seven technical limits remain separate from risk signals', () {
    for (final raw in [
      'https://example.com',
      'http://example.com',
      '',
      pixPayload,
    ]) {
      final result = service.analyze(raw);
      expect(result.evidence!.unperformedChecks, [
        UnperformedCheck.externalReputation,
        UnperformedCheck.domainAge,
        UnperformedCheck.pageContent,
        UnperformedCheck.redirects,
        UnperformedCheck.dynamicNavigation,
        UnperformedCheck.institutionIdentity,
        UnperformedCheck.cryptographicAuthenticity,
      ]);
      expect(result.signals.every((s) => ruleCodes.contains(s.code)), isTrue);
    }
    // HTTPS absence-of-signal is not a certificate/identity check.
    expect(service.analyze('https://example.com').score, 0);
  });

  test('each of the ten emitted signals references its executed rule', () {
    final urls = [
      'http://example.com',
      'https://192.168.0.1',
      'https://xn--exemplo-9ta.com',
      'https://bit.ly/x',
      'https://user@example.com',
      'https://a.b.c.example.com',
      'https://example.com:8443',
      'https://example.com/login',
      'https://example.com/${'a' * 130}',
      'https://example.com/%20%20%20%20',
    ];
    for (var i = 0; i < urls.length; i++) {
      final result = service.analyze(urls[i]);
      final evidence = result.evidence!;
      final detected = evidence.rules
          .where((r) => r.outcome == RuleOutcome.signalDetected)
          .single;
      expect(detected.ruleCode, ruleCodes[i]);
      expect(detected.ruleCode, result.signals.single.code);
      expect(
        evidence.rules.where((r) => r.outcome == RuleOutcome.noSignalDetected),
        hasLength(9),
      );
      expect(evidence.matches(result.analysisStatus, result.signals), isTrue);
    }
  });

  test('snapshot cannot claim executed rules for unsupported content', () {
    final row = mapper.toMap(service.analyze(pixPayload, now: now))
      ..['evidence_json'] = jsonEncode(
        service.analyze('https://example.com').evidence!.toJson(),
      );
    final result = mapper.fromMap(row);
    expect(result.analysisStatus, AnalysisStatus.unsupported);
    expect(result.evidence, isNull);
    expect(result.score, isNull);
    expect(result.canOpen, isFalse);
  });

  test(
    'duplicate rules and limitations cannot be accepted as execution details',
    () {
      final result = service.analyze('http://example.com');
      final original = result.evidence!;
      for (final evidence in [
        AnalysisEvidence(
          scope: original.scope,
          ruleSetVersion: original.ruleSetVersion,
          rules: [...original.rules, original.rules.first],
          unperformedChecks: original.unperformedChecks,
        ),
        AnalysisEvidence(
          scope: original.scope,
          ruleSetVersion: original.ruleSetVersion,
          rules: original.rules,
          unperformedChecks: [
            ...original.unperformedChecks,
            original.unperformedChecks.first,
          ],
        ),
      ]) {
        expect(
          evidence.matches(result.analysisStatus, result.signals),
          isFalse,
        );
      }
      final row = mapper.toMap(service.analyze('https://', now: now))
        ..['content_type'] = 'unknown_type';
      expect(mapper.fromMap(row).evidence, isNull);
    },
  );

  test('rule version is explicit and snapshots survive copyWith immutably', () {
    final result = service.analyze('https://example.com');
    expect(PhishingHeuristicService.ruleSetVersion, 'amparo-url-heuristics/1');
    expect(result.evidence!.ruleSetVersion, 'amparo-url-heuristics/1');
    expect(
      result.copyWith(id: 7, wasOpened: true).evidence,
      same(result.evidence),
    );
    expect(() => result.evidence!.rules.clear(), throwsUnsupportedError);
    expect(
      () => result.evidence!.unperformedChecks.clear(),
      throwsUnsupportedError,
    );
  });

  test('JSON and mapper round-trips retain the whole snapshot and result', () {
    for (final raw in [
      'https://example.com',
      'http://192.168.0.1/login',
      pixPayload,
      'https://',
    ]) {
      final result = service.analyze(raw, now: now);
      final json = result.evidence!.toJson();
      final restored = AnalysisEvidence.fromJson(
        Map<String, Object?>.from(jsonDecode(jsonEncode(json)) as Map),
      );
      expect(restored.toJson(), json);
      final mapped = mapper.fromMap(mapper.toMap(result));
      expect(mapped.evidence!.toJson(), json);
      expect(mapped.analysisStatus, result.analysisStatus);
      expect(mapped.contentType, result.contentType);
      expect(mapped.score, result.score);
      expect(mapped.riskLevel, result.riskLevel);
      expect(mapped.scannedAt, now);
      expect(mapped.canOpen, result.canOpen);
    }
  });

  test(
    'v1/v2 records do not acquire execution details from stored signals',
    () {
      final row = mapper.toMap(service.analyze('http://example.com', now: now))
        ..remove('evidence_json');
      for (final legacy in [false, true]) {
        if (legacy) {
          for (final key in [
            'analysis_status',
            'content_type',
            'assessed_risk_level',
            'assessed_score',
          ]) {
            row.remove(key);
          }
        }
        final result = mapper.fromMap(row);
        expect(
          result.evidenceReport.availability,
          EvidenceAvailability.unavailable,
        );
        expect(result.evidence, isNull);
        expect(result.score, 2);
        expect(result.signals.single.code, 'no_https');
        expect(result.canOpen, isTrue);
      }
    },
  );

  test(
    'stored rule version and catalogue are not replaced by current rules',
    () {
      final row = mapper.toMap(
        service.analyze('https://example.com', now: now),
      );
      final snapshot = AnalysisEvidence(
        scope: EvidenceScope.localUrlStructure,
        ruleSetVersion: 'historical-catalogue/0',
        rules: const [
          RuleEvidence(
            ruleCode: 'historical_rule',
            outcome: RuleOutcome.noSignalDetected,
          ),
        ],
        unperformedChecks: const [UnperformedCheck.pageContent],
      );
      row['evidence_json'] = jsonEncode(snapshot.toJson());
      expect(mapper.fromMap(row).evidence!.toJson(), snapshot.toJson());
    },
  );

  test(
    'malformed or inconsistent evidence is unavailable, not a risk signal',
    () {
      final source = service.analyze('http://example.com', now: now);
      final valid = source.evidence!.toJson();
      for (final invalid in <Object?>[
        'broken JSON',
        '[]',
        '{}',
        42,
        jsonEncode({...valid, 'schema_version': 99}),
        jsonEncode({...valid, 'scope': 'unknown'}),
        jsonEncode({...valid, 'scope': 'contentClassification'}),
        jsonEncode({...valid, 'rule_set_version': ''}),
        jsonEncode({...valid, 'rules': []}),
        jsonEncode({
          ...valid,
          'rules': [
            {'rule_code': 'no_https', 'outcome': 'noSignalDetected'},
          ],
        }),
        jsonEncode({
          ...valid,
          'rules': [
            {'rule_code': 'no_https', 'outcome': 'notExecuted'},
          ],
        }),
        jsonEncode({
          ...valid,
          'rules': [
            {'rule_code': 'no_https', 'outcome': 'unknown'},
          ],
        }),
        jsonEncode({
          ...valid,
          'rules': [valid['rules'], valid['rules']],
        }),
        jsonEncode({
          ...valid,
          'unperformed_checks': ['unknown'],
        }),
      ]) {
        final row = mapper.toMap(source)..['evidence_json'] = invalid;
        final result = mapper.fromMap(row);
        expect(result.evidence, isNull, reason: '$invalid');
        expect(result.score, 2);
        expect(result.riskLevel, RiskLevel.medium);
        expect(result.canOpen, isTrue);
      }
    },
  );

  test('inconsistent stored result cannot retain an execution snapshot', () {
    final row = mapper.toMap(service.analyze('http://example.com', now: now))
      ..['assessed_score'] = 9;
    final result = mapper.fromMap(row);
    expect(result.analysisStatus, AnalysisStatus.inconclusive);
    expect(result.evidence, isNull);
    expect(result.canOpen, isFalse);
  });
}
