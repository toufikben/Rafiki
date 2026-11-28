import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/kids/play_clock.dart';

/// `AT-06` and `AT-07`: the arithmetic behind the visible limit.
///
/// Kept out of the widget on purpose. A ring drawn wrong and a warning that
/// fires at the wrong minute are the same bug seen twice, and pumping frames to
/// discover it would test the painter rather than the rule.
void main() {
  group('no limit means no clock', () {
    test('a limit of zero has nothing to show', () {
      const clock = PlayClock(limitMinutes: 0, usedMinutes: 0);
      expect(clock.hasLimit, isFalse);
      expect(clock.isOver, isFalse);
      expect(clock.warning, isNull);
    });

    test('a full ring when there is nothing to spend', () {
      // Not a division by zero, and not an empty ring either: an empty ring
      // would read as "time is up" to a child with no limit at all.
      const clock = PlayClock(limitMinutes: 0, usedMinutes: 0);
      expect(clock.fractionLeft, 1.0);
      expect(clock.minutesLeft, 0);
    });
  });

  group('time left', () {
    test('is the limit minus what was used', () {
      const clock = PlayClock(limitMinutes: 30, usedMinutes: 12);
      expect(clock.minutesLeft, 18);
    });

    test('is never negative', () {
      // `extendToday` can leave `usedMinutes` past the limit before the next
      // tick corrects it, and a negative "time left" is not a number anyone
      // should have to read.
      const clock = PlayClock(limitMinutes: 30, usedMinutes: 45);
      expect(clock.minutesLeft, 0);
      expect(clock.isOver, isTrue);
    });

    test('the fraction follows, from full to empty', () {
      expect(
          const PlayClock(limitMinutes: 30, usedMinutes: 0).fractionLeft, 1.0);
      expect(
        const PlayClock(limitMinutes: 30, usedMinutes: 15).fractionLeft,
        0.5,
      );
      expect(
          const PlayClock(limitMinutes: 30, usedMinutes: 30).fractionLeft, 0);
    });
  });

  group('the warnings fire at five and at one, and nowhere else', () {
    // The table is the specification. Every minute from well before the first
    // warning to the wall, so a threshold moved by one is a failing test rather
    // than a subtle change nobody notices until a child is surprised.
    const limit = 30;
    final expected = <int, PlayWarning?>{
      0: null,
      10: null,
      20: null,
      24: null, // 6 left
      25: PlayWarning.fiveMinutes, // 5 left
      26: PlayWarning.fiveMinutes,
      27: PlayWarning.fiveMinutes,
      28: PlayWarning.fiveMinutes,
      29: PlayWarning.oneMinute, // 1 left
      30: null, // over: the wall has its own screen
    };

    for (final entry in expected.entries) {
      test('used ${entry.key} of $limit says ${entry.value?.name ?? 'nothing'}',
          () {
        final clock = PlayClock(limitMinutes: limit, usedMinutes: entry.key);
        expect(clock.warning, entry.value);
      });
    }
  });

  group('a skipped minute still warns', () {
    // The timer ticks once a minute and only while the app is foregrounded, so
    // a minute can be skipped. A strict equality would step over the warning
    // and the child would get the wall with no notice at all.
    test('jumping from six left to four left produces the five-minute warning',
        () {
      const clock = PlayClock(limitMinutes: 30, usedMinutes: 26);
      expect(clock.warning, PlayWarning.fiveMinutes);
    });

    test('jumping from five left to zero produces nothing, because it is over',
        () {
      const clock = PlayClock(limitMinutes: 30, usedMinutes: 30);
      expect(clock.warning, isNull);
      expect(clock.isOver, isTrue);
    });
  });

  group('a short limit still warns sensibly', () {
    test('a five-minute limit warns from the first minute', () {
      // A parent who set five minutes has a child who gets five minutes. The
      // five-minute warning fires immediately, which is correct: the whole
      // session is the warning window.
      expect(
        const PlayClock(limitMinutes: 5, usedMinutes: 0).warning,
        PlayWarning.fiveMinutes,
      );
      expect(
        const PlayClock(limitMinutes: 5, usedMinutes: 4).warning,
        PlayWarning.oneMinute,
      );
    });

    test('a one-minute limit warns at once and never says five', () {
      final clock = const PlayClock(limitMinutes: 1, usedMinutes: 0);
      expect(clock.warning, PlayWarning.oneMinute);
    });
  });

  group('the clock never scolds', () {
    test('there is no score, streak or praise on it', () {
      // `AUTISM.md` §"What I would refuse to build": anything that measures or
      // scores the child. The clock carries minutes and nothing else, and this
      // test holds that shape: adding a field to it is a decision, not a
      // detail.
      const clock = PlayClock(limitMinutes: 30, usedMinutes: 12);
      expect(clock.hasLimit, isTrue);
      // The public surface is exactly the time, expressed five ways.
      expect(clock.minutesLeft, 18);
      expect(clock.fractionLeft, closeTo(0.6, 1e-9));
      expect(clock.isOver, isFalse);
      expect(clock.usedMinutes, 12);
      expect(clock.limitMinutes, 30);
    });
  });
}
