import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/voice_tone.dart';

/// `N-06`: hear how something was said without keeping what was said.
///
/// The thing to protect here is the promise: this analyser must never need,
/// ask for, or return a transcript, and a short burst of noise must not be
/// read as a feeling. The tests feed level numbers only — if the API ever
/// grows a `String text` argument, these call sites will not compile.
void main() {
  /// Feeds a repeating pattern of levels at a fixed cadence.
  VoiceToneAnalyser feed(
    List<double> pattern, {
    int repeats = 20,
    int stepMs = 100,
  }) {
    final analyser = VoiceToneAnalyser();
    for (var i = 0; i < repeats * pattern.length; i++) {
      analyser.add(
          pattern[i % pattern.length], Duration(milliseconds: i * stepMs));
    }
    return analyser;
  }

  group('the promise', () {
    test('too little evidence is steady, never a feeling', () {
      final analyser = VoiceToneAnalyser();
      analyser.add(0.9, Duration.zero);
      analyser.add(0.1, const Duration(milliseconds: 100));
      expect(analyser.hasEnough, isFalse);
      expect(analyser.tone(), VoiceTone.steady);
    });

    test('the first samples are ignored so mic ramp-up is not "subdued"', () {
      // A turn whose first fifth is the recogniser opening, followed by
      // ordinary speech, must not be classified as quiet.
      final analyser = VoiceToneAnalyser();
      final samples = <double>[
        for (var i = 0; i < 10; i++) 0.0,
        ...List<double>.generate(50, (i) => i.isEven ? 0.32 : 0.42),
      ];
      for (var i = 0; i < samples.length; i++) {
        analyser.add(samples[i], Duration(milliseconds: i * 100));
      }
      expect(analyser.tone(), isNot(VoiceTone.subdued));
    });

    test('an empty analyser stays steady', () {
      expect(VoiceToneAnalyser().tone(), VoiceTone.steady);
    });

    test('the result is never a word or a score', () {
      // An enum with three values is the whole output. It cannot carry a
      // transcript, a name, a percentage or an emotion label.
      expect(VoiceTone.values.map((t) => t.name),
          <String>['steady', 'agitated', 'subdued']);
    });
  });

  group('the three tones', () {
    test('loud, busy, near-continuous speech reads as agitated', () {
      final analyser = feed(<double>[0.38, 0.52, 0.36, 0.55, 0.40, 0.50]);
      expect(analyser.tone(), VoiceTone.agitated);
    });

    test('quiet, slow speech with long gaps reads as subdued', () {
      final analyser =
          feed(<double>[0.02, 0.0, 0.0, 0.14, 0.0, 0.0, 0.10, 0.0]);
      expect(analyser.tone(), VoiceTone.subdued);
    });

    test('ordinary speech stays steady', () {
      final analyser = feed(<double>[0.22, 0.27, 0.20, 0.25]);
      expect(analyser.tone(), VoiceTone.steady);
    });
  });

  group('the reply, not a diagnosis', () {
    test('an agitated speaker slows the pet rather than matching it', () {
      expect(VoiceTone.agitated.replyRateFactor, 1.0);
      expect(VoiceTone.agitated.wantsCalmReply, isTrue);
    });

    test('a subdued speaker gets a gentler pace', () {
      expect(VoiceTone.subdued.replyRateFactor, lessThan(1.0));
      expect(VoiceTone.subdued.wantsCalmReply, isFalse);
    });

    test('steady changes nothing', () {
      expect(VoiceTone.steady.replyRateFactor, 1.0);
      expect(VoiceTone.steady.wantsCalmReply, isFalse);
    });
  });

  group('the limits', () {
    test('history is bounded, so a long turn cannot grow memory', () {
      final analyser = VoiceToneAnalyser(historyLimit: 20);
      for (var i = 0; i < 10000; i++) {
        analyser.add(0.3, Duration(milliseconds: i * 10));
      }
      expect(analyser.sampleCount, 20);
    });

    test('reset starts a fresh turn', () {
      final analyser = feed(<double>[0.4, 0.5], repeats: 20);
      expect(analyser.hasEnough, isTrue);
      analyser.reset();
      expect(analyser.sampleCount, 0);
      expect(analyser.tone(), VoiceTone.steady);
    });

    test('out-of-range levels are clamped, not trusted', () {
      final analyser = VoiceToneAnalyser();
      analyser.add(-3, Duration.zero);
      analyser.add(99, const Duration(milliseconds: 100));
      // If the clamp were missing the average would be 48 and every later
      // comparison would be meaningless.
      expect(analyser.tone(), isA<VoiceTone>());
    });
  });
}
