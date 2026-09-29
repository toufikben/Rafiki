import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The render code is the one place where a whole frame is spent, and a single
/// call there is paid sixty times a second on the weakest phone the app has to
/// support. Some of it cannot be probed from a test canvas because it lives in
/// a private painter, so it is guarded where it is written instead.
void main() {
  const hotPath = [
    'lib/render/pet_2d/flat_pet_parts.dart',
    'lib/render/pet_2d/flat_dog_painter.dart',
    'lib/render/pet_2d/pet_speech_bubble.dart',
  ];

  for (final path in hotPath) {
    test('$path builds no offscreen mask', () {
      final source = _codeOnly(File(path).readAsStringSync());

      expect(source, isNot(contains('MaskFilter')),
          reason: 'a blur turns the shape it paints into an offscreen mask');
      expect(source, isNot(contains('drawShadow')),
          reason: 'drawShadow is a save-layer plus a blur in one call');
    });
  }
}

final RegExp _comment = RegExp(r'//.*|/\*[\s\S]*?\*/');

/// The file with its commentary taken out, so this guards what the code calls
/// rather than what a comment is willing to name. Run 36637750671 read two
/// failures here from prose explaining why the blur is gone.
String _codeOnly(String source) => source.replaceAll(_comment, '');
