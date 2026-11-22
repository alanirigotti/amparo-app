import '../../domain/entities/risk_signal.dart';

/// Input prepared only after ContentClassifier accepts an HTTP/HTTPS URL.
/// Keeps the trimmed original text: normalization may change encoded parts.
class UrlContext {
  UrlContext({required this.uri, required String rawValue})
    : trimmed = rawValue.trim();

  final Uri uri;
  final String trimmed;
  String get host => uri.host.toLowerCase();
  String get scheme => uri.scheme.toLowerCase();
}

/// One deterministic signal, without URL validation or external side effects.
abstract interface class HeuristicRule {
  String get code;
  RiskSignal? evaluate(UrlContext context);
}
