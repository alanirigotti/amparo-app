import 'package:flutter/services.dart';

import '../../features/scan/domain/entities/risk_level.dart';
import '../../features/scan/domain/entities/analysis_status.dart';
import '../../features/scan/domain/entities/scan_result.dart';

class RiskFeedbackService {
  const RiskFeedbackService();

  Future<void> notify(ScanResult result) async {
    if (result.analysisStatus != AnalysisStatus.completed) return;
    switch (result.riskLevel) {
      case null:
        return;
      case RiskLevel.low:
        await HapticFeedback.selectionClick();
      case RiskLevel.medium:
        await HapticFeedback.mediumImpact();
      case RiskLevel.high:
        await HapticFeedback.heavyImpact();
        await SystemSound.play(SystemSoundType.alert);
    }
  }
}
