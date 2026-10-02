import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The cold start is the one cost every user pays before they see the pet.
/// The native LLM engine's registration is awaited by `FlutterGemma.initialize`
/// (it restores the active model), and nothing in the first frame needs it, so
/// `main` must reach `runApp` first. That ordering cannot be executed in a
/// test without booting the engine, so it is guarded where it is written.
void main() {
  test('the first frame does not wait for the AI engine', () {
    final source = _codeOnly(File('lib/main.dart').readAsStringSync());

    final runAppAt = source.indexOf('runApp(');
    final engineInitAt = source.indexOf('FlutterGemma.initialize(');

    expect(runAppAt, isNot(-1), reason: 'main() must start the app');
    expect(engineInitAt, isNot(-1),
        reason: 'the AI engine must still be registered for chat to work');
    expect(runAppAt, lessThan(engineInitAt),
        reason: 'a measured cold start on the Realme ran 9.9 s with '
            'FlutterGemma.initialize awaited before the first frame');
  });
}

final RegExp _comment = RegExp(r'//.*|/\*[\s\S]*?\*/');

/// The file with its commentary taken out, so this guards what the code calls
/// rather than what a comment is willing to name — the same trap the paint
/// budget test hit when prose about the blur broke its scan.
String _codeOnly(String source) => source.replaceAll(_comment, '');
