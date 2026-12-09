// Encoding gate for the working tree.
//
// Run by `flutter test test/source_encoding_test.dart` in CI, and directly by
// the pre-commit hook (`.githooks/pre-commit`) so damage is refused at the
// moment it is written rather than after a full CI round trip.
//
// This exists because the previous session lost an entire Arabic block to an
// editor that read UTF-8 through the Windows console codepage, and repaired it
// with 170 hand-written reverse conversions. A check that runs after the fact
// caught the damage; nothing prevented it.
//
// Deliberately dependency-free: no `package:` imports, so it runs under
// `dart run tool/check_encoding.dart` without a resolved package config.
import 'dart:convert';
import 'dart:io';

/// Directories that can hold text a human reads or a build interprets.
const roots = <String>[
  'lib',
  'test',
  'tool',
  'docs',
  '.github',
  'assets',
  'android/app/src/main/res',
  'integration_test',
];

const textExtensions = <String>{
  '.dart',
  '.arb',
  '.md',
  '.yml',
  '.yaml',
  '.json',
  '.xml',
  '.html',
  '.css',
  '.js',
  '.kt',
  '.gradle',
  '.kts',
  '.properties',
  '.txt',
  '.sh',
};

const skippedDirectories = <String>{
  'build',
  '.dart_tool',
  '.git',
  'node_modules',
  'Pods',
  '.gradle',
};

/// Characters that only appear when UTF-8 bytes were read as Windows-1252
/// and written back out.
const cp1252Leads = <int>{
  0x00C2,
  0x00C3,
  0x00D8,
  0x00D9,
  0x00DA,
  0x00DB,
  0x00DC,
  0x00DD,
  0x00DE,
  0x00E2,
};

bool _isArabic(int rune) =>
    (rune >= 0x0600 && rune <= 0x06FF) ||
    (rune >= 0x0750 && rune <= 0x077F) ||
    (rune >= 0x08A0 && rune <= 0x08FF);

class Finding {
  Finding(this.path, this.problem);
  final String path;
  final String problem;
  @override
  String toString() => '  $path: $problem';
}

List<File> collectSources() {
  final files = <File>[];
  for (final root in roots) {
    final dir = Directory(root);
    if (!dir.existsSync()) continue;
    for (final entity in dir.listSync(recursive: true)) {
      if (entity is! File) continue;
      final path = entity.path.replaceAll(r'\', '/');
      if (skippedDirectories.any((s) => path.split('/').contains(s))) continue;
      final dot = path.lastIndexOf('.');
      if (dot < 0) continue;
      if (!textExtensions.contains(path.substring(dot).toLowerCase())) continue;
      files.add(entity);
    }
  }
  return files;
}

/// Checks one file. Returns every problem found, not just the first, because a
/// developer fixing an encoding problem wants the whole list.
List<Finding> checkFile(File file) {
  final findings = <Finding>[];
  final bytes = file.readAsBytesSync();
  final path = file.path.replaceAll(r'\', '/');

  if (bytes.length >= 3 &&
      bytes[0] == 0xEF &&
      bytes[1] == 0xBB &&
      bytes[2] == 0xBF) {
    findings.add(Finding(path, 'starts with a UTF-8 BOM'));
  }

  String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException catch (e) {
    return [Finding(path, 'invalid UTF-8 (${e.message})')] + findings;
  }

  if (text.contains('\uFFFD')) {
    findings.add(Finding(path, 'contains U+FFFD replacement characters'));
  }

  final runes = text.runes.toList();
  for (var i = 0; i < runes.length - 1; i++) {
    if (cp1252Leads.contains(runes[i]) && runes[i + 1] > 0x7F) {
      final start = i < 20 ? 0 : i - 20;
      final end = i + 20 > runes.length ? runes.length : i + 20;
      final context = String.fromCharCodes(runes.sublist(start, end)).trim();
      findings.add(Finding(path, 'Windows-1252 mojibake near "$context"'));
      break;
    }
  }

  for (var i = 1; i < runes.length - 1; i++) {
    if (runes[i] == 0x00AD &&
        _isArabic(runes[i - 1]) &&
        _isArabic(runes[i + 1])) {
      findings.add(Finding(path, 'soft hyphen inside an Arabic word'));
      break;
    }
  }

  for (var i = 1; i < runes.length; i++) {
    if (runes[i] >= 0xD800 && runes[i] <= 0xDFFF) {
      findings.add(Finding(path, 'lone surrogate at rune $i'));
      break;
    }
  }

  for (final rune in runes) {
    if ((rune >= 0xFB50 && rune <= 0xFDFF) ||
        (rune >= 0xFE70 && rune <= 0xFEFF)) {
      findings.add(Finding(
          path, 'Arabic presentation form U+${rune.toRadixString(16)}'));
      break;
    }
  }

  return findings;
}

/// Runs the whole tree and prints a report. Returns the process exit code.
int run({List<String>? only}) {
  final all = only == null || only.isEmpty
      ? collectSources()
      : only.map(File.new).toList();
  final findings = <Finding>[];
  for (final file in all) {
    if (!file.existsSync()) continue;
    findings.addAll(checkFile(file));
  }
  if (findings.isEmpty) {
    stdout.writeln('encoding: ${all.length} files clean');
    return 0;
  }
  stderr.writeln('encoding: ${findings.length} problem(s) in ${all.length} '
      'scanned files');
  for (final finding in findings) {
    stderr.writeln(finding);
  }
  stderr.writeln('');
  stderr
      .writeln('Arabic damage is invisible in the console. Verify with bytes:');
  stderr.writeln(
      r'  [Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes("path"))');
  return 1;
}

Future<void> main(List<String> args) async {
  exitCode = run(only: args);
}
