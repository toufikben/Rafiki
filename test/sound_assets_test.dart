import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A sound the code asks for but the APK does not ship is silence on the
/// phone and no error anywhere. This reads the mixer's source and checks
/// every asset it can name.
void main() {
  final source = File('lib/services/audio_service.dart').readAsStringSync();

  test('every literal sound path exists in assets/', () {
    final paths = RegExp(r"'(sounds/[^'$]+\.(?:wav|mp3|ogg))'")
        .allMatches(source)
        .map((m) => m.group(1)!)
        .toSet();
    expect(paths, isNotEmpty);
    for (final path in paths) {
      expect(File('assets/$path').existsSync(), isTrue, reason: path);
    }
  });

  test('every numbered variant exists (bark, yip, step)', () {
    final variants = RegExp(r"_variant\('(\w+)', (\d+)\)")
        .allMatches(source)
        .map((m) => (m.group(1)!, int.parse(m.group(2)!)));
    for (final (name, count) in variants) {
      for (var i = 1; i <= count; i++) {
        expect(File('assets/sounds/dog/${name}_$i.wav').existsSync(), isTrue,
            reason: '${name}_$i');
      }
    }
    for (var i = 1; i <= 3; i++) {
      expect(File('assets/sounds/dog/step_$i.wav').existsSync(), isTrue);
    }
  });

  test('every shipped dog sound is documented with its source', () {
    final doc = File('assets/sounds/DOG_SOUNDS.md').readAsStringSync();
    for (final file in Directory('assets/sounds/dog').listSync()) {
      final name = file.uri.pathSegments.last;
      final stem = name.replaceAll(RegExp(r'(_\d+)?\.wav$'), '');
      expect(doc, contains(stem), reason: '$name is not in DOG_SOUNDS.md');
    }
  });
}
