import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/app_settings.dart';
import 'package:rafiq/features/kids/routine_store.dart';
import 'package:rafiq/features/kids/visual_routine.dart';

/// `AUTISM.md` `AT-09`, the parent-editability half.
///
/// The strip was already correct and already drew `DefaultRoutine.day`. What is
/// new is that the day is a value a parent can change, so these tests are about
/// the two places that can go wrong: a stored string that parses into a
/// different day than it was written from, and a corrupt string that takes the
/// strip down with it.
void main() {
  group('encode/decode round trip', () {
    test('the default day survives being written and read', () {
      // The one case that matters most: a parent opens the editor, changes
      // nothing, saves, and their day must be byte-for-byte the day they had.
      // If this drifts, every save silently rewrites the routine.
      final spec = RoutineStore.encode(DefaultRoutine.day);
      final back = RoutineStore.decode(spec);

      expect(back, isNotNull);
      expect(back!.steps, hasLength(DefaultRoutine.day.steps.length));
      for (var i = 0; i < back.steps.length; i++) {
        final a = DefaultRoutine.day.steps[i];
        final b = back.steps[i];
        expect(b.id, a.id, reason: 'id at $i');
        expect(b.minutes, a.minutes, reason: 'start of ${a.id}');
        expect(b.length, a.length, reason: 'length of ${a.id}');
        expect(b.optional, a.optional, reason: 'optional flag of ${a.id}');
        expect(b.symbol, a.symbol, reason: 'picture of ${a.id}');
      }
    });

    test('the length is stored, not inferred from the next start', () {
      // The default day has real gaps: `wash` runs 07:05 and breakfast starts
      // 07:10. Inferring lengths from gaps would stretch wash to 25 minutes and
      // start its progress bar five minutes early — the app rewriting a day the
      // parent never touched.
      final spec = RoutineStore.encode(DefaultRoutine.day);
      final back = RoutineStore.decode(spec)!;
      final wash = back.steps.firstWhere((s) => s.id == 'wash');
      expect(wash.length, 20, reason: 'not 25, which is the gap to breakfast');

      final breakfast = back.steps.firstWhere((s) => s.id == 'breakfast');
      expect(breakfast.minutes, 7 * 60 + 10);
      // The five minutes between them belong to nobody, and that is correct.
      expect(wash.minutes + wash.length, lessThan(breakfast.minutes));
    });

    test('an edited day round-trips exactly', () {
      final edited = Routine.from(const [
        RoutineStep(id: 'wake', symbol: '🌅', minutes: 9 * 60, length: 30),
        RoutineStep(id: 'bed', symbol: '🌙', minutes: 21 * 60, length: 15),
      ]);
      final back = RoutineStore.decode(RoutineStore.encode(edited))!;

      expect(back.steps.map((s) => s.id), <String>['wake', 'bed']);
      expect(back.steps.first.minutes, 540);
      expect(back.steps.first.length, 30);
      expect(back.steps.last.minutes, 1260);
    });

    test('encoding sorts by start time, so the strip reads in order', () {
      // `Routine.around` assumes sorted order. A parent who moved bedtime
      // earlier than dinner must still get a strip in clock order.
      final unsorted = const Routine([
        RoutineStep(id: 'bed', symbol: '🌙', minutes: 1200, length: 20),
        RoutineStep(id: 'wake', symbol: '🌅', minutes: 390, length: 15),
      ]);
      final spec = RoutineStore.encode(unsorted);
      expect(spec.indexOf('wake'), lessThan(spec.indexOf('bed')));
    });

    test('the spec is readable, with no surrogate pairs', () {
      // The picture is resolved from the id, so the config string is pure ASCII.
      // An emoji here would be a surrogate pair in a value that has to survive a
      // byte-exact round trip through a settings row.
      final spec = RoutineStore.encode(DefaultRoutine.day);
      expect(spec, matches(RegExp(r'^[a-z0-9@:,]+$')));
      expect(spec.contains('🌅'), isFalse);
    });

    test('the three separators are distinct, so steps cannot be split wrong',
        () {
      // The bug this pins: an earlier version joined steps with `@` as well as
      // the id, so `wake@390:15@bed@1230:20` split on `@` into four pieces and
      // every step after the first silently disappeared. Two steps, three
      // separators, no ambiguity.
      final spec = RoutineStore.encode(Routine.from(const [
        RoutineStep(id: 'wake', symbol: '🌅', minutes: 390, length: 15),
        RoutineStep(id: 'bed', symbol: '🌙', minutes: 1230, length: 20),
      ]));
      expect(spec, 'wake@390:15,bed@1230:20');
      expect(RoutineStore.decode(spec)!.steps, hasLength(2));
    });
  });

  group('decode refuses rather than throws', () {
    test('empty means "no opinion", not "an empty day"', () {
      // The distinction the store exists to preserve: an empty routine is a
      // valid day on which the strip says "the day is over". Returning one for
      // a missing setting would say that at 8 a.m.
      expect(RoutineStore.decode(''), isNull);
      expect(RoutineStore.decode('   '), isNull);
      expect(RoutineStore.read(AppSettings()), same(DefaultRoutine.day));
    });

    test('a value with no usable step is null, not an empty routine', () {
      expect(RoutineStore.decode('nonsense'), isNull);
      expect(RoutineStore.decode(',,,'), isNull);
      expect(RoutineStore.decode('wake'), isNull);
      expect(RoutineStore.decode('wake@notanumber:15'), isNull);
    });

    test('an id the app has no word for is dropped, not drawn', () {
      // `_stepLabel` falls back to the raw id, so drawing this would put a
      // machine word in front of a child.
      expect(RoutineStore.decode('school@600:30'), isNull);
      final mixed = RoutineStore.decode('school@600:30,wake@390:15')!;
      expect(mixed.steps.map((s) => s.id), <String>['wake']);
    });

    test('one bad step does not lose the good ones', () {
      // A hand-edited file with a typo costs that step, not the morning.
      final back = RoutineStore.decode(
        'wake@390:15,oops@bad:bad,bed@1230:20',
      )!;
      expect(back.steps.map((s) => s.id), <String>['wake', 'bed']);
    });

    test('a time outside the day is refused', () {
      expect(RoutineStore.decode('wake@-5:15'), isNull);
      expect(RoutineStore.decode('wake@1441:15'), isNull);
      // Exactly midnight and exactly the last minute are both real.
      expect(RoutineStore.decode('wake@0:15'), isNotNull);
      expect(RoutineStore.decode('wake@1440:15'), isNotNull);
    });

    test('an absurd length is refused', () {
      // A typo turning 30 into 3000 would draw a bar that never moves.
      expect(RoutineStore.decode('wake@390:3000'), isNull);
      expect(
          RoutineStore.decode('wake@390:${RoutineStore.maxLength}'), isNotNull);
    });

    test('the same id twice keeps the first and drops the second', () {
      // Two `wake` rows would make one of them unreachable: `around()` shows one
      // and the other is a step the child can never be in.
      final back = RoutineStore.decode('wake@390:15,wake@600:15')!;
      expect(back.steps, hasLength(1));
      expect(back.steps.single.minutes, 390);
    });

    test('a negative length is refused', () {
      expect(RoutineStore.decode('wake@390:-10'), isNull);
    });
  });

  group('every id the store accepts has a word and a picture', () {
    // The editor offers exactly `knownIds`, and `_stepLabel` resolves a word per
    // id. If the two lists drift, a child sees a machine string — so the source
    // of `_stepLabel` is read and checked against the vocabulary.
    test('knownIds matches the switch in routine_screen.dart', () {
      final source =
          File('lib/features/kids/routine_screen.dart').readAsStringSync();
      for (final id in RoutineStore.knownIds) {
        expect(
          source.contains("'$id'"),
          isTrue,
          reason: 'RoutineStore.knownIds offers "$id" but routine_screen.dart '
              'has no _stepLabel case for it, so the child would see "$id"',
        );
      }
    });

    test('every known id has a picture in the default day', () {
      // `DefaultRoutine.symbolFor` resolves only ids that appear in the default
      // day, and falls back to a bullet otherwise. An id offered in the editor
      // but absent from the default would draw a dot where a picture should be.
      final defaultIds = DefaultRoutine.day.steps.map((s) => s.id).toSet();
      expect(
        RoutineStore.knownIds.toSet(),
        defaultIds,
        reason:
            'the editor vocabulary and the default day must be the same set',
      );
    });
  });

  group('the default is a real day', () {
    test('no two default steps overlap', () {
      // An overlap is resolved in favour of the earlier step by `around()`, so
      // the later one becomes unreachable and the strip silently loses a step.
      final steps = DefaultRoutine.day.steps;
      for (var i = 0; i < steps.length - 1; i++) {
        expect(
          steps[i].endsAt,
          lessThanOrEqualTo(steps[i + 1].minutes),
          reason: '${steps[i].id} overlaps ${steps[i + 1].id}',
        );
      }
    });

    test('the default is sorted, since the strip assumes it', () {
      final steps = DefaultRoutine.day.steps;
      for (var i = 0; i < steps.length - 1; i++) {
        expect(steps[i].minutes, lessThan(steps[i + 1].minutes));
      }
    });
  });
}

/// `RoutineStore.read` takes an `AppSettings`, and constructing the real Isar
/// collection needs no database, so the test uses the real class for the one
/// field it cares about.
