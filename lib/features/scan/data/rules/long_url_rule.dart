import '../../domain/entities/risk_signal.dart';
import 'heuristic_rule.dart';

class LongUrlRule implements HeuristicRule {
  const LongUrlRule();

  @override
  String get code => 'long_url';

  @override
  RiskSignal? evaluate(UrlContext context) {
    if (context.trimmed.length > 120) {
      return RiskSignal(
        code: code,
        title: 'Endereço muito longo',
        explanation:
            'Links muito extensos são difíceis de conferir e podem esconder informações importantes.',
        points: 1,
      );
    }
    return null;
  }
}
