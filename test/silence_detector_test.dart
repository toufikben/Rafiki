import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/services/silence_detector.dart';

/// A clock the test owns, so a detector fed in several batches sees time move
/// forward across them.
class _Clock {
  DateTime _now = DateTime(2026, 11, 29, 12);
  Duration _elapsed = Duration.zero;

  DateTime tick(Duration step) {
    _now = _now.add(step);
    _elapsed += step;
    return _now;
  }

  Duration get elapsed => _elapsed;
}

/// `N-14`: the missing half of the voice pipeline.
///
/// The recogniser ends a turn after `pauseFor` seconds *without a recognition
/// result*, which is not the same as seconds without speech. These tests pin
/// the detector that reads the microphone level instead, because getting it
/// wrong is felt immediately: too eager and it cuts a person off mid-sentence,
/// too patient and the mic stays open in a quiet room forever.
void main() {
  /// Feeds a level repeatedly at a fixed step and returns the times it fired.
  ///
  /// The clock lives outside the call so a second batch continues from where
  /// the first stopped: a timestamp that goes backwards adds no time by design,
  /// which would silently hide a countdown that had in fact advanced.
  final clock = _Clock();
  List<Duration> run(
    SilenceDetector detector,
    List<(double level, int count)> samples, {
    Duration step = const Duration(milliseconds: 100),
  }) {
    final firedAt = <Duration>[];
    for (final (level, count) in samples) {
      for (var i = 0; i < count; i++) {
        if (detector.feed(level, clock.tick(step))) {
          firedAt.add(clock.elapsed);
        }
      }
    }
    return firedAt;
  }

  group('waiting for speech', () {
    test('a quiet room never ends the turn', () {
      // Someone taps the mic and then says nothing. The app must wait for
      // them rather than closing after a couple of seconds of room noise.
      final detector = SilenceDetector();
      run(detector, [(0.0, 40)]);
      expect(detector.finished, isFalse);
      expect(detector.speechHeard, isFalse);
      expect(detector.progress, 0);
    });

    test('a door closing is not speech', () {
      // One loud sample well below the speech threshold duration must not
      // arm the silence count, or the next pause would close the mic.
      final detector = SilenceDetector();
      run(detector, [(0.0, 10), (0.5, 1), (0.0, 20)]);
      expect(detector.speechHeard, isFalse);
      expect(detector.finished, isFalse);
    });

    test('sustained speech arms the detector', () {
      final detector = SilenceDetector();
      run(detector, [(0.4, 5)]);
      expect(detector.speechHeard, isTrue);
      expect(detector.finished, isFalse);
    });
  });

  group('counting silence', () {
    test('a short pause inside a sentence does not end it', () {
      final detector = SilenceDetector(
        silenceFor: const Duration(milliseconds: 1600),
      );
      // Speech, then a 700 ms pause (thinking of the next word), then speech.
      final fired = run(detector, [(0.4, 5), (0.0, 7), (0.4, 5)]);
      expect(fired, isEmpty);
      expect(detector.finished, isFalse);
    });

    test('a real pause ends the turn once', () {
      final detector = SilenceDetector(
        silenceFor: const Duration(milliseconds: 1600),
      );
      final fired = run(detector, [(0.4, 5), (0.0, 30)]);
      expect(fired, hasLength(1));
      expect(detector.finished, isTrue);
    });

    test('it fires once and then ignores further samples', () {
      final detector = SilenceDetector(
        silenceFor: const Duration(milliseconds: 500),
      );
      final fired = run(detector, [(0.4, 5), (0.0, 60)]);
      expect(fired, hasLength(1));
    });

    test('speech after silence resets the count', () {
      final detector = SilenceDetector(
        silenceFor: const Duration(milliseconds: 1000),
      );
      // 900 ms quiet is not enough; the next loud sample must clear it.
      run(detector, [(0.4, 5), (0.0, 9)]);
      expect(detector.finished, isFalse);
      final fired = run(detector, [(0.4, 3), (0.0, 9)]);
      expect(fired, isEmpty);
    });

    test('progress tracks the countdown and never exceeds one', () {
      final detector = SilenceDetector(
        silenceFor: const Duration(milliseconds: 1000),
      );
      run(detector, [(0.4, 5)]);
      expect(detector.progress, 0);
      run(detector, [(0.0, 5)]);
      expect(detector.progress, closeTo(0.5, 0.06));
      run(detector, [(0.0, 5)]);
      expect(detector.progress, 1);
    });
  });

  group('a noisy room', () {
    test('a fan does not hold the microphone open for the whole ceiling', () {
      // The defect this replaced: the ambient level sits above the fixed 0.10
      // threshold, so every sample counted as speech and no sample was ever
      // quiet. The turn ran to maxTurn - thirty seconds with the mic open -
      // which is why the talk screen was unusable in a noisy place.
      final detector = SilenceDetector(
        silenceFor: const Duration(seconds: 2),
      );
      // Five seconds of steady 0.18: above the quiet threshold, below speech.
      // Two seconds to understand the room, then the silence count, so the turn
      // ends well inside five seconds - not at the thirty-second ceiling.
      final fired = run(detector, [(0.18, 50)]);
      expect(fired, hasLength(1));
      expect(detector.finished, isTrue);
    });

    test('a raised floor lets the voice through and still ends the turn', () {
      final detector = SilenceDetector(
        silenceFor: const Duration(milliseconds: 800),
      );
      // Room noise first, long enough to be understood as room.
      run(detector, [(0.18, 25)]);
      expect(detector.noiseFloor, greaterThan(0.1));
      // Then a person speaks clearly above it.
      run(detector, [(0.45, 6)]);
      expect(detector.speechHeard, isTrue);
      final fired = run(detector, [(0.18, 12)]);
      expect(fired, hasLength(1));
    });

    test('the raised threshold is above the room and below a voice', () {
      final detector = SilenceDetector();
      run(detector, [(0.18, 30)]);
      expect(detector.threshold, greaterThan(0.18));
      expect(detector.threshold, lessThan(0.45));
    });

    test('ordinary speech with its natural dips is never mistaken for room',
        () {
      // Speech is full of dips; a fan is not. Without the dip requirement the
      // floor would climb onto the speaker and swallow their own voice.
      final detector = SilenceDetector();
      // Alternating loud and quiet: every syllable a dip.
      run(detector, [(0.45, 3), (0.05, 1), (0.45, 3), (0.05, 1), (0.45, 3)]);
      expect(detector.noiseFloor, 0);
      expect(detector.threshold, 0.10);
    });
  });

  group('the ceiling', () {
    test('a stuck loud stream still ends at maxTurn', () {
      // If the level stream never drops (a fan, a car) the turn cannot be
      // held open forever.
      final detector = SilenceDetector(
        maxTurn: const Duration(seconds: 3),
        silenceFor: const Duration(seconds: 2),
      );
      final fired = run(detector, [(0.6, 40)]);
      expect(fired, hasLength(1));
      expect(detector.finished, isTrue);
    });

    test('a clock that goes backwards adds no time', () {
      final detector = SilenceDetector(
        silenceFor: const Duration(milliseconds: 500),
      );
      final start = DateTime(2026, 11, 29, 12);
      detector.feed(0.5, start);
      detector.feed(0.0, start.subtract(const Duration(seconds: 5)));
      detector.feed(0.0, start);
      expect(detector.finished, isFalse);
    });
  });

  group('reset', () {
    test('a second turn starts clean', () {
      final detector = SilenceDetector(
        silenceFor: const Duration(milliseconds: 500),
      );
      run(detector, [(0.4, 5), (0.0, 20)]);
      expect(detector.finished, isTrue);
      detector.reset();
      expect(detector.finished, isFalse);
      expect(detector.speechHeard, isFalse);
      expect(detector.progress, 0);
    });
  });

  group('countdown for the UI', () {
    test('there is no countdown before speech', () {
      final detector = SilenceDetector();
      expect(detector.secondsUntilStop, 0);
    });

    test('the countdown rounds up so it never shows zero while waiting', () {
      final detector = SilenceDetector(
        silenceFor: const Duration(milliseconds: 1500),
      );
      run(detector, [(0.4, 5), (0.0, 14)]);
      expect(detector.secondsUntilStop, 1);
    });
  });
}
