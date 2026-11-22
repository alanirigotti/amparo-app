import '../../domain/entities/risk_signal.dart';
import 'heuristic_rule.dart';

class SensitiveTermsRule implements HeuristicRule {
  const SensitiveTermsRule();
  static const _sensitiveTerms = {
    'account',
    'atualizar',
    'bank',
    'banco',
    'confirm',
    'conta',
    'login',
    'password',
    'pix',
    'secure',
    'senha',
    'verify',
    'verificar',
  };
  @override
  String get code => 'sensitive_terms';

  @override
  RiskSignal? evaluate(UrlContext context) {
    final foundTerms = _sensitiveTerms
        .where(context.trimmed.toLowerCase().contains)
        .toList();
    if (foundTerms.isNotEmpty) {
      return RiskSignal(
        code: code,
        title: 'Pedido relacionado a dados sensíveis',
        explanation:
            'O endereço contém termos como “${foundTerms.take(3).join('”, “')}”, comuns em tentativas de urgência ou coleta de dados.',
        points: 1,
      );
    }
    return null;
  }
}
