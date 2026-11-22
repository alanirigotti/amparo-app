import '../../domain/entities/risk_signal.dart';

enum DecisionAction { openWithConfirmation, stop, verifyIndependently }

class MediatedCheck {
  const MediatedCheck({required this.code, required this.description});
  final String code;
  final String description;
}

/// A short title and one line in everyday language, for lay users.
class PlainText {
  const PlainText(this.title, this.explanation);
  final String title;
  final String explanation;
}

/// Transient presentation only; never persisted in place of technical evidence.
class DecisionMediation {
  DecisionMediation({
    required this.title,
    required this.explanation,
    required Iterable<RiskSignal> signals,
    required Iterable<PlainText> plainSignals,
    required this.destination,
    required this.verificationSummary,
    required Iterable<MediatedCheck> checksWithoutSignal,
    required Iterable<MediatedCheck> unexecutedChecks,
    required Iterable<String> limitations,
    required this.uncertainty,
    required this.recommendation,
    required Iterable<PlainText> verificationSteps,
    required Iterable<PlainText> beforePaying,
    required Iterable<DecisionAction> actions,
    required this.detailsAvailable,
  }) : signals = List.unmodifiable(signals),
       plainSignals = List.unmodifiable(plainSignals),
       checksWithoutSignal = List.unmodifiable(checksWithoutSignal),
       unexecutedChecks = List.unmodifiable(unexecutedChecks),
       limitations = List.unmodifiable(limitations),
       verificationSteps = List.unmodifiable(verificationSteps),
       beforePaying = List.unmodifiable(beforePaying),
       actions = List.unmodifiable(actions);

  final String title;
  final String explanation;
  final List<RiskSignal> signals;

  /// Up to three signals, strongest first, in everyday language.
  final List<PlainText> plainSignals;

  /// Site name only (never the full link), when the content is a web link.
  final String? destination;
  final String verificationSummary;
  final List<MediatedCheck> checksWithoutSignal;
  final List<MediatedCheck> unexecutedChecks;
  final List<String> limitations;
  final String uncertainty;
  final String recommendation;
  final List<PlainText> verificationSteps;

  /// Guidance shown only for Pix codes; empty otherwise.
  final List<PlainText> beforePaying;
  final List<DecisionAction> actions;
  final bool detailsAvailable;
}
