import '../../domain/entities/risk_signal.dart';
import 'heuristic_rule.dart';

class ShortenerRule implements HeuristicRule {
  const ShortenerRule();
  static const _shorteners = {
    'bit.ly',
    'cutt.ly',
    'is.gd',
    'rebrand.ly',
    'shorturl.at',
    't.co',
    'tiny.cc',
    'tinyurl.com',
  };
  @override
  String get code => 'shortener';

  @override
  RiskSignal? evaluate(UrlContext context) {
    if (_shorteners.contains(context.host)) {
      return RiskSignal(
        code: code,
        title: 'Destino escondido por encurtador',
        explanation:
            'O endereço curto não deixa claro para qual site você será levado.',
        points: 2,
      );
    }
    return null;
  }
}
