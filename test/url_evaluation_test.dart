import 'dart:convert';
import 'dart:io';

import 'package:amparo/features/scan/data/services/phishing_heuristic_service.dart';
import 'package:amparo/features/scan/domain/entities/risk_level.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/evaluate_urls.dart' as cli;
import '../tool/evaluation/dataset.dart';
import '../tool/evaluation/evaluator.dart';

DatasetMetadata metadata([Map<String, dynamic> changes = const {}]) =>
    DatasetMetadata.fromJson({
      'dataset_id': 'test',
      'dataset_version': '1',
      'synthetic': true,
      'collection_start': '2026-01-01',
      'collection_end': '2026-12-31',
      'provenance': 'synthetic',
      'labeling_method': 'authored',
      'collection_conditions': 'offline',
      'grouping_method': 'manual',
      'split_reviewed': false,
      ...changes,
    });

String csv(List<List<String>> rows) => [csvColumns, ...rows]
    .map((r) => r.map((c) => '"${c.replaceAll('"', '""')}"').join(','))
    .join('\r\n');

List<String> row(
  String id,
  String url, {
  String label = 'legitimate',
  String split = 'evaluation',
  String? group,
}) => [id, url, label, 'synthetic', '2026-10-19', split, group ?? 'g$id'];

Map<String, dynamic> evaluate(
  List<List<String>> rows, {
  String split = 'evaluation',
}) => evaluateDataset(
  Dataset.fromCsv(csv(rows), metadata()),
  metadata(),
  split: split,
);

void main() {
  test('CSV preserves BOM, quotes, commas, CRLF and quoted newlines', () {
    expect(parseCsv('\uFEFFa,b\r\n"a,b","x""y\r\nz"\r\n'), [
      ['a', 'b'],
      ['a,b', 'x"y\r\nz'],
    ]);
    final input = row('a', 'https://example.com/?x=a,b');
    expect(
      Dataset.fromCsv(csv([input]), metadata()).rows.single['url'],
      input[1],
    );
  });
  test('CSV rejects malformed quotes and invalid or repeated headers', () {
    for (final value in ['a\n"unclosed', 'a\nx"y', 'a\n"x"y']) {
      expect(() => parseCsv(value), throwsFormatException);
    }
    for (final value in ['', 'id,url', '${csvColumns.join(',')},id']) {
      expect(() => Dataset.fromCsv(value, metadata()), throwsFormatException);
    }
  });
  test('blank records and wrong column counts are reported, not skipped', () {
    final data = Dataset.fromCsv(
      '${csvColumns.join(',')}\n\nshort,row\n',
      metadata(),
    );
    expect(data.rows.length, 2);
    expect(
      data.rows.every((r) => r.issues.contains('invalid_column_count')),
      isTrue,
    );
    final report = evaluateDataset(data, metadata());
    expect((report['counts'] as Map)['received'], 2);
    expect((report['records'] as List).first['status'], isNull);
  });
  test('invalid labels, required fields and dates are rejected explicitly', () {
    final bad = row('', '', label: 'safe')..[3] = '';
    bad[4] = '2026-02-30';
    bad[5] = 'test';
    bad[6] = '';
    final data = Dataset.fromCsv(csv([bad]), metadata());
    expect(
      data.rows.single.issues,
      containsAll([
        'invalid_id',
        'empty_url',
        'invalid_source',
        'invalid_group_id',
        'invalid_label',
        'invalid_collection_date',
        'invalid_split',
      ]),
    );
    final report = evaluateDataset(data, metadata());
    expect((report['counts'] as Map)['inconclusive'], 1);
    expect((report['counts'] as Map)['evaluated'], 0);
  });
  test(
    'metadata requires provenance and valid period and review for real data',
    () {
      for (final update in <Map<String, dynamic>>[
        {'provenance': ''},
        {'collection_start': '2027-01-01'},
        {'collection_end': '2026-02-30'},
        {'synthetic': 'true'},
        {'synthetic': false},
        {'dataset_id': 'https://secret.example/token'},
      ]) {
        expect(() => metadata(update), throwsFormatException);
      }
      expect(
        metadata({'synthetic': false, 'split_reviewed': true}).synthetic,
        isFalse,
      );
      final dated = row('a', 'https://date.example')..[4] = '2025-12-31';
      expect(
        Dataset.fromCsv(csv([dated]), metadata()).rows.single.issues,
        contains('date_outside_collection_period'),
      );
    },
  );
  test('all duplicate URL members excluded including normalized variants', () {
    final data = Dataset.fromCsv(
      csv([
        row('a', 'HTTPS://same.example'),
        row('b', 'https://same.example/#fragment'),
        row('c', 'https://same.example./'),
      ]),
      metadata(),
    );
    expect(data.rows.every((r) => r.issues.contains('duplicate_url')), isTrue);
    final report = evaluateDataset(data, metadata());
    expect((report['counts'] as Map)['duplicates'], 3);
    expect((report['counts'] as Map)['evaluated'], 0);
  });
  test('contradictory labels and duplicate IDs exclude all members', () {
    final report = evaluate([
      row('same', 'https://same.example'),
      row('same', 'https://same.example', label: 'phishing'),
    ]);
    expect(report['counts']['conflicting_labels'], 2);
    expect(report['counts']['invalid'], 2);
    expect(report['records'][0]['exclusions'], contains('duplicate_id'));
  });
  test('cross-split query, scheme and subdomain variants are quarantined', () {
    final report = evaluate([
      row('a', 'https://www.shared.example/a?token=1', split: 'calibration'),
      row('b', 'http://m.shared.example/b?token=2'),
      row('c', 'https://independent.example/'),
    ]);
    expect(report['counts']['split_leakage'], 2);
    expect(report['counts']['evaluated'], 1);
    expect(report['records'][0]['exclusions'], contains('split_leakage'));
  });
  test('manual campaign group detects leakage across unrelated hosts', () {
    final report = evaluate([
      row('a', 'https://one.example/', group: 'campaign', split: 'calibration'),
      row('b', 'https://two.example/', group: 'campaign'),
    ]);
    expect(report['counts']['split_leakage'], 2);
  });
  test('host family is conservative for suffixes and exact for IPs', () {
    expect(destinationFamily('https://a.site.co.uk/'), 'co.uk');
    expect(destinationFamily('http://192.0.2.1/a'), '192.0.2.1');
    expect(destinationFamily('https://one.example.'), 'one.example');
    expect(destinationFamily('text'), '');
  });
  test(
    'unsupported and inconclusive have null risk and no binary prediction',
    () {
      final report = evaluate([
        row('a', 'ftp://one.example'),
        row('b', 'https://'),
      ]);
      expect(report['counts']['unsupported'], 1);
      expect(report['counts']['inconclusive'], 1);
      expect(report['counts']['selected_valid'], 2);
      expect(report['counts']['evaluated'], 0);
      for (final record in report['records']) {
        expect(record['risk'], isNull);
        expect(record['score'], isNull);
        expect(record['predictions'], isEmpty);
      }
      expect(report['coverage']['selected_valid']['value'], 0);
    },
  );
  test('policies A and B are fixed before measurement', () {
    expect(RiskLevel.values.map(EvaluationPolicy.preventiveAlert.positive), [
      false,
      true,
      true,
    ]);
    expect(RiskLevel.values.map(EvaluationPolicy.blocking.positive), [
      false,
      false,
      true,
    ]);
  });
  test(
    'confusion counts, precision, sensitivity and FPR use exact denominators',
    () {
      final matrix = ConfusionMatrix();
      for (var i = 0; i < 3; i++) {
        matrix.add(actualPositive: true, predictedPositive: true);
      }
      matrix.add(actualPositive: false, predictedPositive: true);
      for (var i = 0; i < 4; i++) {
        matrix.add(actualPositive: false, predictedPositive: false);
      }
      for (var i = 0; i < 2; i++) {
        matrix.add(actualPositive: true, predictedPositive: false);
      }
      final json = matrix.toJson();
      expect([json['VP'], json['FP'], json['VN'], json['FN']], [3, 1, 4, 2]);
      expect(json['precision'], ratio(3, 4));
      expect(json['sensitivity'], ratio(3, 5));
      expect(json['false_positive_rate'], ratio(1, 5));
      expect((json['precision'] as Map)['value'], .75);
      expect((json['sensitivity'] as Map)['value'], .6);
      expect((json['false_positive_rate'] as Map)['value'], .2);
      expect(json['specificity'], ratio(4, 5));
      expect(json['f1'], ratio(6, 9));
      expect(json['accuracy'], ratio(7, 10));
    },
  );
  test('zero denominators are undefined, never zero or NaN', () {
    final json = ConfusionMatrix().toJson();
    for (final key in [
      'precision',
      'sensitivity',
      'false_positive_rate',
      'specificity',
      'f1',
      'accuracy',
    ]) {
      expect((json[key] as Map)['value'], isNull);
      expect((json[key] as Map)['defined'], isFalse);
      expect((json[key] as Map)['denominator'], 0);
    }
    final matrix = ConfusionMatrix()
      ..add(actualPositive: true, predictedPositive: false);
    expect((matrix.toJson()['precision'] as Map)['value'], isNull);
    expect((matrix.toJson()['sensitivity'] as Map)['value'], 0);
    expect((matrix.toJson()['false_positive_rate'] as Map)['value'], isNull);
  });
  test('synthetic example end to end checks both matrices and coverage', () {
    final meta = DatasetMetadata.fromJson(
      jsonDecode(File('evaluation/synthetic_metadata.json').readAsStringSync()),
    );
    final data = Dataset.fromCsv(
      File('evaluation/synthetic_example.csv').readAsStringSync(),
      meta,
    );
    final report = evaluateDataset(data, meta);
    final policies = report['policies'] as Map;
    expect(
      [
        policies['preventiveAlert']['VP'],
        policies['preventiveAlert']['FP'],
        policies['preventiveAlert']['VN'],
        policies['preventiveAlert']['FN'],
      ],
      [2, 2, 1, 1],
    );
    expect(
      [
        policies['blocking']['VP'],
        policies['blocking']['FP'],
        policies['blocking']['VN'],
        policies['blocking']['FN'],
      ],
      [1, 1, 2, 2],
    );
    expect((report['coverage'] as Map)['selected_valid'], ratio(6, 8));
    expect(
      (report['coverage'] as Map)['by_label']['phishing']['coverage'],
      ratio(3, 4),
    );
    expect((report['labels'] as Map)['evaluated'], {
      'phishing': 3,
      'legitimate': 3,
      'invalid': 0,
    });
    expect(policies['preventiveAlert']['misclassified'].map((e) => e['id']), [
      'S02',
      'S03',
      'S05',
    ]);
    expect(report['purpose'], contains('not_empirical'));
  });
  test(
    'coverage reports all-received and eligible denominators independently',
    () {
      final report = evaluate([
        row('a', 'https://one.example'),
        row('b', 'https://'),
        row('c', 'ftp://two.example'),
        row('d', 'https://three.example', label: 'bad'),
        row('e', 'https://four.example', split: 'calibration'),
      ]);
      expect(report['coverage']['selected_valid'], ratio(1, 3));
      expect(report['coverage']['all_received'], ratio(1, 5));
      expect(report['counts']['excluded'], 4);
      expect(
        evaluate([], split: 'evaluation')['coverage']['all_received']['value'],
        isNull,
      );
    },
  );
  test('calibration selection is explicit and does not adjust rules', () {
    final rows = [
      row('a', 'http://one.example', split: 'calibration'),
      row('b', 'https://two.example'),
    ];
    final report = evaluate(rows, split: 'calibration');
    expect(report['counts']['evaluated'], 1);
    expect(report['records'][0]['risk'], 'medium');
    expect(report['records'][1]['included'], isFalse);
    expect(() => evaluate(rows, split: 'unknown'), throwsArgumentError);
  });
  test('redaction suppresses URLs tokens sources groups and invalid IDs', () {
    final secret = row(
      'https://private.example/IDSECRET',
      'https://u:PASS@hidden.example/a?token=TOKEN#FRAG',
    );
    secret[3] = 'SOURCESECRET';
    secret[6] = 'GROUPSECRET';
    final output = jsonEncode(evaluate([secret]));
    for (final value in [
      'private.example',
      'IDSECRET',
      'hidden.example',
      'PASS',
      'TOKEN',
      'FRAG',
      'SOURCESECRET',
      'GROUPSECRET',
    ]) {
      expect(output, isNot(contains(value)));
    }
  });
  test('same input yields byte-identical JSON without wall-clock time', () {
    final rows = [row('a', 'http://one.example/login'), row('b', 'https://')];
    expect(jsonEncode(evaluate(rows)), jsonEncode(evaluate(rows)));
  });
  test('evaluation works when HTTP clients are forbidden', () {
    HttpOverrides.runZoned(() {
      expect(
        evaluate([row('a', 'https://offline.example')])['counts']['evaluated'],
        1,
      );
    }, createHttpClient: (_) => throw StateError('Network forbidden'));
  });
  test('all original weights and threshold boundaries remain frozen', () {
    final cases = <String, (String, int)>{
      'http://one.example': ('no_https', 2),
      'https://192.0.2.1': ('ip_address', 3),
      'https://xn--teste.example': ('punycode', 3),
      'https://bit.ly/test': ('shortener', 2),
      'https://user@one.example': ('at_character', 3),
      'https://a.b.c.d.example': ('many_subdomains', 2),
      'https://one.example:8080': ('unusual_port', 2),
      'https://one.example/login': ('sensitive_terms', 1),
      'https://one.example/${'a' * 121}': ('long_url', 1),
      'https://one.example/%41%42%43%44': ('encoded_parts', 1),
    };
    for (final entry in cases.entries) {
      final report = evaluate([row('a', entry.key)]);
      final record = report['records'].single;
      expect(record['signals'], [
        {'code': entry.value.$1, 'points': entry.value.$2},
      ]);
      expect(record['score'], entry.value.$2);
      expect(record['rule_set_version'], 'amparo-url-heuristics/1');
      expect(
        record['score'],
        const PhishingHeuristicService().analyze(entry.key).score,
      );
    }
    expect([0, 1, 2, 3, 4, 20].map(RiskLevel.fromScore), [
      RiskLevel.low,
      RiskLevel.low,
      RiskLevel.medium,
      RiskLevel.medium,
      RiskLevel.high,
      RiskLevel.high,
    ]);
  });
  test('fingerprint has stable known vectors and source manifest is local', () {
    expect(cli.fingerprint([]), 'cbf29ce484222325');
    expect(cli.fingerprint(utf8.encode('hello')), 'a430d84680aabd0b');
    final files = cli.sourceFingerprints(
      File('tool/evaluate_urls.dart').absolute.uri,
    );
    expect(
      files.keys,
      contains(
        'lib/features/scan/data/services/phishing_heuristic_service.dart',
      ),
    );
    expect(files.keys, contains('tool/evaluation/dataset.dart'));
    expect(
      files.keys.any(
        (p) =>
            p.contains('repository') ||
            p.contains('database') ||
            p.contains('presentation'),
      ),
      isFalse,
    );
  });
}
