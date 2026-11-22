import 'package:amparo/features/scan/data/services/phishing_heuristic_service.dart';
import 'package:amparo/features/scan/domain/entities/analysis_status.dart';
import 'package:amparo/features/scan/domain/entities/risk_level.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/legacy_phishing_heuristic_service.dart';

void main() {
  const service = PhishingHeuristicService();
  const legacy = LegacyPhishingHeuristicService();
  final now = DateTime.utc(2026, 10, 19);

  test('valid URL corpus matches frozen pre-refactoring behavior', () {
    final urls = <String>[
      '  HTTPS://EXAMPLE.COM  ',
      'https://éxample.com',
      'https://[2001:db8::1]/login',
      'https://999.999.999.999',
      'https://a..b.example.com',
      'https://example.com/path@value',
      'https://example.com/%40',
      'https://example.com/LOGIN/banco/bank/account',
      for (final scheme in ['http', 'https'])
        for (final host in [
          'example.com',
          '192.168.0.1',
          'xn--exemplo-9ta.com',
          'bit.ly',
          'a.b.c.example.com',
          'a.xn--exemplo.b.c.com',
        ])
          for (final port in ['', ':80', ':443', ':8443'])
            for (final path in [
              '',
              '/login',
              '/%61%62%63%64',
              '/${'a' * 121}',
              '/login@%20%20%20%20${'a' * 121}',
            ])
              '$scheme://$host$port$path',
    ];
    for (final url in urls) {
      final before = legacy.analyze(url, now: now);
      final after = service.analyze(url, now: now);
      expect(before.analysisStatus, AnalysisStatus.completed, reason: url);
      expect(
        after.signals.map((s) => s.toJson()).toList(),
        before.signals.map((s) => s.toJson()).toList(),
        reason: url,
      );
      expect(after.score, before.score, reason: url);
      expect(after.riskLevel, before.riskLevel, reason: url);
      expect(after.canOpen, before.canOpen, reason: url);
      expect(after.analysisStatus, before.analysisStatus, reason: url);
      expect(after.contentType, before.contentType, reason: url);
      expect(after.normalizedUrl, before.normalizedUrl, reason: url);
      expect(after.rawValue, url);
      expect(after.scannedAt, now);
    }
  });

  test('scores 0 through 4 retain classification and opening thresholds', () {
    final urls = [
      'https://example.com',
      'https://example.com/login',
      'http://example.com',
      'http://example.com/login',
      'http://example.com:8443',
    ];
    for (var score = 0; score < urls.length; score++) {
      final result = service.analyze(urls[score]);
      expect(result.score, score);
      expect(
        result.riskLevel,
        [
          RiskLevel.low,
          RiskLevel.low,
          RiskLevel.medium,
          RiskLevel.medium,
          RiskLevel.high,
        ][score],
      );
      expect(result.canOpen, score < 4);
    }
  });

  test('combined rules preserve emission order and immutable results', () {
    final result = service.analyze(
      'http://user@a.xn--exemplo.b.c.com:8443/login%20%20%20%20${'a' * 121}',
    );
    expect(result.signals.map((s) => s.code), [
      'no_https',
      'punycode',
      'at_character',
      'many_subdomains',
      'unusual_port',
      'sensitive_terms',
      'long_url',
      'encoded_parts',
    ]);
    expect(result.score, 15);
    expect(() => result.signals.clear(), throwsUnsupportedError);
  });

  test(
    'unsupported and inconclusive content never receives heuristic signals',
    () {
      for (final input in [
        '',
        'https://',
        'https://example.com:99999/login',
        'ftp://user@192.168.0.1/login',
        'login password pix',
        '00020126360014br.gov.bcb.pix0114chave-exemplo!6304ABCD',
      ]) {
        final before = legacy.analyze(input, now: now);
        final after = service.analyze(input, now: now);
        expect(after.analysisStatus, before.analysisStatus);
        expect(after.contentType, before.contentType);
        expect(after.score, isNull);
        expect(after.riskLevel, isNull);
        expect(after.signals, isEmpty);
        expect(after.normalizedUrl, isNull);
        expect(after.canOpen, isFalse);
      }
    },
  );
}
