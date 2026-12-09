import 'dart:io';

/// Runs the golden set from the command line and fails on a regression.
///
/// `flutter test` already fails on a broken case, so why a second entry point?
///
/// Because the number matters as much as the pass. A change can fix one case
/// and break two, and still "pass" if the two it broke were never in the set.
/// This script reads a stored baseline, prints the per-stage score, and exits
/// non-zero when the total drops below the baseline — the check a prompt change
/// has to clear before it can be merged.
///
/// Usage:
///   dart run tool/eval.dart            check against the baseline
///   dart run tool/eval.dart --update   accept today's score as the baseline
///   dart run tool/eval.dart --json     machine-readable output
///
/// The baseline lives in `tool/eval_baseline.json` and is committed, so raising
/// it is a visible decision in review rather than a silent one.
Future<void> main(List<String> args) async {
  final update = args.contains('--update');
  final json = args.contains('--json');
  final baselineFile = File('tool/eval_baseline.json');

  // The runner is a `flutter test` file; run it and read its score block.
  final result = await Process.run(
    Platform.isWindows ? 'flutter.bat' : 'flutter',
    <String>[
      'test',
      'test/eval/eval_runner_test.dart',
      '-j',
      '1',
      '--reporter',
      'expanded'
    ],
    runInShell: true,
  );
  final output = '${result.stdout}${result.stderr}';

  final scores = _parseScores(output);
  if (scores == null) {
    if (!json) {
      stderr.writeln('Could not read a score block from the test output.');
      stderr.writeln(output);
    }
    exit(2);
  }

  final total = scores.where((s) => s.stage == 'total').firstOrNull;
  final passed = total?.pass ?? 0;
  final ran = total?.total ?? 0;
  final pct = ran == 0 ? 0.0 : passed * 100 / ran;

  if (!json) {
    stdout.writeln('golden set: $passed/$ran (${pct.toStringAsFixed(1)}%)');
    for (final s in scores.where((s) => s.stage != 'total')) {
      stdout.writeln('  ${s.stage.padRight(9)} ${s.pass}/${s.total}');
    }
  } else {
    stdout.writeln('{"passed":$passed,"total":$ran,'
        '"percent":${pct.toStringAsFixed(1)},"stages":{'
        '${scores.where((s) => s.stage != 'total').map((s) => '"${s.stage}":'
            '{"passed":${s.pass},"total":${s.total}}').join(',')}}}');
  }

  final failed = result.exitCode != 0;
  if (update) {
    await baselineFile.writeAsString(
      '{"passed":$passed,"total":$ran,"percent":${pct.toStringAsFixed(1)}}\n',
    );
    stdout.writeln('baseline updated to $passed/$ran');
    exit(failed ? 1 : 0);
  }

  if (!baselineFile.existsSync()) {
    stdout.writeln('no baseline yet; run with --update to record one');
    exit(failed ? 1 : 0);
  }
  final baseline = _parseBaseline(baselineFile.readAsStringSync());
  if (baseline == null) {
    stderr.writeln('baseline file is unreadable: ${baselineFile.path}');
    exit(2);
  }
  if (passed < baseline.passed || ran < baseline.total) {
    stderr.writeln(
      'REGRESSION: $passed/$ran is worse than the baseline '
      '${baseline.passed}/${baseline.total}',
    );
    exit(1);
  }
  if (passed > baseline.passed) {
    stdout.writeln('improvement: $passed/$ran vs baseline '
        '${baseline.passed}/${baseline.total} — run --update to record it');
  }
  exit(failed ? 1 : 0);
}

class _Score {
  _Score(this.stage, this.pass, this.total);
  final String stage;
  final int pass;
  final int total;
}

List<_Score>? _parseScores(String output) {
  final scores = <_Score>[];
  final pattern = RegExp(r'^(\w+)\s+(\d+)/\s*(\d+)', multiLine: true);
  for (final line in output.split('\n')) {
    final match = pattern.firstMatch(line.trim());
    if (match == null) continue;
    final stage = match.group(1)!;
    if (stage != 'total' &&
        !const <String>[
          'safety',
          'language',
          'persona',
          'memory',
          'action',
          'intent',
          'quality',
        ].contains(stage)) {
      continue;
    }
    scores.add(_Score(
      stage,
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    ));
  }
  return scores.isEmpty ? null : scores;
}

({int passed, int total})? _parseBaseline(String raw) {
  final passed = RegExp(r'"passed"\s*:\s*(\d+)').firstMatch(raw);
  final total = RegExp(r'"total"\s*:\s*(\d+)').firstMatch(raw);
  if (passed == null || total == null) return null;
  return (
    passed: int.parse(passed.group(1)!),
    total: int.parse(total.group(1)!)
  );
}
