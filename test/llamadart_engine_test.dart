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
      // Hosts are not Android phones: detection falls back to 3.
      expect(engine.threads, 3);
    });
  });

  group('llamaThreadsForTopScores', () {
    test('Helio G85 topology (2 strong + 6 weak) sizes to 2 threads', () {
      // cpu_capacity: A55 cluster ~512, A75 cluster 1024. A third thread
      // would land on an A55 and stall every ggml barrier.
      expect(
        llamaThreadsForTopScores(
          const [512, 512, 512, 512, 512, 512, 1024, 1024],
        ),
        2,
      );
    });

    test('frequency fallback needs the tighter ratio (A55 clocks high)', () {
      // G85 max freqs: A55 1.8 GHz is 90% of the A75's 2.0 GHz, so the
      // default 0.7 ratio would count all eight cores as "big".
      final freqs = const [
        1800000,
        1800000,
        1800000,
        1800000,
        1800000,
        1800000,
        2000000,
        2000000,
      ];
      expect(llamaThreadsForTopScores(freqs, bigRatio: 0.92), 2);
    });

    test('Tensor-like topology (1 prime + 3 gold + 4 silver) sizes to 4', () {
      expect(
        llamaThreadsForTopScores(
          const [420, 420, 420, 420, 800, 800, 800, 1024],
        ),
        4,
      );
    });

    test('homogeneous cores clamp at 4', () {
      expect(
        llamaThreadsForTopScores(
          const [1024, 1024, 1024, 1024, 1024, 1024, 1024, 1024],
        ),
        4,
      );
    });

    test('unreadable topology keeps the historical default of 3', () {
      expect(llamaThreadsForTopScores(const []), 3);
      expect(llamaThreadsForTopScores(const [0, 0]), 3);
    });
  });
}
