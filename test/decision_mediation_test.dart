import 'package:amparo/features/scan/data/repositories/scan_result_mapper.dart';
import 'package:amparo/features/scan/data/services/phishing_heuristic_service.dart';
import 'package:amparo/features/scan/domain/entities/analysis_evidence.dart';
import 'package:amparo/features/scan/domain/entities/scan_result.dart';
import 'package:amparo/features/scan/presentation/models/decision_mediation.dart';
import 'package:amparo/features/scan/presentation/services/decision_mediation_service.dart';
import 'package:amparo/shared/widgets/risk_badge.dart';
import 'package:flutter_test/flutter_test.dart';

import 'analysis_result_test.dart' show pixPayload;
import 'fixtures/legacy_phishing_heuristic_service.dart';

void main() {
  const heuristic = PhishingHeuristicService();
  const service = DecisionMediationService();
  for (final (raw, title, count, canOpen) in [
    ('https://example.com', 'Não encontramos sinais de golpe', 0, true),
    ('https://example.com/login', 'Nenhum sinal forte de golpe', 1, true),
    ('http://example.com', 'Cuidado com este link', 1, true),
    ('http://192.168.0.1/login', 'Perigo: não abra este link', 3, false),
    ('https://', 'Não foi possível conferir', 0, false),
    ('texto', 'Este código não é um link', 0, false),
    (pixPayload, 'Este código é um Pix', 0, false),
  ]) {
    test('mediação proporcional: $raw', () {
      final result = heuristic.analyze(raw);
      final before = const ScanResultMapper().toMap(result);
      final mediation = service.mediate(result);
      expect(mediation.title, title);
      expect(result.label, title);
      expect(result.guidance, mediation.explanation);
      expect(mediation.signals, hasLength(count));
      expect(
        mediation.signals.map((s) => s.toJson()),
        result.signals.map((s) => s.toJson()),
      );
      expect(
        mediation.actions.contains(DecisionAction.openWithConfirmation),
        canOpen,
      );
      expect(mediation.actions, contains(DecisionAction.stop));
      expect(
        mediation.actions.contains(DecisionAction.verifyIndependently),
        raw != pixPayload,
      );
      expect(mediation.plainSignals, hasLength(count));
      for (final text in [
        mediation.title,
        mediation.explanation,
        ...mediation.plainSignals.expand((s) => [s.title, s.explanation]),
      ]) {
        for (final jargon in ['HTTPS', 'URL', 'IP', 'punycode', 'domínio']) {
          expect(text.contains(jargon), isFalse, reason: '$jargon em $text');
        }
      }
      expect(
        mediation.destination,
        result.normalizedUrl == null
            ? isNull
            : Uri.parse(result.normalizedUrl!).host,
      );
      expect(mediation.detailsAvailable, isTrue);
      expect(mediation.limitations, hasLength(7));
      if (result.score != null) {
        expect(mediation.checksWithoutSignal, hasLength(10 - count));
        expect(mediation.unexecutedChecks, isEmpty);
        expect(mediation.uncertainty, contains('não garante'));
        expect(mediation.beforePaying, isEmpty);
      } else {
        expect(mediation.checksWithoutSignal, isEmpty);
        expect(mediation.unexecutedChecks, hasLength(10));
      }
      if (raw == pixPayload) {
        expect(mediation.explanation, contains('não confere pagamentos'));
        expect(mediation.beforePaying, hasLength(3));
      }
      if (title.startsWith('Perigo')) {
        expect(mediation.recommendation, contains('Não abra'));
      }
      expect(const ScanResultMapper().toMap(result), before);
      expect(service.mediate(result).explanation, mediation.explanation);
      expect(mediation.verificationSteps.first.title, 'Abra o app oficial');
      expect(
        mediation.verificationSteps.last.title,
        'Não use contatos do QR Code',
      );
    });
  }

  test('histórico sem detalhes não ganha verificações retroativas', () {
    for (final url in ['https://example.com', 'http://example.com']) {
      final result = const LegacyPhishingHeuristicService().analyze(url);
      final mediation = service.mediate(result);
      expect(mediation.detailsAvailable, isFalse);
      expect(
        mediation.verificationSummary,
        contains('Não é possível informar'),
      );
      expect(mediation.checksWithoutSignal, isEmpty);
      expect(mediation.unexecutedChecks, isEmpty);
      expect(mediation.limitations, isEmpty);
      expect(
        mediation.signals.map((s) => s.toJson()),
        result.signals.map((s) => s.toJson()),
      );
      expect(mediation.actions, contains(DecisionAction.openWithConfirmation));
    }
  });

  test('catálogo histórico usa somente os códigos e limites registrados', () {
    final current = heuristic.analyze('https://example.com');
    final result = ScanResult(
      rawValue: current.rawValue,
      analysisStatus: current.analysisStatus,
      contentType: current.contentType,
      normalizedUrl: current.normalizedUrl,
      riskLevel: current.riskLevel,
      score: current.score,
      signals: current.signals,
      scannedAt: current.scannedAt,
      evidence: AnalysisEvidence(
        scope: EvidenceScope.localUrlStructure,
        ruleSetVersion: 'old/0',
        rules: const [
          RuleEvidence(
            ruleCode: 'old_rule',
            outcome: RuleOutcome.noSignalDetected,
          ),
        ],
        unperformedChecks: const [UnperformedCheck.pageContent],
      ),
    );
    final mediation = service.mediate(result);
    expect(mediation.checksWithoutSignal.single.code, 'old_rule');
    expect(
      mediation.checksWithoutSignal.single.description,
      'Verificação registrada: old_rule',
    );
    expect(mediation.limitations, ['Não olhamos o que está dentro do site.']);
    expect(mediation.verificationSummary, contains('texto do link'));
  });

  test(
    'as dez explicações detectadas vêm dos sinais, sem gerar justificativas',
    () {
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
      for (final url in urls) {
        final result = heuristic.analyze(url);
        final mediation = service.mediate(result);
        expect(mediation.signals.single, same(result.signals.single));
        expect(
          DecisionMediationService.plainSignalText.keys,
          contains(result.signals.single.code),
        );
        expect(
          mediation.checksWithoutSignal.any(
            (c) => c.code == result.signals.single.code,
          ),
          isFalse,
        );
      }
    },
  );
}
