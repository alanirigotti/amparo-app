import '../../domain/entities/risk_signal.dart';
import 'heuristic_rule.dart';

class ManySubdomainsRule implements HeuristicRule {
  const ManySubdomainsRule();

  @override
  String get code => 'many_subdomains';

  @override
  RiskSignal? evaluate(UrlContext context) {
    if (context.host.split('.').where((part) => part.isNotEmpty).length > 4) {
      return RiskSignal(
        code: code,
        title: 'Muitos níveis antes do domínio',
        explanation:
            'Um endereço excessivamente dividido pode tentar confundir sobre o site verdadeiro.',
        points: 2,
      );
    }
    return null;
  }
}
