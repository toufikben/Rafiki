import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/voice_pcm.dart';

List<double> _tone(int samples, {int sampleRate = 16000, double amp = 0.2}) {
  return List<double>.generate(samples, (i) {
    final t = i / sampleRate;
    return amp * math.sin(2 * math.pi * 220 * t);
  });
}

List<double> _silence(int samples) => List<double>.filled(samples, 0);

void main() {
  const sr = 16000;

  test('empty and silent audio are returned unchanged', () {
    expect(tightenSpeechSilence(const [], sampleRate: sr), isEmpty);
    final silent = _silence(8000);
    expect(tightenSpeechSilence(silent, sampleRate: sr), same(silent));
  });

  test('trims leading/trailing silence and caps a long internal gap', () {
    final tone = _tone(8000);
    final input = <double>[
      ..._silence(8000), // 500 ms lead
      ...tone, // 500 ms speech
      ..._silence(6400), // 400 ms gap
      ...tone, // 500 ms speech
      ..._silence(11200), // 700 ms tail
    ];
    final out = tightenSpeechSilence(input, sampleRate: sr);
    // Expected: 20 lead + 500 + 130 gap + 500 + 50 tail = 1200 ms.
    expect(out.length, greaterThan((1.15 * sr).round()));
    expect(out.length, lessThan((1.28 * sr).round()));
    expect(input.length, (2.6 * sr).round());
  });

  test('short gaps and speech samples are preserved', () {
    final tone = _tone(4000);
    final input = <double>[
      ..._silence(16), // 1 ms lead
      ...tone,
      ..._silence(320), // 20 ms gap, under the cap
      ...tone,
      ..._silence(16), // 1 ms tail
    ];
    final out = tightenSpeechSilence(input, sampleRate: sr);
    expect(out.length, input.length);
    final peak = out.reduce((a, b) => a.abs() > b.abs() ? a : b).abs();
    expect(peak, closeTo(0.2, 0.01));
  });

  test('quiet non-zero room noise is still treated as silence', () {
    final noisy = List<double>.filled(16000, 0.0005);
    final tone = _tone(8000);
    final out = tightenSpeechSilence(
      [...noisy, ...tone, ...noisy],
      sampleRate: sr,
    );
    expect(out.length, lessThan((0.7 * sr).round()));
    expect(out.length, greaterThan((0.4 * sr).round()));
  });
}
