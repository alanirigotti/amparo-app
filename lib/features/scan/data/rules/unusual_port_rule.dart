import '../../domain/entities/risk_signal.dart';
import 'heuristic_rule.dart';

class UnusualPortRule implements HeuristicRule {
  const UnusualPortRule();

  @override
  String get code => 'unusual_port';

  @override
  RiskSignal? evaluate(UrlContext context) {
    if (context.uri.hasPort &&
        !((context.scheme == 'http' && context.uri.port == 80) ||
            (context.scheme == 'https' && context.uri.port == 443))) {
      return RiskSignal(
        code: code,
        title: 'Porta de conexão incomum',
        explanation:
            'O site usa uma configuração de acesso diferente do padrão da internet.',
        points: 2,
      );
    }
    return null;
  }
}
