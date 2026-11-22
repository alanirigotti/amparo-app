import 'dart:convert';
import 'dart:io';

import 'evaluation/dataset.dart';
import 'evaluation/evaluator.dart';

/// Reproducibility checksum, not a security hash or authenticity guarantee.
String fingerprint(List<int> bytes) {
  var hash = BigInt.parse('cbf29ce484222325', radix: 16);
  final prime = BigInt.parse('100000001b3', radix: 16);
  final mask = (BigInt.one << 64) - BigInt.one;
  for (final byte in bytes) {
    hash = ((hash ^ BigInt.from(byte)) * prime) & mask;
  }
  return hash.toRadixString(16).padLeft(16, '0');
}

/// Includes the evaluator and the transitive relative imports of the actual
/// detector. Reads source files locally; never resolves remote packages.
Map<String, String> sourceFingerprints(Uri entry) {
  final visited = <Uri>{};
  final result = <String, String>{};
  final root = entry.resolve('../');
  void visit(Uri file) {
    if (!visited.add(file)) return;
    final bytes = File.fromUri(file).readAsBytesSync();
    final relative = root.resolve('.').path;
    if (!file.path.startsWith(relative)) {
      throw const FormatException('source_outside_project');
    }
    result[file.path.substring(relative.length)] = fingerprint(bytes);
    final source = utf8.decode(bytes);
    for (final match in RegExp(
      r"(?:import|export)\s+'([^']+)'",
    ).allMatches(source)) {
      final target = match.group(1)!;
      if (target.startsWith('package:amparo/')) {
        visit(
          root.resolve('lib/${target.substring('package:amparo/'.length)}'),
        );
      } else if (!target.contains(':')) {
        visit(file.resolve(target));
      }
    }
  }

  visit(entry);
  return Map.fromEntries(
    result.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
  );
}

void main(List<String> args) {
  if (args.length == 1 && args[0] == '--help') {
    stdout.writeln(
      'dart run tool/evaluate_urls.dart INPUT.csv METADATA.json [evaluation|calibration]\n'
      'Writes a redacted JSON report to stdout. Offline, no SQLite or browser.\n'
      'See README.md and the synthetic fixtures in evaluation/ for the data contract.',
    );
    return;
  }
  if (args.length < 2 ||
      args.length > 3 ||
      (args.length == 3 && !['evaluation', 'calibration'].contains(args[2]))) {
    stderr.writeln('Invalid arguments. Use --help.');
    exitCode = 64;
    return;
  }
  try {
    final csvBytes = File(args[0]).readAsBytesSync();
    final metadataBytes = File(args[1]).readAsBytesSync();
    final metadata = DatasetMetadata.fromJson(
      jsonDecode(utf8.decode(metadataBytes)) as Map<String, dynamic>,
    );
    final dataset = Dataset.fromCsv(utf8.decode(csvBytes), metadata);
    final report = evaluateDataset(
      dataset,
      metadata,
      split: args.length == 3 ? args[2] : 'evaluation',
    );
    report['reproducibility'] = {
      'checksum_algorithm':
          'FNV-1a-64 (non-cryptographic; archive originals under controlled access)',
      'input_checksum': fingerprint(csvBytes),
      'metadata_checksum': fingerprint(metadataBytes),
      'source_checksums': sourceFingerprints(Platform.script),
      'dart_runtime': Platform.version,
      'analysis_clock':
          '1970-01-01T00:00:00.000Z (fixed; not collection or execution time)',
    };
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(report));
  } on FileSystemException {
    stderr.writeln(
      'Local input or source file could not be read. No report generated.',
    );
    exitCode = 66;
  } on FormatException {
    stderr.writeln(
      'Invalid CSV, UTF-8 or metadata. Check the documented schema. No report generated.',
    );
    exitCode = 65;
  } on TypeError {
    stderr.writeln('Invalid metadata structure. No report generated.');
    exitCode = 65;
  } catch (_) {
    // Never print exception objects: they may include URLs, tokens or paths.
    stderr.writeln('Evaluation failed. No valid report generated.');
    exitCode = 70;
  }
}
