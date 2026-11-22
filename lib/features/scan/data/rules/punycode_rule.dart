import '../../domain/entities/risk_signal.dart';
import 'heuristic_rule.dart';

class PunycodeRule implements HeuristicRule {
  const PunycodeRule();

  @override
  String get code => 'punycode';

  @override
  RiskSignal? evaluate(UrlContext context) {
    if (context.host.split('.').any((part) => part.startsWith('xn--'))) {
      return RiskSignal(
        code: code,
        title: 'Domínio com caracteres disfarçados',
        explanation:
            'Esse formato pode ser usado para criar nomes visualmente parecidos com marcas conhecidas.',
        points: 3,
      );
    }
    return null;
  }
}
