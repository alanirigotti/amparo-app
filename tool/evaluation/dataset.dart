import 'package:amparo/features/scan/data/services/content_classifier.dart';

const csvColumns = [
  'id',
  'url',
  'label',
  'source',
  'collection_date',
  'split',
  'group_id',
];

bool isIdentifier(String value) =>
    RegExp(r'^[A-Za-z0-9][A-Za-z0-9_.-]{0,63}$').hasMatch(value);

bool isDate(String value) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
  final date = DateTime.tryParse(value);
  return date != null && date.toIso8601String().substring(0, 10) == value;
}

/// Strict comma-separated UTF-8 CSV. No skipped blank records or repairs.
List<List<String>> parseCsv(String input) {
  final text = input.startsWith('\uFEFF') ? input.substring(1) : input;
  final rows = <List<String>>[];
  var row = <String>[];
  var field = StringBuffer();
  var quoted = false;
  var closed = false;
  var started = false;
  void finishField() {
    row.add(field.toString());
    field = StringBuffer();
    closed = false;
    started = false;
  }

  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          quoted = false;
          closed = true;
        }
      } else {
        field.write(c);
      }
      continue;
    }
    if (c == ',' || c == '\r' || c == '\n') {
      finishField();
      if (c != ',') {
        rows.add(row);
        row = <String>[];
        if (c == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      }
    } else if (c == '"' && !started && !closed) {
      quoted = true;
      started = true;
    } else {
      if (closed || c == '"') {
        throw const FormatException('csv_invalid_quote');
      }
      started = true;
      field.write(c);
    }
  }
  if (quoted) throw const FormatException('csv_unclosed_quote');
  if (started || closed || row.isNotEmpty) {
    finishField();
    rows.add(row);
  }
  return rows;
}

class DatasetMetadata {
  DatasetMetadata.fromJson(Map<String, dynamic> json)
    : values = Map.unmodifiable(json) {
    for (final field in ['dataset_id', 'dataset_version']) {
      if (json[field] is! String || !isIdentifier(json[field] as String)) {
        throw const FormatException('metadata_identifier');
      }
    }
    for (final field in [
      'provenance',
      'labeling_method',
      'collection_conditions',
      'grouping_method',
    ]) {
      if (json[field] is! String || (json[field] as String).trim().isEmpty) {
        throw const FormatException('metadata_required_description');
      }
    }
    for (final field in ['collection_start', 'collection_end']) {
      if (json[field] is! String || !isDate(json[field] as String)) {
        throw const FormatException('metadata_date');
      }
    }
    if ((json['collection_start'] as String).compareTo(
              json['collection_end'] as String,
            ) >
            0 ||
        json['synthetic'] is! bool ||
        json['split_reviewed'] is! bool) {
      throw const FormatException('metadata_configuration');
    }
    if (!synthetic && json['split_reviewed'] != true) {
      throw const FormatException('real_dataset_requires_split_review');
    }
  }
  final Map<String, dynamic> values;
  bool get synthetic => values['synthetic'] as bool;
}

class DatasetRow {
  DatasetRow(this.number, this.fields, this.issues);
  final int number;
  final Map<String, String> fields;
  final Set<String> issues;
  String operator [](String key) => fields[key] ?? '';
  String? get publicId => isIdentifier(this['id']) ? this['id'] : null;
}

class Dataset {
  Dataset(this.rows);
  final List<DatasetRow> rows;

  factory Dataset.fromCsv(String input, DatasetMetadata metadata) {
    final table = parseCsv(input);
    if (table.isEmpty ||
        table.first.length != csvColumns.length ||
        table.first.toSet().length != csvColumns.length ||
        !csvColumns.every(table.first.contains)) {
      throw const FormatException('csv_header');
    }
    final header = table.first;
    final rows = <DatasetRow>[];
    for (var i = 1; i < table.length; i++) {
      final cells = table[i];
      final issues = <String>{};
      final fields = <String, String>{};
      if (cells.length != header.length) {
        issues.add('invalid_column_count');
      } else {
        for (var j = 0; j < header.length; j++) {
          fields[header[j]] = cells[j];
        }
        for (final key in ['id', 'source', 'group_id']) {
          if (!isIdentifier(fields[key]!)) issues.add('invalid_$key');
        }
        if (fields['url']!.trim().isEmpty) issues.add('empty_url');
        if (!['phishing', 'legitimate'].contains(fields['label'])) {
          issues.add('invalid_label');
        }
        if (!['calibration', 'evaluation'].contains(fields['split'])) {
          issues.add('invalid_split');
        }
        final date = fields['collection_date']!;
        if (!isDate(date)) {
          issues.add('invalid_collection_date');
        } else if (date.compareTo(
                  metadata.values['collection_start'] as String,
                ) <
                0 ||
            date.compareTo(metadata.values['collection_end'] as String) > 0) {
          issues.add('date_outside_collection_period');
        }
      }
      rows.add(DatasetRow(i + 1, fields, issues));
    }
    _markGroups(rows, (row) => row['id'], 'duplicate_id');
    final urls = _groups(rows, (row) => duplicateKey(row['url']));
    for (final group in urls.values.where((group) => group.length > 1)) {
      final labels = group
          .map((row) => row['label'])
          .where((label) => ['phishing', 'legitimate'].contains(label))
          .toSet();
      for (final row in group) {
        row.issues.add('duplicate_url');
        if (labels.length > 1) row.issues.add('conflicting_labels');
      }
    }
    // Independent safeguards: supplied campaign group AND a conservative host
    // family. Neither is used to modify URLs passed to the detector.
    for (final key in <String Function(DatasetRow)>[
      (row) => duplicateKey(row['url']),
      (row) => row['group_id'],
      (row) => destinationFamily(row['url']),
    ]) {
      for (final group in _groups(rows, key).values) {
        final splits = group.map((row) => row['split']).toSet();
        if (splits.contains('calibration') && splits.contains('evaluation')) {
          for (final row in group) {
            row.issues.add('split_leakage');
          }
        }
      }
    }
    return Dataset(rows);
  }
}

Map<String, List<DatasetRow>> _groups(
  List<DatasetRow> rows,
  String Function(DatasetRow) key,
) {
  final groups = <String, List<DatasetRow>>{};
  for (final row in rows) {
    final value = key(row);
    if (value.isNotEmpty) (groups[value] ??= []).add(row);
  }
  return groups;
}

void _markGroups(
  List<DatasetRow> rows,
  String Function(DatasetRow) key,
  String issue,
) {
  for (final group in _groups(
    rows,
    key,
  ).values.where((group) => group.length > 1)) {
    for (final row in group) {
      row.issues.add(issue);
    }
  }
}

String duplicateKey(String raw) {
  if (raw.trim().isEmpty) return '';
  final uri = const ContentClassifier().classify(raw).url;
  if (uri == null) return raw.trim();
  return uri
      .replace(
        host: uri.host.replaceFirst(RegExp(r'\.$'), ''),
        path: uri.path.isEmpty ? '/' : uri.path,
        fragment: '',
      )
      .toString();
}

String destinationFamily(String raw) {
  final uri = const ContentClassifier().classify(raw).url;
  if (uri == null) return '';
  final host = uri.host.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
  if (host.contains(':') || RegExp(r'^[0-9.]+$').hasMatch(host)) return host;
  final parts = host.split('.');
  return parts.length < 2 ? host : parts.sublist(parts.length - 2).join('.');
}
