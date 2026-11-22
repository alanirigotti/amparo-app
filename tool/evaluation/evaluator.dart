import 'package:amparo/features/scan/data/services/phishing_heuristic_service.dart';
import 'package:amparo/features/scan/domain/entities/analysis_status.dart';
import 'package:amparo/features/scan/domain/entities/risk_level.dart';
import 'dataset.dart';

enum EvaluationPolicy {
  preventiveAlert,
  blocking;

  bool positive(RiskLevel risk) =>
      risk == RiskLevel.high ||
      (this == preventiveAlert && risk == RiskLevel.medium);
}

Map<String, Object?> ratio(int numerator, int denominator) => {
  'numerator': numerator,
  'denominator': denominator,
  'value': denominator == 0 ? null : numerator / denominator,
  'defined': denominator != 0,
};

class ConfusionMatrix {
  int vp = 0, fp = 0, vn = 0, fn = 0;
  void add({required bool actualPositive, required bool predictedPositive}) {
    if (actualPositive) {
      if (predictedPositive) {
        vp++;
      } else {
        fn++;
      }
    } else {
      if (predictedPositive) {
        fp++;
      } else {
        vn++;
      }
    }
  }

  Map<String, Object?> toJson() => {
    'VP': vp,
    'FP': fp,
    'VN': vn,
    'FN': fn,
    'precision': ratio(vp, vp + fp),
    'sensitivity': ratio(vp, vp + fn),
    'false_positive_rate': ratio(fp, fp + vn),
    'specificity': ratio(vn, vn + fp),
    'f1': ratio(2 * vp, 2 * vp + fp + fn),
    'accuracy': ratio(vp + vn, vp + fp + vn + fn),
  };
}

