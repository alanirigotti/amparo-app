import '../../domain/entities/risk_signal.dart';
import 'heuristic_rule.dart';

class IpAddressRule implements HeuristicRule {
  const IpAddressRule();

  @override
  String get code => 'ip_address';

  @override
  RiskSignal? evaluate(UrlContext context) {
    if (RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(context.host) ||
        (context.host.contains(':') &&
            RegExp(r'^[0-9a-fA-F:]+$').hasMatch(context.host))) {
      return RiskSignal(
        code: code,
        title: 'O endereço usa apenas números',
        explanation:
            'Sites legítimos normalmente apresentam um nome de domínio reconhecível.',
        points: 3,
      );
    }
    return null;
  }
}
