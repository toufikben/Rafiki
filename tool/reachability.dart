import 'dart:io';

/// Static reachability analysis of `lib/`, run locally as a one-off tool.
///
/// Answers one question honestly: starting from `main.dart` -> `app.dart` ->
/// `app_shell.dart`, and following every screen-to-screen reference, which
/// screens and which libraries can a user actually reach?
///
/// It is deliberately dumb - identifier matching, not a compiler - because the
/// failure mode this guards against is a tool that exists and nothing opens,
/// which a name search does catch.

void main(List<String> args) {
  final root = Directory('lib');
  final files = <String, String>{};
  for (final e in root.listSync(recursive: true)) {
    if (e is! File || !e.path.endsWith('.dart')) continue;
    final rel = e.path.replaceAll(r'\', '/');
    files[rel] = e.readAsStringSync();
  }

  // ---- screens ----
  final screens = <String, String>{};
  for (final entry in files.entries) {
    for (final m in RegExp(r'^class (\w+Screen)\b', multiLine: true)
        .allMatches(entry.value)) {
      screens[m.group(1)!] = entry.key;
    }
  }

  final roots = [
    'lib/main.dart',
    'lib/app.dart',
    'lib/features/shell/app_shell.dart'
  ];
  final reached = <String>{};
  var frontier = <String>{...roots};

  while (frontier.isNotEmpty) {
    final next = <String>{};
    for (final path in frontier) {
      final src = files[path];
      if (src == null) continue;
      for (final s in screens.keys) {
        if (RegExp(r'\b' + RegExp.escape(s) + r'\b').hasMatch(src)) {
          if (reached.add(s)) next.add(screens[s]!);
        }
      }
      // also pull in any lib file a reached file imports
      for (final m in RegExp(r'''import ['"]package:rafiq/([^'"]+)['"]''')
          .allMatches(src)) {
        next.add('lib/${m.group(1)}');
      }
    }
    frontier = next.where((p) => files.containsKey(p)).toSet();
  }

  final unreachable = screens.keys.where((s) => !reached.contains(s)).toList()
    ..sort();

  stdout.writeln('files: ${files.length}');
  stdout.writeln('screens: ${screens.length}');
  stdout.writeln('reachable screens: ${reached.length}');
  stdout.writeln('UNREACHABLE: ${unreachable.length}');
  for (final s in unreachable) {
    stdout.writeln('  $s  (${screens[s]})');
  }
}