/// Calls only the existing pure Dart detector; no repositories or platform APIs.
Map<String, Object?> evaluateDataset(
  Dataset dataset,
  DatasetMetadata metadata, {
  String split = 'evaluation',
}) {
  if (!['calibration', 'evaluation'].contains(split)) {
    throw ArgumentError('invalid_split');
  }
  final matrices = {
    for (final p in EvaluationPolicy.values) p: ConfusionMatrix(),
  };
  final errors = {
    for (final p in EvaluationPolicy.values) p: <Map<String, Object?>>[],
  };
  final records = <Map<String, Object?>>[];
  final counts = <String, int>{
    'received': dataset.rows.length,
    'valid': 0,
    'invalid': 0,
    'duplicates': 0,
    'conflicting_labels': 0,
    'split_leakage': 0,
    'unsupported': 0,
    'inconclusive': 0,
    'completed': 0,
    'selected_valid': 0,
    'evaluated': 0,
    'excluded': 0,
  };
  final labels = {
    for (final phase in ['received', 'valid', 'evaluated'])
      phase: {'phishing': 0, 'legitimate': 0, 'invalid': 0},
  };
  final coverageByLabel = {
    for (final label in ['phishing', 'legitimate'])
      label: {
        'selected_valid': 0,
        'evaluated': 0,
        'unsupported': 0,
        'inconclusive': 0,
      },
  };
  for (final row in dataset.rows) {
    final label = ['phishing', 'legitimate'].contains(row['label'])
        ? row['label']
        : 'invalid';
    labels['received']![label] = labels['received']![label]! + 1;
    final valid = row.issues.isEmpty;
    counts[valid ? 'valid' : 'invalid'] =
        counts[valid ? 'valid' : 'invalid']! + 1;
    if (valid) labels['valid']![label] = labels['valid']![label]! + 1;
    for (final pair in [
      ('duplicate_url', 'duplicates'),
      ('conflicting_labels', 'conflicting_labels'),
      ('split_leakage', 'split_leakage'),
    ]) {
      if (row.issues.contains(pair.$1)) counts[pair.$2] = counts[pair.$2]! + 1;
    }
    // Even rejected, well-shaped rows retain their observed content status.
    // A malformed CSV row has no invented detector result.
    final result = row.fields.containsKey('url')
        ? const PhishingHeuristicService().analyze(
            row['url'],
            now: DateTime.utc(1970),
          )
        : null;
    if (result != null) {
      counts[result.analysisStatus.name] =
          counts[result.analysisStatus.name]! + 1;
    }
    final selected = valid && row['split'] == split;
    final included =
        selected && result?.analysisStatus == AnalysisStatus.completed;
    if (selected) {
      counts['selected_valid'] = counts['selected_valid']! + 1;
      final byLabel = coverageByLabel[label]!;
      byLabel['selected_valid'] = byLabel['selected_valid']! + 1;
      if (result!.analysisStatus != AnalysisStatus.completed) {
        byLabel[result.analysisStatus.name] =
            byLabel[result.analysisStatus.name]! + 1;
      }
    }
    final exclusions = row.issues.toList()..sort();
    if (row['split'] != split) exclusions.add('outside_selected_split');
    if (result != null && result.analysisStatus != AnalysisStatus.completed) {
      exclusions.add(result.analysisStatus.name);
    }
    final predictions = <String, Object?>{};
    if (included) {
      counts['evaluated'] = counts['evaluated']! + 1;
      labels['evaluated']![label] = labels['evaluated']![label]! + 1;
      coverageByLabel[label]!['evaluated'] =
          coverageByLabel[label]!['evaluated']! + 1;
      for (final policy in EvaluationPolicy.values) {
        final positive = policy.positive(result!.riskLevel!);
        final actual = label == 'phishing';
        matrices[policy]!.add(
          actualPositive: actual,
          predictedPositive: positive,
        );
        predictions[policy.name] = positive ? 'phishing' : 'legitimate';
        if (actual != positive) {
          errors[policy]!.add({
            'record_number': row.number,
            'id': row.publicId,
            'error': positive ? 'FP' : 'FN',
          });
        }
      }
    }
    records.add({
      'record_number': row.number,
      'id': row.publicId,
      'label': label,
      'split': ['calibration', 'evaluation'].contains(row['split'])
          ? row['split']
          : null,
      'included': included,
      'exclusions': exclusions,
      'status': result?.analysisStatus.name,
      'risk': result?.riskLevel?.name,
      'score': result?.score,
      'rule_set_version': result?.evidence?.ruleSetVersion,
      'signals': result?.signals
          .map((s) => {'code': s.code, 'points': s.points})
          .toList(),
      'predictions': predictions,
    });
  }
  counts['excluded'] = counts['received']! - counts['evaluated']!;
  return {
    'report_schema': 1,
    'purpose': metadata.synthetic
        ? 'synthetic_software_check_not_empirical_performance'
        : 'labeled_dataset_evaluation',
    'dataset': {
      'id': metadata.values['dataset_id'],
      'version': metadata.values['dataset_version'],
      'synthetic': metadata.synthetic,
      'collection_start': metadata.values['collection_start'],
      'collection_end': metadata.values['collection_end'],
      'split_reviewed_declared': metadata.values['split_reviewed'],
    },
    'configuration': {
      'evaluator_version': 'amparo-evaluation/1',
      'detector_version': PhishingHeuristicService.ruleSetVersion,
      'split': split,
      'primary_policy': EvaluationPolicy.preventiveAlert.name,
      'policies': {
        'preventiveAlert': 'medium/high positive; low negative',
        'blocking': 'high positive; low/medium negative',
      },
      'thresholds': {'low': '0..1', 'medium': '2..3', 'high': '>=4'},
      'network_access': false,
      'inclusion':
          'valid nonduplicated nonconflicting nonleaking rows in selected split with completed analysis',
      'duplicate_policy':
          'exclude all group members; normalized URI, empty path as /, no fragment, trailing host dot removed',
      'leakage_policy':
          'exclude cross-split URL, group_id or last-two-host-label family; exact IP host',
      'privacy':
          'record numbers and opaque IDs only; no URLs, hosts, source text or exception payloads',
    },
    'counts': counts,
    'labels': labels,
    'coverage': {
      'selected_valid': ratio(counts['evaluated']!, counts['selected_valid']!),
      'all_received': ratio(counts['evaluated']!, counts['received']!),
      'by_label': {
        for (final entry in coverageByLabel.entries)
          entry.key: {
            ...entry.value,
            'coverage': ratio(
              entry.value['evaluated']!,
              entry.value['selected_valid']!,
            ),
          },
      },
    },
    'policies': {
      for (final policy in EvaluationPolicy.values)
        policy.name: {
          ...matrices[policy]!.toJson(),
          'misclassified': errors[policy],
        },
    },
    'records': records,
    'limitations': [
      if (metadata.synthetic)
        'Synthetic labels are authored test expectations, not real-world ground truth. No academic performance conclusion.',
      'Scores are rule point sums, not fraud probabilities.',
      'No destination, DNS, reputation, redirects or page content was accessed.',
      'Grouping is conservative, not a public suffix or campaign resolver; manual review is required for aliases, Unicode/punycode and related campaigns.',
      'Metrics are conditional on inclusion and completed analysis; coverage and exclusions must accompany them.',
      'Label accuracy, sampling bias and temporal generalization require external study design and documented review.',
      'IDs must be opaque; identifiers and aggregate fingerprints are not a guarantee of anonymization.',
    ],
  };
}
