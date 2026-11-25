import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/kids/visual_routine.dart';

/// The routine's arithmetic, which is the whole feature.
///
/// A picture strip is easy to draw and hard to get right: the box that lights up
/// has to be the one actually happening, the bar has to be honest about how much
/// is left, and the gaps between steps must not make the strip go blank.
void main() {
  RoutineStep step(
    String id,
    int minutes, {
    int length = 10,
    bool optional = false,
  }) =>
      RoutineStep(
        id: id,
        symbol: '•',
        minutes: minutes,
        length: length,
        optional: optional,
      );

  group('a step and the clock', () {
    test('is current inside its own minutes', () {
      final s = step('a', 600, length: 30);
      expect(s.isCurrentAt(600), isTrue);
      expect(s.isCurrentAt(629), isTrue);
    });

    test('is not current one minute before it starts', () {
      expect(step('a', 600, length: 30).isCurrentAt(599), isFalse);
    });

    test('is not current at the minute it ends', () {
      // Half-open, like every other interval: 630 is the next step's problem,
      // and a box that is current in the same minute as the next one makes the
      // strip show two "now"s.
      expect(step('a', 600, length: 30).isCurrentAt(630), isFalse);
    });

    test('a moment is current for one minute, not zero', () {
      // A zero-length step that is never current is a picture that never
      // lights up, which reads as a broken app.
      final moment = step('a', 600, length: 0);
      expect(moment.isCurrentAt(600), isTrue);
      expect(moment.isCurrentAt(601), isFalse);
    });

    test('progress starts at zero, not at one', () {
      expect(step('a', 600, length: 30).progressAt(600), 0);
    });

    test('progress is half way at the half way point', () {
      expect(step('a', 600, length: 30).progressAt(615), closeTo(0.5, 0.001));
    });

    test('progress is clamped before the start and after the end', () {
      final s = step('a', 600, length: 30);
      expect(s.progressAt(500), 0);
      expect(s.progressAt(700), 1);
    });

    test('a moment reads as complete while it is current', () {
      // No bar to draw, but the value must not be a division by zero.
      expect(step('a', 600, length: 0).progressAt(600), 1);
      expect(step('a', 600, length: 0).progressAt(601), 0);
    });
  });

  group('the moment', () {
    final routine = Routine.from([
      step('wake', 600, length: 10),
      step('wash', 610, length: 20),
      step('eat', 630, length: 30),
    ]);

    test('names the step that is running and the one after it', () {
      final moment = routine.momentAt(615);
      expect(moment.current?.id, 'wash');
      expect(moment.next?.id, 'eat');
      expect(moment.untilNext, 15);
    });

    test('in a gap, names no current step but still names the next', () {
      // A gap is normal, and the strip has to survive it rather than going
      // blank or pretending something is happening. 625 is after `wake` ends at
      // 610 and before `eat` starts at 630, and `wash` covers 610..630 — so the
      // gap needs a routine without `wash` in it.
      final gapped = Routine.from([
        step('wake', 600, length: 10),
        step('eat', 630, length: 30),
      ]);
      final moment = gapped.momentAt(620);
      expect(moment.current, isNull);
      expect(moment.next?.id, 'eat');
      expect(moment.untilNext, 10);
    });

    test('after the last step, has no next and says the day is finished', () {
      final moment = routine.momentAt(700);
      expect(moment.current, isNull);
      expect(moment.next, isNull);
      expect(moment.isFinished, isTrue);
    });

    test('before the first step, the first one is next', () {
      final moment = routine.momentAt(0);
      expect(moment.current, isNull);
      expect(moment.next?.id, 'wake');
      expect(moment.untilNext, 600);
    });

    test('two steps claiming one minute resolve to the earlier one', () {
      // A data error, resolved in the direction that does not make the current
      // box jump backwards.
      final overlapping = Routine.from([
        step('first', 600, length: 20),
        step('second', 610, length: 20),
      ]);
      expect(overlapping.momentAt(615).current?.id, 'first');
    });
  });

  group('sorting', () {
    test('a hand-written list out of order is sorted, not trusted', () {
      final routine = Routine.from([
        step('late', 700),
        step('early', 600),
        step('middle', 650),
      ]);
      expect(routine.steps.map((s) => s.id), ['early', 'middle', 'late']);
    });

    test('sorting does not lose a step', () {
      final routine = Routine.from([
        step('a', 700),
        step('b', 600),
      ]);
      expect(routine.steps, hasLength(2));
    });
  });

  group('the strip', () {
    final routine = Routine.from([
      step('wake', 600, length: 10),
      step('wash', 610, length: 20),
      step('eat', 630, length: 30),
      step('out', 700, length: 30),
    ]);

    test('shows the previous, the current and the next', () {
      final strip = routine.around(615);
      expect(strip.map((s) => s.id), ['wake', 'wash', 'eat']);
    });

    test('the first step has no previous, and that is not an error', () {
      final strip = routine.around(605);
      expect(strip.map((s) => s.id), ['wake', 'wash']);
    });

    test('in a gap the strip is not empty', () {
      // The failure this catches: a strip that goes blank for the five minutes
      // between two steps, at the moment a person is most likely to look.
      final strip = routine.around(640);
      expect(strip, isNotEmpty);
      expect(strip.map((s) => s.id), contains('eat'));
    });

    test('after the end the strip shows the last step, not nothing', () {
      final strip = routine.around(900);
      expect(strip, isNotEmpty);
      expect(strip.last.id, 'out');
    });

    test('never more than three, so it is read in one look', () {
      expect(routine.around(615).length, lessThanOrEqualTo(3));
      expect(routine.around(605).length, lessThanOrEqualTo(3));
      expect(routine.around(640).length, lessThanOrEqualTo(3));
    });
  });

  group('the end of the day', () {
    test('is not over while a step is running', () {
      final routine = Routine.from([step('a', 600, length: 30)]);
      expect(routine.isOverAt(615), isFalse);
    });

    test('is over once the last step has ended', () {
      final routine = Routine.from([step('a', 600, length: 30)]);
      expect(routine.isOverAt(631), isTrue);
    });

    test('an empty routine is not over, because it never started', () {
      expect(const Routine([]).isOverAt(900), isFalse);
    });

    test('is not over before the last step begins', () {
      final routine = Routine.from([
        step('a', 600, length: 10),
        step('b', 700, length: 10),
      ]);
      expect(routine.isOverAt(650), isFalse);
    });
  });

  group('the default day', () {
    test('is short enough to be believable', () {
      // Fifteen aspirational steps teach a person their day is a failure.
      expect(DefaultRoutine.day.steps.length, lessThanOrEqualTo(8));
    });

    test('is in order', () {
      final minutes = DefaultRoutine.day.steps.map((s) => s.minutes).toList();
      final sorted = [...minutes]..sort();
      expect(minutes, sorted);
    });

    test('the morning is not optional', () {
      // The parts that hold the day together, as opposed to the nice-to-haves.
      for (final id in ['wake', 'wash', 'breakfast', 'bed']) {
        final s = DefaultRoutine.day.steps.firstWhere((x) => x.id == id);
        expect(s.optional, isFalse, reason: id);
      }
    });

    test('at least one step is optional, so letting go is allowed', () {
      expect(
        DefaultRoutine.day.steps.where((s) => s.optional),
        isNotEmpty,
      );
    });

    test('every step has a picture and an id', () {
      for (final s in DefaultRoutine.day.steps) {
        expect(s.symbol.trim(), isNotEmpty, reason: s.id);
        expect(s.id.trim(), isNotEmpty);
      }
    });

    test('ids are unique', () {
      final ids = DefaultRoutine.day.steps.map((s) => s.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
    });

    test('no step runs past midnight', () {
      for (final s in DefaultRoutine.day.steps) {
        expect(s.endsAt, lessThanOrEqualTo(24 * 60), reason: s.id);
      }
    });

    test('every step has a picture by id', () {
      for (final s in DefaultRoutine.day.steps) {
        expect(DefaultRoutine.symbolFor(s.id), isNot('•'), reason: s.id);
      }
    });

    test('an unknown id gets a neutral mark, not a wrong picture', () {
      expect(DefaultRoutine.symbolFor('nothing'), '•');
    });
  });
}
