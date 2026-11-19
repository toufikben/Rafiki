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

  test('every sound is real 16-bit PCM audio, not an empty placeholder', () {
    // Existence is not enough: a zero-byte or header-only file passes a
    // path check and plays silence, which is the same user experience as the
    // missing file this suite exists to catch.
    for (final entity in Directory('assets/sounds/dog').listSync()) {
      if (entity is! File) continue;
      if (!entity.path.endsWith('.wav')) continue;
      final name = entity.uri.pathSegments.last;
      final bytes = entity.readAsBytesSync();
      expect(bytes.length, greaterThan(1000),
          reason: '$name is too small to hold audio');
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF',
          reason: '$name is not a RIFF file');
      expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE',
          reason: '$name is not a WAVE file');
      expect(bytes[34] | (bytes[35] << 8), 16,
          reason: '$name is not 16-bit PCM');
    }
  });

  test('a cue does not quietly borrow another cue\'s recording', () {
    // Three cues used to point at a file that meant something else: a sad
    // dog's whine played the full howl, a rabbit's squeak was the UI button
    // pop, and a rabbit's footstep was the landing thud. None of that is
    // detectable from the source, so the pairs are pinned here.
    final borrowings = <(String, String)>[
      ('whine.wav', 'howl.wav'),
      ('bunny_squeak.wav', 'boop.wav'),
      ('bunny_step.wav', 'thud.wav'),
    ];
    for (final (own, borrowed) in borrowings) {
      final a = File('assets/sounds/dog/$own').readAsBytesSync();
      final b = File('assets/sounds/dog/$borrowed').readAsBytesSync();
      expect(a, isNot(equals(b)),
          reason: '$own is byte-identical to $borrowed');
    }
  });
}
