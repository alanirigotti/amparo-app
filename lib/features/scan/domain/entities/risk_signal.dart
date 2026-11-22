class RiskSignal {
  const RiskSignal({
    required this.code,
    required this.title,
    required this.explanation,
    required this.points,
  });

  final String code;
  final String title;
  final String explanation;
  final int points;

  Map<String, Object> toJson() => {
    'code': code,
    'title': title,
    'explanation': explanation,
    'points': points,
  };

  factory RiskSignal.fromJson(Map<String, Object?> json) {
    return RiskSignal(
      code: json['code'] as String? ?? 'unknown',
      title: json['title'] as String? ?? 'Sinal identificado',
      explanation: json['explanation'] as String? ?? '',
      points: json['points'] as int? ?? 0,
    );
  }
}
