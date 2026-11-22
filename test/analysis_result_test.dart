import 'package:amparo/features/scan/data/services/phishing_heuristic_service.dart';
import 'package:amparo/features/scan/domain/entities/analysis_status.dart';
import 'package:amparo/features/scan/domain/entities/content_type.dart';
import 'package:amparo/features/scan/domain/entities/risk_level.dart';
import 'package:amparo/features/scan/domain/entities/scan_result.dart';
import 'package:flutter_test/flutter_test.dart';

// Structural example only: deliberately no claim of a valid payment or CRC.
const pixPayload = '00020126360014br.gov.bcb.pix0114chave-exemplo!6304ABCD';

void main() {
  const service = PhishingHeuristicService();
  for (final value in [
    '',
    '  ',
    'https://',
    'https:/example.com',
    'https://[xyz',
    'https://example.com:abc',
    'https://example.com:99999',
    'https://exa mple.com',
    'https://exa%20mple.com',
    'https://example.com/%zz',
  ]) {
    test('entrada inconclusiva: "$value"', () {
      final result = service.analyze(value);
      expect(result.analysisStatus, AnalysisStatus.inconclusive);
      expect(result.riskLevel, isNull);
      expect(result.score, isNull);
      expect(result.signals, isEmpty);
      expect(result.canOpen, isFalse);
    });
  }

  test('HTTP mantém peso 2 e atenção; HTTPS mantém zero', () {
    final http = service.analyze('http://example.com');
    expect(http.analysisStatus, AnalysisStatus.completed);
    expect(http.contentType, ContentType.httpUrl);
    expect(http.score, 2);
    expect(http.riskLevel, RiskLevel.medium);
    expect(http.canOpen, isTrue);
    expect(service.analyze('https://example.com').score, 0);
  });

  test('preserva URLs internacionais e normalização do esquema HTTPS', () {
    for (final url in [
      'https://exemplo.com.br',
      'HTTPS://EXAMPLE.COM',
      'https://éxample.com',
    ]) {
      final result = service.analyze(url);
      expect(result.analysisStatus, AnalysisStatus.completed);
      expect(result.score, 0);
      expect(result.canOpen, isTrue);
    }
  });

  test('preserva entrada recebida, normaliza separadamente e mantém data', () {
    final now = DateTime.utc(2026, 10, 12);
    final result = service.analyze('  https://EXAMPLE.com  ', now: now);
    expect(result.rawValue, '  https://EXAMPLE.com  ');
    expect(result.normalizedUrl, 'https://example.com');
    expect(result.scannedAt, now);
    expect(
      result.copyWith(id: 42, wasOpened: true).analysisStatus,
      result.analysisStatus,
    );
    expect(result.copyWith(id: 42).contentType, ContentType.httpUrl);
  });

  test('reconhece envelope Pix sem classificar pagamento', () {
    final result = service.analyze(pixPayload);
    expect(result.contentType, ContentType.pix);
    expect(result.analysisStatus, AnalysisStatus.unsupported);
    expect(result.score, isNull);
    expect(result.riskLevel, isNull);
    expect(result.normalizedUrl, isNull);
    expect(result.canOpen, isFalse);
  });

  test('menção a Pix e TLV truncado não bastam para reconhecer Pix', () {
    for (final value in [
      'br.gov.bcb.pix',
      pixPayload.substring(0, 25),
      '00020126360014br.gov.bcb.pix0114chave-exemplo!6304ZZZZ',
    ]) {
      expect(service.analyze(value).contentType, isNot(ContentType.pix));
    }
    expect(
      service.analyze('https://example.com/pix').analysisStatus,
      AnalysisStatus.completed,
    );
  });

  test('todos os pesos HTTP/HTTPS existentes permanecem iguais', () {
    final cases = <String, (String, int)>{
      'http://example.com': ('no_https', 2),
      'https://192.168.0.1': ('ip_address', 3),
      'https://xn--exemplo-9ta.com': ('punycode', 3),
      'https://bit.ly/x': ('shortener', 2),
      'https://user@example.com': ('at_character', 3),
      'https://a.b.c.example.com': ('many_subdomains', 2),
      'https://example.com:8443': ('unusual_port', 2),
      'https://example.com/login': ('sensitive_terms', 1),
      'https://example.com/${'a' * 130}': ('long_url', 1),
      'https://example.com/%20%20%20%20': ('encoded_parts', 1),
    };
    for (final entry in cases.entries) {
      final result = service.analyze(entry.key);
      expect(result.signals.single.code, entry.value.$1);
      expect(result.score, entry.value.$2);
      expect(result.signals.single.points, entry.value.$2);
    }
    expect(service.analyze('http://192.168.0.1/login').score, 6);
    for (final score in [0, 1, 2, 3, 4, 10]) {
      expect(
        RiskLevel.fromScore(score),
        score >= 4
            ? RiskLevel.high
            : score >= 2
            ? RiskLevel.medium
            : RiskLevel.low,
      );
    }
  });

  test('canOpen exige todos os critérios independentemente da confirmação', () {
    ScanResult result({
      AnalysisStatus status = AnalysisStatus.completed,
      ContentType type = ContentType.httpUrl,
      String? url = 'https://example.com',
      RiskLevel? risk = RiskLevel.low,
      int? score = 0,
    }) => ScanResult(
      rawValue: 'https://example.com',
      analysisStatus: status,
      contentType: type,
      normalizedUrl: url,
      riskLevel: risk,
      score: score,
      signals: const [],
      scannedAt: DateTime(2026),
    );
    expect(result().canOpen, isTrue);
    expect(result().wasOpened, isFalse);
    expect(result(risk: RiskLevel.medium, score: 2).canOpen, isTrue);
    for (final denied in [
      result(status: AnalysisStatus.inconclusive, risk: null, score: null),
      result(status: AnalysisStatus.unsupported, risk: null, score: null),
      result(type: ContentType.pix),
      result(risk: RiskLevel.high, score: 4),
      result(risk: null),
      result(score: null),
      result(score: -1),
      result(score: 4),
      result(url: null),
      result(url: 'https://'),
      result(url: 'ftp://example.com'),
    ]) {
      expect(denied.canOpen, isFalse);
    }
  });
}
