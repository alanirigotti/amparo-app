import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../features/scan/domain/entities/risk_level.dart';
import '../../features/scan/domain/entities/analysis_status.dart';
import '../../features/scan/domain/entities/content_type.dart';
import '../../features/scan/presentation/services/decision_mediation_service.dart';
import '../../features/scan/domain/entities/scan_result.dart';

extension RiskLevelPresentation on RiskLevel {
  Color get color => switch (this) {
    RiskLevel.low => AppTheme.safe,
    RiskLevel.medium => AppTheme.warning,
    RiskLevel.high => AppTheme.danger,
  };

  Color get backgroundColor => switch (this) {
    RiskLevel.low => const Color(0xFFE6F6EE),
    RiskLevel.medium => const Color(0xFFFFF3CD),
    RiskLevel.high => const Color(0xFFFDE8E7),
  };

  IconData get icon => switch (this) {
    RiskLevel.low => Icons.verified_user_outlined,
    RiskLevel.medium => Icons.warning_amber_rounded,
    RiskLevel.high => Icons.gpp_bad_outlined,
  };
}

extension ScanResultPresentation on ScanResult {
  RiskLevel? get classifiedRisk =>
      analysisStatus == AnalysisStatus.completed ? riskLevel : null;
  String get label => const DecisionMediationService().mediate(this).title;
  Color get color => classifiedRisk?.color ?? const Color(0xFF455A64);
  Color get backgroundColor =>
      classifiedRisk?.backgroundColor ?? const Color(0xFFECEFF1);
  IconData get icon =>
      classifiedRisk?.icon ??
      (contentType == ContentType.pix ? Icons.pix : Icons.info_outline_rounded);
  String get guidance =>
      const DecisionMediationService().mediate(this).explanation;
}

class RiskBadge extends StatelessWidget {
  const RiskBadge({required this.result, super.key});

  final ScanResult result;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: result.label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: result.backgroundColor,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(result.icon, color: result.color, size: 24),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  result.label,
                  style: TextStyle(
                    color: result.color,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
