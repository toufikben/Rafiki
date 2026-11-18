import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards the source tree against the class of damage that silently broke
/// this app once: Arabic text replaced by Windows-1252 artifacts, a UTF-8
/// BOM prepended to a file, or an entire Arabic block wiped by an editor
/// that read UTF-8 through the console codepage.
///
/// None of those produce a compile error. The app builds, the tests that
/// exist still pass, and the pet simply answers in the wrong language or
/// never matches an Arabic keyword. This file is the check that would have
/// caught it in seconds instead of after a full CI round trip.
///
/// The first version of this guard looked only at `lib` and `test`, and only
/// at `.dart` and `.arb`. That blind spot was occupied: the CI workflow
/// (`.github/workflows/flutter-build.yml`) carried four genuine cp1252
/// sequences for months while every test stayed green. A guard that does not
/// cover the tree is a guard for a directory.
void main() {
  /// Directories that can hold text a human reads, a build interprets, or an
  /// editor rewrites. `lib` and `test` are the code; the rest are the places
  /// Arabic and punctuation actually leaked into and rotted.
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

  /// Extensions that hold text. Binary assets are excluded on purpose:
  /// a PNG with a byte that looks like `â` is not damage.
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

  /// Directories never worth scanning: build output, generated code, the
  /// dependency cache, and git's own store.
  const skippedDirectories = <String>{
    'build',
    '.dart_tool',
    '.git',
    'node_modules',
    'Pods',
    '.gradle',
  };

  /// Files whose Arabic content is load-bearing, with the minimum number of
  /// Arabic characters each must keep. A drop below the floor means a block
  /// was lost, which is exactly what happened to the persona prompt.
  const arabicFloors = <String, int>{
    'lib/ai/local_chat_service.dart': 800,
    'lib/ai/chat_fallback_policy.dart': 100,
    'lib/ai/ai_service.dart': 15,
    'lib/ai/reply_guard.dart': 100,
    'lib/wellbeing/crisis_guard.dart': 200,
    'lib/engine/voice_commands.dart': 200,
    'lib/features/alarm/story_screen.dart': 1000,
    'lib/features/diary/diary_screen.dart': 120,
    'lib/features/home/home_screen.dart': 15,
    'lib/l10n/app_ar.arb': 9000,
  };

  final sourcesCache = <String, List<File>>{};

  List<File> sources() => sourcesCache.putIfAbsent('all', () {
        final files = <File>[];
        for (final root in roots) {
          final dir = Directory(root);
          if (!dir.existsSync()) continue;
          for (final entity in dir.listSync(recursive: true)) {
            if (entity is! File) continue;
            final path = entity.path.replaceAll(r'\', '/');
            if (skippedDirectories.any(
                (skip) => path.split('/').contains(skip))) {
              continue;
            }
            final dot = path.lastIndexOf('.');
            if (dot < 0) continue;
            if (!textExtensions.contains(path.substring(dot).toLowerCase())) {
              continue;
            }
            files.add(entity);
          }
        }
        return files;
      });

  /// Characters that only appear when UTF-8 bytes were read as Windows-1252
  /// and written back out. Arabic never contains them.
  const cp1252Leads = {
    0x00C2, // Â
    0x00C3, // Ã
    0x00D8, // Ø
    0x00D9, // Ù
    0x00DA, // Ú
    0x00DB, // Û
    0x00DC, // Ü
    0x00DD, // Ý
    0x00DE, // Þ
    0x00E2, // â
  };

  bool isArabic(int rune) =>
      (rune >= 0x0600 && rune <= 0x06FF) ||
      (rune >= 0x0750 && rune <= 0x077F) ||
      (rune >= 0x08A0 && rune <= 0x08FF);

  group('source encoding', () {
    test('the guard is scanning a tree, not a directory', () {
      // A guard that silently scans nothing passes every assertion below.
      // This test exists so an empty or mis-rooted scan fails loudly.
      final files = sources();
      expect(files.length, greaterThan(150),
          reason: 'encoding guard found only ${files.length} files');
      final hasArb = files.any((f) => f.path.endsWith('.arb'));
      final hasWorkflow = files.any((f) => f.path.endsWith('.yml'));
      expect(hasArb, isTrue, reason: 'ARB catalogues are not being scanned');
      expect(hasWorkflow, isTrue, reason: 'CI workflows are not being scanned');
    });

    test('every source file is valid UTF-8 with no replacement characters',
        () {
      final broken = <String>[];
      for (final file in sources()) {
        final bytes = file.readAsBytesSync();
        try {
          final text = utf8.decode(bytes);
          // A replacement char means the decoder had to guess.
          if (text.contains('\uFFFD')) {
            broken.add('${file.path}: contains U+FFFD');
          }
        } on FormatException catch (e) {
          broken.add('${file.path}: invalid UTF-8 (${e.message})');
        }
      }
      expect(broken, isEmpty, reason: broken.join('\n'));
    });

    test('no source file starts with a byte order mark', () {
      final bommed = <String>[];
      for (final file in sources()) {
        final bytes = file.readAsBytesSync();
        if (bytes.length >= 3 &&
            bytes[0] == 0xEF &&
            bytes[1] == 0xBB &&
            bytes[2] == 0xBF) {
          bommed.add(file.path);
        }
      }
      expect(bommed, isEmpty,
          reason: 'A UTF-8 BOM breaks the analyzer:\n${bommed.join('\n')}');
    });

    test('no source file contains Windows-1252 mojibake', () {
      final damaged = <String>[];
      for (final file in sources()) {
        final text = utf8.decode(file.readAsBytesSync(), allowMalformed: true);
        final runes = text.runes.toList();
        for (var i = 0; i < runes.length - 1; i++) {
          if (cp1252Leads.contains(runes[i]) && runes[i + 1] > 0x7F) {
            final start = i < 20 ? 0 : i - 20;
            final end = i + 20 > runes.length ? runes.length : i + 20;
            final context =
                String.fromCharCodes(runes.sublist(start, end)).trim();
            damaged.add('${file.path}: "$context"');
            break; // one report per file is enough to act on
          }
        }
      }
      expect(damaged, isEmpty,
          reason: 'UTF-8 text was read through the wrong codepage:\n'
              '${damaged.join('\n')}');
    });

    test('no source file contains a soft hyphen inside Arabic text', () {
      final damaged = <String>[];
      for (final file in sources()) {
        final text = utf8.decode(file.readAsBytesSync(), allowMalformed: true);
        final runes = text.runes.toList();
        for (var i = 1; i < runes.length - 1; i++) {
          if (runes[i] == 0x00AD &&
              isArabic(runes[i - 1]) &&
              isArabic(runes[i + 1])) {
            damaged.add(file.path);
            break;
          }
        }
      }
      expect(damaged, isEmpty,
          reason: 'A soft hyphen split an Arabic word:\n${damaged.join('\n')}');
    });

    test('no source file contains a lone Arabic letter presentation form', () {
      // U+FB50..U+FDFF and U+FE70..U+FEFF are presentation forms. Legitimate
      // only in a font; in source they mean something re-encoded the text
      // instead of copying it.
      final damaged = <String>[];
      for (final file in sources()) {
        final text = utf8.decode(file.readAsBytesSync(), allowMalformed: true);
        for (final rune in text.runes) {
          if ((rune >= 0xFB50 && rune <= 0xFDFF) ||
              (rune >= 0xFE70 && rune <= 0xFEFF)) {
            damaged.add('${file.path}: U+${rune.toRadixString(16)}');
            break;
          }
        }
      }
      expect(damaged, isEmpty,
          reason: 'Arabic presentation forms in source:\n${damaged.join('\n')}');
    });

    test('no source file mixes an Arabic letter with a Latin surrogate', () {
      // The specific signature of a truncated UTF-8 write: an Arabic word
      // that ends mid-codepoint, leaving a lone surrogate next to it.
      final damaged = <String>[];
      for (final file in sources()) {
        final text = utf8.decode(file.readAsBytesSync(), allowMalformed: true);
        final runes = text.runes.toList();
        for (var i = 1; i < runes.length; i++) {
          if (runes[i] >= 0xD800 && runes[i] <= 0xDFFF) {
            damaged.add('${file.path}: lone surrogate at $i');
            break;
          }
        }
      }
      expect(damaged, isEmpty, reason: damaged.join('\n'));
    });

    test('files with load-bearing Arabic keep their Arabic', () {
      final short = <String>[];
      arabicFloors.forEach((path, floor) {
        final file = File(path);
        if (!file.existsSync()) return;
        final text = utf8.decode(file.readAsBytesSync(), allowMalformed: true);
        final count = text.runes.where(isArabic).length;
        if (count < floor) {
          short.add('$path: $count Arabic chars, expected at least $floor');
        }
      });
      expect(short, isEmpty,
          reason: 'Arabic text was lost from these files:\n'
              '${short.join('\n')}');
    });
  });

  group('localisation files', () {
    test('the Arabic and English ARB files declare the same keys', () {
      Map<String, dynamic> read(String path) =>
          jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

      Set<String> keys(Map<String, dynamic> arb) =>
          arb.keys.where((k) => !k.startsWith('@')).toSet();

      final en = keys(read('lib/l10n/app_en.arb'));
      final ar = keys(read('lib/l10n/app_ar.arb'));

      expect(ar.difference(en), isEmpty,
          reason: 'Arabic declares keys English does not');
      expect(en.difference(ar), isEmpty,
          reason: 'English declares keys Arabic does not');
    });

    test('no Arabic string is empty', () {
      final arb =
          jsonDecode(File('lib/l10n/app_ar.arb').readAsStringSync())
              as Map<String, dynamic>;
      final empty = <String>[];
      arb.forEach((key, value) {
        if (key.startsWith('@')) return;
        if (value is String && value.trim().isEmpty) empty.add(key);
      });
      expect(empty, isEmpty, reason: 'Empty Arabic strings: $empty');
    });

    test('every Arabic placeholder survives translation', () {
      // A dropped {name} in Arabic is a silent runtime exception on that
      // string only, which no compile step catches. ICU `select` arms
      // (`f{...}`, `other{...}`) nest their braces, and the two catalogues
      // legitimately disagree about where `{name}` sits: English puts it
      // outside the select, Arabic puts it inside both arms. So the check is
      // the *set* of names, not their position, and a brace preceded by an
      // identifier character is a select arm rather than a placeholder.
      final en = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync())
          as Map<String, dynamic>;
      final ar = jsonDecode(File('lib/l10n/app_ar.arb').readAsStringSync())
          as Map<String, dynamic>;
      final placeholders = RegExp(r'(?:^|[^\w])\{(\w+)(?=[,}])');
      Set<String> names(String source) =>
          placeholders.allMatches(source).map((m) => m.group(1)!).toSet();
      final broken = <String>[];
      en.forEach((key, value) {
        if (key.startsWith('@')) return;
        if (value is! String) return;
        final arValue = ar[key];
        if (arValue is! String) return;
        final enNames = names(value);
        final arNames = names(arValue);
        // One direction only. Arabic legitimately *adds* placeholders: it
        // wraps a line in `{gender, select, ...}` to inflect verbs and
        // pronouns, which English does not need. That addition is checked by
        // the l10n generator at compile time, because the generated method
        // signature comes from the metadata. A placeholder the Arabic string
        // *drops* is the silent bug: the method is still generated, the call
        // site still compiles, and the string throws only when it is shown.
        final lost = enNames.difference(arNames);
        if (lost.isNotEmpty) {
          broken.add('$key: Arabic dropped $lost (en=$enNames ar=$arNames)');
        }
      });
      expect(broken, isEmpty,
          reason: 'Placeholder mismatch between catalogues:\n'
              '${broken.join('\n')}');
    });
  });
}
