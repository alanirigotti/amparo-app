import '../../domain/entities/risk_signal.dart';
import 'heuristic_rule.dart';

class AtCharacterRule implements HeuristicRule {
  const AtCharacterRule();

  @override
  String get code => 'at_character';

  @override
  RiskSignal? evaluate(UrlContext context) {
    if (context.trimmed.contains('@') || context.uri.userInfo.isNotEmpty) {
      return RiskSignal(
        code: code,
        title: 'Endereço contém o caractere @',
        explanation:
            'Esse caractere pode esconder o verdadeiro site de destino no final do endereço.',
        points: 3,
      );
    }
    return null;
  }
}
