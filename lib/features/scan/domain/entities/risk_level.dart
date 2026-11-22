enum RiskLevel {
  low,
  medium,
  high;

  factory RiskLevel.fromScore(int score) {
    if (score >= 4) return RiskLevel.high;
    if (score >= 2) return RiskLevel.medium;
    return RiskLevel.low;
  }

  String get label => switch (this) {
    RiskLevel.low => 'Baixo risco',
    RiskLevel.medium => 'Atenção',
    RiskLevel.high => 'Alto risco',
  };

  String get databaseValue => name;

  static RiskLevel? fromDatabase(String? value) {
    for (final level in values) {
      if (level.name == value) return level;
    }
    return null;
  }
}
