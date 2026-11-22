import '../../domain/entities/analysis_evidence.dart';
import '../../domain/entities/analysis_status.dart';
import '../../domain/entities/content_type.dart';
import '../../domain/entities/risk_level.dart';
import '../../domain/entities/risk_signal.dart';
import '../../domain/entities/scan_result.dart';
import '../models/decision_mediation.dart';

/// Deterministic mediation of the result and its own EvidenceReport.
/// No rule evaluation, URL inspection, external lookup or historical inference.
/// Primary alerts use everyday language; legacy evidence may retain identifiers.
class DecisionMediationService {
  const DecisionMediationService();

  /// Everyday-language wording for each v1 rule. The rules keep their original
  /// technical text in the evidence; only the screen uses this wording.
  static const plainSignalText = <String, PlainText>{
    'no_https': PlainText(
      'Site sem cadeado de proteção',
      'O que você digitar pode não ficar protegido.',
    ),
    'ip_address': PlainText(
      'Link sem nome de site',
      'Usa só números. Sites confiáveis têm nome.',
    ),
    'punycode': PlainText(
      'Nome pode estar imitando outro site',
      'Algumas letras podem ser falsas, parecidas com as de uma marca.',
    ),
    'shortener': PlainText(
      'Link encurtado',
      'Não dá para saber para onde ele leva.',
    ),
    'at_character': PlainText(
      'Símbolo @ no link',
      'Esse símbolo pode esconder o site verdadeiro.',
    ),
    'many_subdomains': PlainText(
      'Nome de site confuso',
      'Muitas partes no nome podem disfarçar o site real.',
    ),
    'unusual_port': PlainText(
      'Acesso fora do comum',
      'O link usa um caminho de acesso diferente do normal.',
    ),
    'sensitive_terms': PlainText(
      'Fala de senha, conta ou banco',
      'Palavras assim são comuns em golpes que pedem dados.',
    ),
    'long_url': PlainText(
      'Link muito comprido',
      'Fica difícil conferir para onde ele leva.',
    ),
    'encoded_parts': PlainText(
      'Partes escondidas no link',
      'Trechos estão em código difícil de ler.',
    ),
  };

  static const verificationSteps = [
    PlainText(
      'Abra o app oficial',
      'Use o aplicativo da empresa ou do banco, sem usar este link.',
    ),
    PlainText(
      'Ou ligue para quem você conhece',
      'Use um número de confiança, como o do verso do cartão.',
    ),
    PlainText(
      'Não use contatos do QR Code',
      'Telefones e links que vieram junto podem ser do golpista.',
    ),
  ];

  static const pixSteps = [
    PlainText(
      'Abra o app do seu banco',
      'Leia o código por lá, não por links.',
    ),
    PlainText(
      'Confira quem vai receber',
      'O nome tem que ser de quem você conhece.',
    ),
    PlainText('Confira o valor', 'Na dúvida, não pague.'),
  ];

  static const footer = 'O AMPARO ajuda, mas não garante. Na dúvida, não abra.';

  static PlainText plainSignal(RiskSignal signal) =>
      plainSignalText[signal.code] ??
      PlainText(signal.title, signal.explanation);

