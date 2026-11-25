import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/utils/wait_timer.dart';

/// The waiting timer is arithmetic, so it is tested as arithmetic: a clock the
/// test controls, and no frames.
void main() {
  late DateTime clock;

  WaitTimer make(Duration total) => WaitTimer(
        total: total,
        now: () => clock,
      );

  setUp(() {
    // A fixed point, so nothing here depends on when the test runs.
    clock = DateTime(2026, 11, 24, 10, 0, 0);
  });

  group('remaining follows the clock, not the tick count', () {
    test('a fresh timer shows its whole length', () {
      final timer = make(const Duration(minutes: 5));
      expect(timer.remaining, const Duration(minutes: 5));
      expect(timer.isFinished, isFalse);
      expect(timer.progress, 0);
    });

    test('time passing reduces what is left', () {
      final timer = make(const Duration(minutes: 5));
      clock = clock.add(const Duration(minutes: 2));
      expect(timer.remaining, const Duration(minutes: 3));
    });

    test('a device that slept still loses the time it slept', () {
      // `Timer.periodic` does not fire while the device is asleep, which is
      // exactly why this reads the clock: a timer that counted ticks would
      // still say five minutes after a ten-minute sleep.
      final timer = make(const Duration(minutes: 5));
      clock = clock.add(const Duration(minutes: 10));
      expect(timer.remaining, Duration.zero);
      expect(timer.isFinished, isTrue);
    });

    test('remaining never goes negative', () {
      final timer = make(const Duration(seconds: 30));
      clock = clock.add(const Duration(hours: 3));
      expect(timer.remaining, Duration.zero);
      expect(timer.remaining.isNegative, isFalse);
    });
  });

  group('progress is a clamped fraction', () {
    test('halfway through is 0.5', () {
      final timer = make(const Duration(minutes: 10));
      clock = clock.add(const Duration(minutes: 5));
      expect(timer.progress, closeTo(0.5, 0.001));
    });

    test('it never exceeds one after the end', () {
      final timer = make(const Duration(minutes: 1));
      clock = clock.add(const Duration(minutes: 5));
      expect(timer.progress, 1.0);
    });

    test('a zero-length timer is finished, not a division by zero', () {
      final timer = make(Duration.zero);
      expect(timer.progress, 1.0);
      expect(timer.isFinished, isTrue);
    });
  });

  group('pause holds the time that was left', () {
    test('pausing freezes the remaining time as the clock runs on', () {
      final timer = make(const Duration(minutes: 5));
      clock = clock.add(const Duration(minutes: 2));
      timer.pause();
      expect(timer.remaining, const Duration(minutes: 3));
      expect(timer.isPaused, isTrue);
      clock = clock.add(const Duration(minutes: 30));
      // Still three minutes: the pause is what the person asked for.
      expect(timer.remaining, const Duration(minutes: 3));
    });

    test('resuming gives back the same time that was left', () {
      final timer = make(const Duration(minutes: 5));
      clock = clock.add(const Duration(minutes: 2));
      timer.pause();
      clock = clock.add(const Duration(minutes: 30));
      timer.resume();
      expect(timer.isPaused, isFalse);
      expect(timer.remaining, const Duration(minutes: 3));
      // And it counts again from here.
      clock = clock.add(const Duration(minutes: 1));
      expect(timer.remaining, const Duration(minutes: 2));
    });

    test('pausing twice does not lose or gain time', () {
      final timer = make(const Duration(minutes: 5));
      clock = clock.add(const Duration(minutes: 1));
      timer.pause();
      clock = clock.add(const Duration(minutes: 1));
      timer.pause();
      expect(timer.remaining, const Duration(minutes: 4));
    });

    test('resuming a timer that was never paused does nothing', () {
      final timer = make(const Duration(minutes: 5));
      timer.resume();
      expect(timer.remaining, const Duration(minutes: 5));
      expect(timer.isPaused, isFalse);
    });

    test('a finished timer cannot be paused back to life', () {
      final timer = make(const Duration(minutes: 1));
      clock = clock.add(const Duration(minutes: 2));
      timer.pause();
      // Pausing a finished timer would otherwise hold 0 and let a resume
      // restart a countdown that had already ended.
      expect(timer.isPaused, isFalse);
      expect(timer.isFinished, isTrue);
    });
  });

  group('extend', () {
    test('a running timer ends later', () {
      final timer = make(const Duration(minutes: 5));
      timer.extend(const Duration(minutes: 5));
      expect(timer.remaining, const Duration(minutes: 10));
    });

    test('a paused timer grows its held time, not its target', () {
      final timer = make(const Duration(minutes: 5));
      clock = clock.add(const Duration(minutes: 1));
      timer.pause();
      timer.extend(const Duration(minutes: 2));
      expect(timer.remaining, const Duration(minutes: 6));
      timer.resume();
      expect(timer.remaining, const Duration(minutes: 6));
    });

    test('a finished timer stays finished', () {
      final timer = make(const Duration(minutes: 1));
      clock = clock.add(const Duration(minutes: 2));
      // Zero or negative extensions are ignored; a positive one on a finished
      // timer is the caller's business, and this only asserts the guard.
      timer.extend(Duration.zero);
      expect(timer.isFinished, isTrue);
    });
  });

  group('label', () {
    test('shows mm:ss under an hour', () {
      final timer = make(const Duration(minutes: 5));
      expect(timer.label, '05:00');
    });

    test('rounds up, so the last second never reads 00:00', () {
      // The bug this prevents: a timer showing 00:00 for a whole second while
      // it is still running reads as a frozen app.
      final timer = make(const Duration(seconds: 5));
      clock = clock.add(const Duration(milliseconds: 4600));
      expect(timer.remaining.inMilliseconds, 400);
      expect(timer.label, '00:01');
    });

    test('shows h:mm:ss past an hour', () {
      final timer = make(const Duration(hours: 1, minutes: 2, seconds: 3));
      expect(timer.label, '1:02:03');
    });

    test('a finished timer reads zero', () {
      final timer = make(const Duration(minutes: 1));
      clock = clock.add(const Duration(minutes: 2));
      expect(timer.label, '00:00');
    });

    test('a paused timer keeps its label', () {
      final timer = make(const Duration(minutes: 5));
      clock = clock.add(const Duration(minutes: 1));
      timer.pause();
      clock = clock.add(const Duration(minutes: 20));
      expect(timer.label, '04:00');
    });
  });
}
