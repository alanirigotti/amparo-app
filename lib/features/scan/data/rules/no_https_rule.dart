import '../../domain/entities/risk_signal.dart';
import 'heuristic_rule.dart';

class NoHttpsRule implements HeuristicRule {
  const NoHttpsRule();

  @override
  String get code => 'no_https';

  @override
  RiskSignal? evaluate(UrlContext context) {
    if (context.scheme != 'https') {
      return RiskSignal(
        code: code,
        title: 'Conexão sem proteção HTTPS',
        explanation:
            'Os dados enviados a esse site podem trafegar sem a proteção esperada.',
        points: 2,
      );
    }
    return null;
  }
}
