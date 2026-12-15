import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/llamadart_chat_engine.dart';

/// Construction-level checks only: loading a GGUF needs the native
/// runtime, which a unit test must not pretend to exercise. The engine
/// selection wiring and on-device tok/s measurement are covered by the
/// manual device pass recorded in docs/STATUS.md.
void main() {
  group('LlamaDartChatEngine (spike)', () {
    test('reports no model while the GGUF file is absent', () {
      final engine = LlamaDartChatEngine(
        modelPath:
            '${Directory.systemTemp.path}${Platform.pathSeparator}nope.gguf',
        modelIdForReport: 'qwen3-1.7b-gguf',
      );

      expect(engine.hasModel, isFalse);
      expect(engine.activeModelId, isNull);
    });

    test('reports the catalog id once the file exists', () async {
      final dir = await Directory.systemTemp.createTemp('llamadart_spike');
      addTearDown(() async {
        if (dir.existsSync()) await dir.delete(recursive: true);
      });
      final path = '${dir.path}${Platform.pathSeparator}model.gguf';
      await File(path).writeAsBytes(<int>[0]);

      final engine = LlamaDartChatEngine(
        modelPath: path,
        modelIdForReport: 'qwen3-1.7b-gguf',
      );

      expect(engine.hasModel, isTrue);
      expect(engine.activeModelId, 'qwen3-1.7b-gguf');
      expect(engine.threads, 3);
    });
  });
}
