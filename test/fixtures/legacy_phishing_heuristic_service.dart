// Frozen baseline for differential regression tests only.
// Do not update alongside production rules.
import 'package:amparo/features/scan/domain/entities/analysis_status.dart';
import 'package:amparo/features/scan/domain/entities/content_type.dart';
import 'package:amparo/features/scan/domain/entities/risk_level.dart';
import 'package:amparo/features/scan/domain/entities/risk_signal.dart';
import 'package:amparo/features/scan/domain/entities/scan_result.dart';
import 'package:amparo/features/scan/data/services/content_classifier.dart';

class LegacyPhishingHeuristicService {
  const LegacyPhishingHeuristicService();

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

  ScanResult analyze(String rawValue, {DateTime? now}) {
    final trimmed = rawValue.trim();
    final content = const ContentClassifier().classify(rawValue);
    if (content.status != AnalysisStatus.completed) {
      return ScanResult(
        rawValue: rawValue,
        contentType: content.type,
        analysisStatus: content.status,
        normalizedUrl: null,
        riskLevel: null,
        score: null,
        signals: const [],
        scannedAt: now ?? DateTime.now(),
      );
    }
    final uri = content.url!;
    final signals = <RiskSignal>[];
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'https') {
      signals.add(
        const RiskSignal(
          code: 'no_https',
          title: 'Conexão sem proteção HTTPS',
          explanation:
              'Os dados enviados a esse site podem trafegar sem a proteção esperada.',
          points: 2,
        ),
      );
    }

    final host = uri.host.toLowerCase();
    if (_isIpAddress(host)) {
      signals.add(
        const RiskSignal(
          code: 'ip_address',
          title: 'O endereço usa apenas números',
          explanation:
              'Sites legítimos normalmente apresentam um nome de domínio reconhecível.',
          points: 3,
        ),
      );
    }

    if (host.split('.').any((part) => part.startsWith('xn--'))) {
      signals.add(
        const RiskSignal(
          code: 'punycode',
          title: 'Domínio com caracteres disfarçados',
          explanation:
              'Esse formato pode ser usado para criar nomes visualmente parecidos com marcas conhecidas.',
          points: 3,
        ),
      );
    }

    if (_shorteners.contains(host)) {
      signals.add(
        const RiskSignal(
          code: 'shortener',
          title: 'Destino escondido por encurtador',
          explanation:
              'O endereço curto não deixa claro para qual site você será levado.',
          points: 2,
        ),
      );
    }

    if (trimmed.contains('@') || uri.userInfo.isNotEmpty) {
      signals.add(
        const RiskSignal(
          code: 'at_character',
          title: 'Endereço contém o caractere @',
          explanation:
              'Esse caractere pode esconder o verdadeiro site de destino no final do endereço.',
          points: 3,
        ),
      );
    }

    final hostParts = host.split('.').where((part) => part.isNotEmpty).length;
    if (hostParts > 4) {
      signals.add(
        const RiskSignal(
          code: 'many_subdomains',
          title: 'Muitos níveis antes do domínio',
          explanation:
              'Um endereço excessivamente dividido pode tentar confundir sobre o site verdadeiro.',
          points: 2,
        ),
      );
    }

    if (uri.hasPort && !_isExpectedPort(scheme, uri.port)) {
      signals.add(
        const RiskSignal(
          code: 'unusual_port',
          title: 'Porta de conexão incomum',
          explanation:
              'O site usa uma configuração de acesso diferente do padrão da internet.',
          points: 2,
        ),
      );
    }

    final lowerValue = trimmed.toLowerCase();
    final foundTerms = _sensitiveTerms.where(lowerValue.contains).toList();
    if (foundTerms.isNotEmpty) {
      signals.add(
        RiskSignal(
          code: 'sensitive_terms',
          title: 'Pedido relacionado a dados sensíveis',
          explanation:
              'O endereço contém termos como “${foundTerms.take(3).join('”, “')}”, comuns em tentativas de urgência ou coleta de dados.',
          points: 1,
        ),
      );
    }

    if (trimmed.length > 120) {
      signals.add(
        const RiskSignal(
          code: 'long_url',
          title: 'Endereço muito longo',
          explanation:
              'Links muito extensos são difíceis de conferir e podem esconder informações importantes.',
          points: 1,
        ),
      );
    }

    if (RegExp(r'%[0-9a-fA-F]{2}').allMatches(trimmed).length >= 4) {
      signals.add(
        const RiskSignal(
          code: 'encoded_parts',
          title: 'Muitos trechos codificados',
          explanation:
              'Partes do endereço foram ocultadas em códigos difíceis de ler.',
          points: 1,
        ),
      );
    }

    final normalized = {'http', 'https'}.contains(scheme)
        ? uri.toString()
        : null;
    return _result(rawValue, normalized, signals, now);
  }

  ScanResult _result(
    String rawValue,
    String? normalizedUrl,
    List<RiskSignal> signals,
    DateTime? now,
  ) {
    final score = signals.fold<int>(0, (sum, signal) => sum + signal.points);
    return ScanResult(
      rawValue: rawValue,
      contentType: ContentType.httpUrl,
      analysisStatus: AnalysisStatus.completed,
      normalizedUrl: normalizedUrl,
      riskLevel: RiskLevel.fromScore(score),
      score: score,
      signals: List.unmodifiable(signals),
      scannedAt: now ?? DateTime.now(),
    );
  }

  bool _isExpectedPort(String scheme, int port) {
    return (scheme == 'http' && port == 80) ||
        (scheme == 'https' && port == 443);
  }

  bool _isIpAddress(String host) {
    return RegExp(r'^\d{1,3}(\.\d{1,3}){3}$').hasMatch(host) ||
        (host.contains(':') && RegExp(r'^[0-9a-fA-F:]+$').hasMatch(host));
  }
}