  DecisionMediation mediate(ScanResult result) {
    final report = result.evidenceReport;
    final risk = report.analysisStatus == AnalysisStatus.completed
        ? report.riskLevel
        : null;
    final details = report.details;
    final signals = risk == null ? <Never>[] : report.signals;
    final available =
        details != null &&
        details.matches(report.analysisStatus, report.signals);
    final isPix = report.contentType == ContentType.pix;
    final unsupported = report.analysisStatus == AnalysisStatus.unsupported;
    final title = switch (risk) {
      RiskLevel.low =>
        signals.isEmpty
            ? 'Não encontramos sinais de golpe'
            : 'Nenhum sinal forte de golpe',
      RiskLevel.medium => 'Cuidado com este link',
      RiskLevel.high => 'Perigo: não abra este link',
      null =>
        unsupported
            ? isPix
                  ? 'Este código é um Pix'
                  : 'Este código não é um link'
            : 'Não foi possível conferir',
    };
    final explanation = switch (risk) {
      RiskLevel.low =>
        signals.isEmpty
            ? 'Mesmo assim, confira o nome do site antes de abrir.'
            : 'Encontramos um detalhe que merece atenção. Confira o nome do site antes de abrir.',
      RiskLevel.medium => 'Encontramos sinais que costumam aparecer em golpes.',
      RiskLevel.high =>
        'Este link tem sinais fortes de golpe. O AMPARO bloqueou a abertura.',
      null =>
        unsupported
            ? isPix
                  ? 'O AMPARO não confere pagamentos.'
                  : 'O AMPARO só confere links de sites. Este código tem outro tipo de conteúdo.'
            : 'O AMPARO não conseguiu ler este link direito. Não abra por aqui.',
    };
    String checkName(String code) {
      // Wording for recorded v1 identifiers, not a catalogue of executed rules.
      if (details?.ruleSetVersion != 'amparo-url-heuristics/1') {
        return 'Verificação registrada: $code';
      }
      return plainSignalText[code]?.title ?? 'Verificação registrada: $code';
    }

    final withoutSignal = <MediatedCheck>[];
    final skipped = <MediatedCheck>[];
    final limitations = <String>[];
    var summary = 'Não é possível informar quais verificações foram feitas.';
    if (available) {
      summary = details.scope == EvidenceScope.localUrlStructure
          ? 'O AMPARO olhou só o texto do link, no seu celular. Ele não entra no site.'
          : 'O AMPARO só identificou o tipo de conteúdo, porque o código não é um link de site.';
      for (final rule in details.rules) {
        final check = MediatedCheck(
          code: rule.ruleCode,
          description: checkName(rule.ruleCode),
        );
        if (rule.outcome == RuleOutcome.noSignalDetected) {
          withoutSignal.add(check);
        }
        if (rule.outcome == RuleOutcome.notExecuted) skipped.add(check);
      }
      for (final check in details.unperformedChecks) {
        limitations.add(switch (check) {
          UnperformedCheck.externalReputation =>
            'Não consultamos listas de sites perigosos na internet.',
          UnperformedCheck.domainAge =>
            'Não sabemos há quanto tempo o site existe.',
          UnperformedCheck.pageContent =>
            'Não olhamos o que está dentro do site.',
          UnperformedCheck.redirects =>
            'Não seguimos o link para ver se ele leva a outro lugar.',
          UnperformedCheck.dynamicNavigation =>
            'Não vimos o que o site faz depois de aberto.',
          UnperformedCheck.institutionIdentity =>
            'Não conseguimos confirmar de qual empresa é o site.',
          UnperformedCheck.cryptographicAuthenticity =>
            'Não conferimos o certificado de segurança do site.',
        });
      }
    }
    final strongestFirst = [...signals]
      ..sort((a, b) => b.points.compareTo(a.points));
    final url = result.normalizedUrl;
    final host = url == null ? null : Uri.tryParse(url)?.host;
    return DecisionMediation(
      title: title,
      explanation: explanation,
      signals: signals,
      plainSignals: strongestFirst.take(3).map(plainSignal),
      destination:
          report.contentType == ContentType.httpUrl &&
              host != null &&
              host.isNotEmpty
          ? host
          : null,
      verificationSummary: summary,
      checksWithoutSignal: withoutSignal,
      unexecutedChecks: skipped,
      limitations: limitations,
      uncertainty: footer,
      recommendation: switch (risk) {
        RiskLevel.low => 'Confira o nome do site. Na dúvida, não abra.',
        RiskLevel.medium =>
          'Só abra se tiver certeza de que o site é verdadeiro.',
        RiskLevel.high => 'Não abra. Confirme a informação por outro caminho.',
        null => 'Não continue por este código.',
      },
      verificationSteps: verificationSteps,
      beforePaying: isPix && unsupported ? pixSteps : const <PlainText>[],
      actions: [
        if (result.canOpen) DecisionAction.openWithConfirmation,
        DecisionAction.stop,
        if (!isPix) DecisionAction.verifyIndependently,
      ],
      detailsAvailable: available,
    );
  }
}
