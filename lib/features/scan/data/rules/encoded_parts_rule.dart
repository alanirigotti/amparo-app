import '../../domain/entities/risk_signal.dart';
import 'heuristic_rule.dart';

class EncodedPartsRule implements HeuristicRule {
  const EncodedPartsRule();

  @override
  String get code => 'encoded_parts';

  @override
  RiskSignal? evaluate(UrlContext context) {
    if (RegExp(r'%[0-9a-fA-F]{2}').allMatches(context.trimmed).length >= 4) {
      return RiskSignal(
        code: code,
        title: 'Muitos trechos codificados',
        explanation:
            'Partes do endereço foram ocultadas em códigos difíceis de ler.',
        points: 1,
      );
    }
    return null;
  }
}
