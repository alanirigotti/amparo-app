import 'package:amparo/features/scan/data/services/phishing_heuristic_service.dart';
import 'package:amparo/features/scan/domain/entities/risk_level.dart';
import 'package:amparo/features/scan/domain/entities/analysis_status.dart';
import 'package:amparo/features/scan/domain/entities/content_type.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = PhishingHeuristicService();

  group('PhishingHeuristicService', () {
    test('classifica HTTPS simples como baixo risco', () {
      final result = service.analyze('https://www.example.com/produto');

      expect(result.riskLevel, RiskLevel.low);
      expect(result.score, 0);
      expect(result.signals, isEmpty);
      expect(result.canOpen, isTrue);
    });

    test('classifica IP, HTTP e termo sensível como alto risco', () {
      final result = service.analyze('http://192.168.0.1/login');

      expect(result.riskLevel, RiskLevel.high);
      expect(result.score, greaterThanOrEqualTo(4));
      expect(
        result.signals.map((signal) => signal.code),
        containsAll(['no_https', 'ip_address', 'sensitive_terms']),
      );
      expect(result.canOpen, isFalse);
    });

    test('classifica encurtador com termo sensível como atenção', () {
      final result = service.analyze('https://bit.ly/verify');

      expect(result.riskLevel, RiskLevel.medium);
      expect(result.score, 3);
      expect(
        result.signals.map((signal) => signal.code),
        containsAll(['shortener', 'sensitive_terms']),
      );
    });

    test('bloqueia conteúdo que não é URL', () {
      final result = service.analyze('apenas um texto');

      // Unsupported content is not evidence of phishing.
      expect(result.analysisStatus, AnalysisStatus.unsupported);
      expect(result.contentType, ContentType.text);
      expect(result.riskLevel, isNull);
      expect(result.score, isNull);
      expect(result.normalizedUrl, isNull);
      expect(result.canOpen, isFalse);
      expect(result.signals, isEmpty);
    });

    test('bloqueia esquema diferente de HTTP e HTTPS', () {
      final result = service.analyze('ftp://example.com/arquivo');

      // Preserve the opening prohibition without an artificial risk score.
      expect(result.analysisStatus, AnalysisStatus.unsupported);
      expect(result.contentType, ContentType.unsupportedScheme);
      expect(result.riskLevel, isNull);
      expect(result.score, isNull);
      expect(result.normalizedUrl, isNull);
      expect(result.signals, isEmpty);
      expect(result.canOpen, isFalse);
    });
  });
}
