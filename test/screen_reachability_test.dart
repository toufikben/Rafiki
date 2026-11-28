import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A screen class that nothing constructs is a screen nobody can open.
///
/// This is not a style rule. The first device pass found social stories
/// unreachable because a modal sheet cut its last rows off, and the interface
/// pass moved ten tools out of that sheet. The cheapest way to keep that from
/// happening again silently is to assert, on the source, that every
/// `*Screen` class in `lib/features` is named somewhere outside its own
/// declaration - a `builder: (_) => const FooScreen()`, a `case`, a switch arm.
///
/// The declaration line itself is excluded so a class that only exists is not
/// counted as reachable by its own `class FooScreen extends ...` line.
void main() {
  test('every screen is constructed somewhere', () {
    final root = Directory('lib');
    expect(root.existsSync(), isTrue, reason: 'run from the project root');

    final files = <String, String>{};
    for (final entity in root.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      files[entity.path.replaceAll(r'\', '/')] = entity.readAsStringSync();
    }

    final screens = <String, String>{}; // class -> file
    for (final entry in files.entries) {
      for (final match in RegExp(r'^class (\w+Screen)\b', multiLine: true)
          .allMatches(entry.value)) {
        screens[match.group(1)!] = entry.key;
      }
    }

    expect(screens, isNotEmpty, reason: 'no screens found: wrong root?');

    final orphans = <String>[];
    for (final screen in screens.entries) {
      final declaration = RegExp(
        r'^\s*class ' + screen.key + r'\b',
        multiLine: true,
      );
      var constructed = false;
      for (final file in files.entries) {
        final source = declaration.hasMatch(file.value)
            ? file.value.replaceFirst(declaration, '')
            : file.value;
        if (RegExp(r'\b' + screen.key + r'\b').hasMatch(source)) {
          constructed = true;
          break;
        }
      }
      if (!constructed) {
        orphans.add('${screen.key} (${screen.value})');
      }
    }

    expect(
      orphans,
      isEmpty,
      reason: 'these screens are declared but never opened: $orphans',
    );
  });

  test('the five tabs are the five the shell names', () {
    final shell = File('lib/features/shell/app_shell.dart').readAsStringSync();
    for (final page in const [
      'HomeScreen()',
      'ChatScreen()',
      'CalmScreen()',
      'WellbeingScreen()',
      'MoreScreen()',
    ]) {
      expect(shell.contains(page), isTrue, reason: 'shell lost $page');
    }
    // Five, and not six: a sixth destination leaves 60 dp per label on a
    // 360 dp phone, and the Arabic labels are longer than the English ones.
    expect(RegExp(r'NavigationDestination\(').allMatches(shell).length, 5);
  });
}
